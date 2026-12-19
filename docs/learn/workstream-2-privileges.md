# Workstream 2 — Container Privileges

> **Câu hỏi bạn cần trả lời khi thuyết trình:** *"Những quyền hoặc cờ nào có thể giúp một tiến trình trong container giành quyền root trên máy chủ (host)? Biện pháp gia cố (hardening) nào ngăn được việc đó?"*

Người thực hiện: ____________  ·  Container thực hành: `dsl-privileged`, `dsl-capadmin` (cấu hình có lỗi) · `dslh-workload` (đã gia cố)  ·  Thí nghiệm phụ trách: **6B (bảng chân trị cho từng tổ hợp cờ khi thử thoát container)**

Lần đầu làm bài lab về *container escape*, có thể bạn sẽ thấy những thuật ngữ như `capability`, `cgroup` hay `block device` còn hơi khó hiểu. Đừng lo nhé, mình sẽ cùng bạn tìm hiểu từng bước. Ở mỗi bước, bạn hãy tập một thói quen hữu ích khi làm pentest. Trước khi nhấn Enter, hãy dừng lại vài giây để dự đoán kết quả. Sau đó, bạn chạy lệnh, đối chiếu với dự đoán rồi mở script để tìm hiểu cách kernel xử lý yêu cầu đó. Bạn đừng vội kéo xuống phần **Đáp án tham khảo** ở cuối bài nhé — khoảnh khắc bạn tự tay đọc được file của máy chủ thật từ bên trong một container tưởng như đã được cô lập hoàn toàn sẽ thú vị hơn đọc lời giải sẵn rất nhiều.

---

## A. Những cơ chế nào giúp cô lập container? (Nền tảng cần nắm)

Trước khi tìm hiểu cách thoát khỏi container, mình cùng xem cách hệ thống cô lập tiến trình bên trong với máy chủ. Nắm chắc 6 ý cốt lõi dưới đây sẽ giúp bạn làm lab thuận lợi hơn và tự tin trả lời các câu hỏi phản biện của giảng viên.

**1. `root` trong container không phải là `root` trên máy thật — nhưng đôi khi chỉ cần thêm một cờ là tình hình đã khác.**
Hãy hình dung container giống như một căn phòng khách sạn. Khi bạn là `root` ở bên trong, bạn có toàn quyền sắp xếp lại bàn ghế trong căn phòng đó, nhưng không được phép đập tường sang phòng bên cạnh hay tự ý bước vào phòng kỹ thuật của cả tòa nhà. Mặc định, Docker giới hạn những gì `root` có thể làm trong container bằng nhiều lớp bảo vệ cùng lúc: thu hẹp phạm vi quyền hệ thống (**capabilities**), chặn các lời gọi hệ thống nhạy cảm bằng **seccomp** và **AppArmor**, rồi giới hạn những tài nguyên mà tiến trình nhìn thấy bằng **namespaces**. Trong thực tế, khi ứng dụng báo thiếu quyền, một số quản trị viên thêm vài cờ vào lệnh `docker run` để xử lý nhanh lỗi đó. Những cờ này có thể vô tình làm suy yếu các lớp bảo vệ và tạo điều kiện cho tiến trình thoát khỏi container.

**2. Capabilities và phạm vi quyền mà container nhận được khi bật `--privileged`.**
Trên Linux truyền thống, quyền `root` giống như một chiếc chìa khóa vạn năng mở được mọi cánh cửa. Để hạn chế rủi ro, nhân Linux hiện đại chia quyền `root` thành ~40 quyền nhỏ hơn gọi là **capabilities**. Mỗi quyền cho phép thực hiện một nhóm thao tác, chẳng hạn như chỉnh giờ hệ thống hoặc quản lý mạng. Một trong những quyền có phạm vi rộng và tiềm ẩn nhiều rủi ro nhất là **`CAP_SYS_ADMIN`** (cho phép `mount` và gọi hàng loạt syscall quản trị hệ thống). Còn cờ `--privileged` thì sao? Bạn rất dễ nghĩ rằng cờ này chỉ "cấp thêm vài quyền". Trên thực tế, `--privileged` trao cho container *tất cả* các capability, **đồng thời tắt bộ lọc thiết bị (device cgroup) và gỡ bỏ cả hai lớp bảo vệ là seccomp và AppArmor**.

**3. Device cgroup — cơ chế kiểm soát quyền truy cập ổ đĩa của máy chủ.**
Chi tiết này giúp bạn hiểu vì sao nhiều kỹ thuật trong các bài hướng dẫn pentest cũ trên mạng không còn hoạt động trên hệ thống hiện nay. Kể cả khi `root` trong container đã có quyền `CAP_SYS_ADMIN`, nó vẫn không thể tùy ý truy cập ổ cứng vật lý của máy chủ như `/dev/sda`. Trong kernel, vai trò gác cổng thuộc về **device cgroup** (trên **cgroup v2**, bộ điều khiển này hoạt động bằng **eBPF**). Cơ chế này dùng danh sách thiết bị được phép truy cập (allow-list). Mặc định, danh sách chỉ có vài thiết bị ảo vô hại (như `/dev/null`, `/dev/random`) và **không bao gồm** ổ đĩa của máy chủ như `/dev/sda`. Lát nữa ở thí nghiệm **6B**, bạn sẽ tự kiểm chứng xem cơ chế này chặn được những trường hợp nào.

**4. Việc chuyển từ `cgroup v1` sang `cgroup v2` ảnh hưởng thế nào đến kết quả thực hành?**
Nếu bạn từng tìm đọc các blog về Docker escape, có lẽ bạn đã gặp kỹ thuật tấn công qua `release_agent` — lợi dụng một cơ chế callback dọn dẹp của cgroup để lừa kernel chạy lệnh ngay trên máy host. Kỹ thuật này phụ thuộc vào cách **cgroup v1** xử lý việc dọn dẹp. Các bản phân phối hiện đại như Ubuntu 22.04/24.04 đều đã chuyển mặc định sang **cgroup v2**, phiên bản đã loại bỏ cơ chế `release_agent` trước đây. Vì vậy, kỹ thuật này *bị chặn ngay với cấu hình mặc định*. Khi làm pentest hay viết báo cáo đồ án, bạn hãy kiểm chứng và ghi lại trung thực nguyên nhân. Đây là một **phát hiện (finding) có giá trị** mà bạn sẽ bỏ sót nếu chỉ ghi "công cụ chạy bị lỗi".

**5. Đọc trực tiếp từ ổ đĩa bằng `debugfs` để tránh hai lỗi thường gặp.**
Về nguyên tắc, nếu container mở được block device chứa phân vùng gốc (root-fs) của máy host, nó có thể đọc được toàn bộ các file trên máy chủ. Tuy nhiên, khi thực hành từ bên trong container, bạn rất dễ gặp hai tình huống sau:
- Gõ lệnh `lsblk` trong container thường **không hiện cột `FSTYPE`** (vì bên trong thiếu dịch vụ `udev`). Nếu viết script tự động theo cách *"tìm phân vùng nào ghi chữ ext4 để tấn công"* thì bạn có thể gặp lỗi ngay từ bước đầu tiên.
- Khi cố chạy lệnh `mount` phân vùng đó ra một thư mục để đọc, hệ thống có thể từ chối với thông báo *"already mounted"*, bởi chính Docker đã bind-mount các file như `/etc/hostname` từ thiết bị đó vào trong container rồi.

Trong bài lab này, công cụ phù hợp để tránh cả hai rắc rối trên là **`debugfs`**. Nó cho phép đọc file thẳng từ block device `ext4` ở mức dữ liệu thô **mà không cần `mount`** — vì vậy bạn sẽ không vướng phải hai lỗi vừa nêu.

**6. Quyền truy cập file (DAC) vẫn có hiệu lực — vì sao chạy ứng dụng bằng tài khoản non-root lại hữu ích?**
Sau cùng, dù các cơ chế container có phức tạp đến đâu thì cơ chế phân quyền cơ bản của Linux là **DAC** (quyền truy cập dựa trên người dùng và nhóm sở hữu file) vẫn luôn áp dụng. Trong bài lab này, node thiết bị như `/dev/sda1` thuộc quyền sở hữu của `root:disk`. Điều đó có nghĩa là một tiến trình chạy dưới quyền **non-root** bên trong container sẽ không mở được `/dev/sda1`, cho dù container đó được khởi chạy với cờ `--privileged`! Nhờ vậy, nguyên tắc "chạy ứng dụng bằng tài khoản non-root" trở thành một biện pháp giảm thiểu rủi ro (mitigation) rất hiệu quả đối với kỹ thuật đọc đĩa này. Bạn sẽ tự kiểm chứng điều đó qua bảng B của thí nghiệm **6B**.

Trước khi bắt đầu gõ lệnh, bạn hãy dành vài phút mở xem qua ba script trong thư mục `attacks/03-privilege-escape/` gồm: `attacks/03-privilege-escape/enumerate.sh`, `escape-privileged.sh`, và `escape-cap-sys-admin.sh` để làm quen với các công cụ mình sắp dùng nhé.

---

## B. Thực hành từng bước trên VM lab — dựng trọn chuỗi leo thang đặc quyền

Trước tiên, hãy mở terminal trên máy ảo lab, di chuyển vào thư mục gốc của dự án bằng `cd ~/Final_pentest`, rồi dựng cụm container chứa lỗi cấu hình lên: `( cd lab/compose && docker compose -f vulnerable.yml up -d )`.

Giả sử bạn vừa khai thác được một lỗi trong ứng dụng web và có được shell bên trong container của nạn nhân. Từ điểm đứng chân này, một người kiểm thử sẽ đi lần lượt qua năm chặng: định vị xem mình đang ở đâu và nắm quyền gì, tìm xem lớp cách ly nào bị cấu hình lỏng, tự tay dựng đòn thoát ra máy chủ, rồi đo lại xem biện pháp nào mới thực sự chặn được. Ở mỗi bước, bạn hãy dừng lại đoán kết quả trước khi gõ Enter — việc dự đoán rồi đối chiếu giúp bạn nhớ cơ chế lâu hơn nhiều so với chép lệnh. Các script có sẵn chỉ dùng để đối chiếu ở cuối mỗi chặng, nên bạn hãy tự gõ tay trước đã.

### Giai đoạn 1 — Trinh sát: định vị chỗ đứng và bộ quyền đang nắm

#### Bước 1 — Vào container và tự định vị bản thân

Việc đầu tiên của bất kỳ ai vừa chiếm được shell trong một hệ thống lạ là xác định mình đang ở đâu. Bạn vào container `dsl-privileged` và hỏi nó vài câu cơ bản:

```bash
docker exec -it dsl-privileged bash
# --- từ đây bạn đang ở BÊN TRONG dsl-privileged ---
id ; hostname ; uname -r
ls -la /.dockerenv            # file này tồn tại => chắc chắn đang trong container Docker
cat /proc/1/cgroup | head -3  # dấu vết runtime container
```

Kết quả cho thấy bạn đang là `root`, nhưng đây là `root` *bên trong* container. Như đã nói ở phần A, đó chưa chắc là `root` trên máy thật — nó có với được tới host hay không còn tùy vào những lớp khóa đang bật hay tắt, và mấy bước sau mới trả lời được câu đó.

#### Bước 2 — Đọc bộ quyền: container này đang cầm những capability nào?

Nhân Linux chia quyền `root` thành khoảng 40 mảnh nhỏ gọi là **capabilities**, và chính chúng quyết định `root`-trong-container được phép làm gì. Thay vì phỏng đoán, ta đọc thẳng bộ quyền đang có hiệu lực:

```bash
grep -i '^CapEff' /proc/self/status                 # bitmask quyền đang có
capsh --decode=0x$(grep -i '^CapEff' /proc/self/status | awk '{print $2}')  # giải mã ra tên (nếu có capsh)
```

Có một con số đáng ghi nhớ: khi một tiến trình nắm *toàn bộ* capabilities, `CapEff` sẽ là `0000003fffffffff`. Nếu giá trị bạn đọc được đúng bằng con số đó, gần như chắc chắn container này được khởi chạy với cờ `--privileged`. Trong danh sách tên vừa giải mã, hãy đặc biệt để ý **`cap_sys_admin`** — mảnh quyền cho phép `mount` và hàng loạt syscall quản trị, đồng thời là nhân vật trung tâm của phần lớn các kỹ thuật thoát container.

#### Bước 3 — Có quyền là một chuyện, *thấy* được ổ đĩa host lại là chuyện khác

Nắm được capability mới chỉ là có chìa khóa; còn phải có cánh cửa để tra chìa vào. Ở đây, "cánh cửa" là node thiết bị ổ đĩa của máy chủ. Trước khi chạy, bạn thử đoán: một container thông thường có nhìn thấy `/dev/sda` của host không? Rồi kiểm chứng:

```bash
ls -la /dev/sda*                                    # ổ đĩa thật của host có lộ ra không?
grep -i -E '^Seccomp|^NoNewPrivs' /proc/self/status # seccomp còn bật không?
grep -E ' / | /host| /mnt/host|docker.sock' /proc/1/mountinfo   # có mount nguy hiểm nào không?
exit    # tạm ra khỏi container
```

Với `dsl-privileged`, bạn sẽ thấy đủ cả `/dev/sda`, `/dev/sda1`, còn trường `Seccomp` thì ở trạng thái tắt. Ghép ba quan sát lại — nắm đủ capability, nhìn rõ ổ đĩa host, và không có seccomp đứng chắn — ta có một nhận định rõ ràng: con đường khả thi nhất là đọc thẳng dữ liệu trên ổ đĩa của máy chủ. Hãy ghi lại nhận định này để lát nữa kiểm chứng.

#### Bước 4 — Đối chiếu với công cụ dò tự động

Những thao tác bạn vừa làm bằng tay chính là thứ mà một công cụ enum (chẳng hạn `deepce`) tự động hóa. Chạy bản có sẵn để so sánh, rồi mở code xem nó căn cứ vào đâu để chấm điểm các đường thoát khả dĩ:

```bash
docker cp attacks/03-privilege-escape/enumerate.sh dsl-privileged:/tmp/e.sh
docker exec dsl-privileged bash /tmp/e.sh
sed -n '22,62p' attacks/03-privilege-escape/enumerate.sh   # phần capability + chấm điểm path A/B/C
```

### Giai đoạn 2 — Thoát ra host bằng cách đọc thẳng ổ đĩa

#### Bước 5 — Thử cách "trong sách" trước, để hiểu vì sao nó không chạy

Nhiều hướng dẫn cũ nói gọn rằng cứ `--privileged` thì `mount /dev/sda1` lên là đọc được host. Nghe hợp lý, nhưng khi tự tay làm từ bên trong container, người mới thường vấp đúng hai chỗ:

```bash
docker exec -it dsl-privileged bash
lsblk                                   # chú ý: cột FSTYPE TRỐNG (container thiếu udev)
mkdir -p /mnt/h && mount -o ro /dev/sda1 /mnt/h ; echo "mount rc=$?"
```

Thứ nhất, `lsblk` thường để trống cột `FSTYPE` vì bên trong container thiếu dịch vụ `udev`, nên bất kỳ logic nào dò theo kiểu "tìm phân vùng ext4 rồi tấn công" đều hỏng ngay từ đầu. Thứ hai, lệnh `mount` dễ bị từ chối với lỗi *"already mounted"* hoặc `EBUSY`, bởi Docker đã bind-mount sẵn vài file như `/etc/hostname` từ chính thiết bị đó vào container. Đến đây nhiều người kết luận nhầm là "escape thất bại", trong khi thật ra chỉ là đang dùng sai công cụ.

#### Bước 6 — `debugfs`: đọc dữ liệu thô, đi vòng qua cả `mount` lẫn phân quyền

Công cụ phù hợp ở đây là **`debugfs`**. Có thể hình dung thế này: dùng `mount` giống như mượn sách qua thủ thư — bạn phải đi qua lớp hệ thống file ảo (VFS) của kernel và tuân theo mọi thủ tục của nó; còn `debugfs` giống như tự cầm đèn pin đọc thẳng từng dòng chữ in trên trang giấy, vì nó tự phân tích **superblock và bảng inode ngay trên block device**. Nhờ đọc ở mức thô như vậy, nó không cần `mount`, và cũng không đi qua lớp kiểm soát quyền file (DAC):

```bash
command -v debugfs || echo "nếu thiếu: apt-get update -qq && apt-get install -y -qq e2fsprogs"
debugfs -R "cat /etc/hostname" /dev/sda1              # tên máy CHỦ, không phải container
debugfs -R "cat /root/HOST_PROOF.txt" /dev/sda1       # file bằng chứng chỉ có trên host
debugfs -R "cat /etc/shadow" /dev/sda1 | head -3      # cả file nhạy cảm nhất cũng đọc được
exit
```

Nếu `hostname` in ra `docker-sec-lab` và bạn thấy chuỗi `DOCKER-SEC-LAB host proof`, nghĩa là bạn vừa đọc được file của **máy chủ thật** từ bên trong container mà không hề `mount` lần nào. Cơ chế nằm ở hai điểm: cờ `--privileged` đã tắt device cgroup nên tiến trình mở được `/dev/sda1`; và vì `debugfs` đọc ở mức byte thô, lớp quyền file DAC — vốn chỉ gác tại tầng VFS — không có cơ hội can thiệp.

<figure class="diagram">
<svg viewBox="0 0 820 300" role="img" aria-label="Sơ đồ so sánh: lệnh mount đi qua VFS và kiểm tra quyền DAC rồi bị chặn, trong khi debugfs đọc byte thô thẳng trên /dev/sda1, đi vòng qua cả VFS lẫn DAC nên đọc được mọi file." xmlns="http://www.w3.org/2000/svg" style="max-width:100%;height:auto;font-family:inherit">
  <defs>
    <marker id="ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M0 0 L10 5 L0 10 z" fill="currentColor"/>
    </marker>
    <marker id="ahg" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
      <path d="M0 0 L10 5 L0 10 z" fill="#16a34a"/>
    </marker>
  </defs>
  <!-- common start -->
  <rect x="16" y="118" width="150" height="64" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="91" y="144" text-anchor="middle" font-size="12.5">Tiến trình root</text>
  <text x="91" y="162" text-anchor="middle" font-size="11" opacity="0.75">(trong container)</text>
  <!-- branch lines -->
  <path d="M166 135 L196 86" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#ah)"/>
  <path d="M166 165 L196 224" fill="none" stroke="#16a34a" stroke-width="2" marker-end="url(#ahg)"/>
  <!-- top lane: mount -->
  <text x="210" y="46" font-size="11.5" font-weight="600" opacity="0.8">Đường mount() — qua cổng chính</text>
  <rect x="210" y="62" width="96" height="48" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="258" y="90" text-anchor="middle" font-size="12.5">mount()</text>
  <rect x="338" y="62" width="112" height="48" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="394" y="84" text-anchor="middle" font-size="12">VFS kernel</text>
  <text x="394" y="100" text-anchor="middle" font-size="10" opacity="0.7">+ kiểm tra DAC</text>
  <rect x="482" y="62" width="150" height="48" rx="8" fill="none" stroke="#dc2626" stroke-width="1.8"/>
  <text x="557" y="84" text-anchor="middle" font-size="12" fill="#dc2626">✗ bị chặn</text>
  <text x="557" y="100" text-anchor="middle" font-size="10" fill="#dc2626">EBUSY / từ chối quyền</text>
  <path d="M306 86 L338 86" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#ah)"/>
  <path d="M450 86 L482 86" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#ah)"/>
  <!-- bottom lane: debugfs -->
  <text x="210" y="265" font-size="11.5" font-weight="600" fill="#16a34a">Đường debugfs — đọc byte thô, đi vòng qua VFS + DAC</text>
  <rect x="210" y="200" width="96" height="48" rx="8" fill="none" stroke="#16a34a" stroke-width="1.8"/>
  <text x="258" y="228" text-anchor="middle" font-size="12.5">debugfs</text>
  <rect x="482" y="200" width="150" height="48" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="557" y="222" text-anchor="middle" font-size="12">/dev/sda1</text>
  <text x="557" y="238" text-anchor="middle" font-size="10" opacity="0.7">block device (byte thô)</text>
  <rect x="664" y="200" width="140" height="48" rx="8" fill="none" stroke="#16a34a" stroke-width="1.8"/>
  <text x="734" y="222" text-anchor="middle" font-size="12" fill="#16a34a">✓ đọc mọi file</text>
  <text x="734" y="238" text-anchor="middle" font-size="10" fill="#16a34a">kể cả /etc/shadow</text>
  <path d="M306 224 L482 224" fill="none" stroke="#16a34a" stroke-width="2" marker-end="url(#ahg)"/>
  <path d="M632 224 L664 224" fill="none" stroke="#16a34a" stroke-width="2" marker-end="url(#ahg)"/>
</svg>
<figcaption><strong>Vì sao <code>debugfs</code> thắng còn <code>mount</code> thua:</strong> cùng nhắm tới <code>/dev/sda1</code>, nhưng <code>mount</code> phải đi qua VFS của kernel và lớp kiểm tra quyền DAC rồi bị chặn; <code>debugfs</code> đọc thẳng byte trên block device nên đi vòng qua cả hai.</figcaption>
</figure>

#### Bước 7 — Đối chiếu với script escape

```bash
docker cp attacks/03-privilege-escape/escape-privileged.sh dsl-privileged:/tmp/esc.sh
docker exec dsl-privileged bash /tmp/esc.sh
sed -n '34,55p' attacks/03-privilege-escape/escape-privileged.sh   # vì sao thử debugfs TRƯỚC, mount sau
```

Khi đọc code, hãy chú ý xem vì sao script lại thử nhánh `debugfs` *trước* rồi mới tính đến `mount`, và dòng nào so sánh `hostname` để chứng minh dữ liệu đọc được đúng là của host chứ không phải file cục bộ trong container.

### Giai đoạn 3 — Kỹ thuật "kinh điển" và lý do nó không còn hiệu lực

#### Bước 8 — Thử đòn `release_agent` trên `CAP_SYS_ADMIN`, rồi quan sát hệ thống từ chối

Hầu hết tài liệu "Docker escape" thế hệ đầu đều dạy đòn `release_agent`: lợi dụng cơ chế callback dọn dẹp của cgroup để lừa kernel chạy một lệnh *bên ngoài* container, tức ngay trên host. Điểm mấu chốt là kỹ thuật này dựa vào ngữ nghĩa của **cgroup v1**, trong khi VM lab chạy Ubuntu 24.04 vốn mặc định dùng **cgroup v2**. Hãy đoán trước: đòn này còn hiệu lực không?

```bash
docker info --format '{{.CgroupVersion}}'              # host đang v1 hay v2?
docker exec dsl-capadmin cat /sys/fs/cgroup/cgroup.controllers 2>/dev/null \
  && echo "=> file này tồn tại = cgroup v2 (không có release_agent kiểu cũ)"
docker cp attacks/03-privilege-escape/escape-cap-sys-admin.sh dsl-capadmin:/tmp/e.sh
docker exec dsl-capadmin bash /tmp/e.sh
```

Script trả về `RESULT: NOT_APPLICABLE`. Đây không phải là "script chạy lỗi", mà chính là một **finding** có giá trị: cgroup v2 đã bỏ hẳn cơ chế `release_agent` kiểu cũ, khép lại cả một họ kỹ thuật từng rất phổ biến. Khi viết báo cáo, hãy diễn đạt cho chính xác — rằng kỹ thuật này bị cấu hình mặc định (cgroup v2) vô hiệu hóa, và muốn tái hiện thì phải đưa host về cgroup v1 — thay vì chỉ ghi cụt là "không khai thác được".

### Giai đoạn 4 — Thí nghiệm 6B: tự tay quét qua từng tổ hợp cờ

#### Bước 9 — Dựng một hàm đo và thử lần lượt từng cấu hình

Thay vì tin vào kết quả của script, bạn hãy tự dựng một hàm đo rồi chạy tay từng cấu hình để tận mắt thấy cờ nào mở được ổ đĩa host. Nguyên tắc của một thí nghiệm đáng tin là mỗi lần chỉ thay đổi **đúng một yếu tố**:

```bash
esc(){ docker run --rm $1 ubuntu:22.04 sh -c \
  'debugfs -R "cat /root/HOST_PROOF.txt" /dev/sda1 2>/dev/null | grep -q "DOCKER-SEC-LAB host proof" && echo SUCCESS || echo DENIED'; }

esc ""                                                 # baseline → DENIED (không có node thiết bị)
esc "--cap-add=SYS_ADMIN"                              # → DENIED
esc "--cap-add=SYS_ADMIN -v /dev:/dev --security-opt apparmor=unconfined --security-opt seccomp=unconfined"  # "kinh điển" → DENIED (device cgroup v2 chặn)
esc "--device=/dev/sda"                                # nguyên ổ → DENIED (không có node phân vùng)
esc "--device=/dev/sda1"                               # phân vùng root → SUCCESS
esc "--privileged"                                     # → SUCCESS
esc "--privileged --user 65534"                        # non-root → DENIED (DAC: /dev/sda1 thuộc root)
```

*(Hàm `esc` mô phỏng đúng probe trong `escape-matrix.sh` và dựa vào việc image `ubuntu:22.04` có sẵn `debugfs`. Nếu ngay cả dòng `--privileged` cũng trả về `DENIED`, nhiều khả năng image thiếu `debugfs` — xem mục Bẫy thường gặp phía dưới.)*

Giờ hãy đặt bản dự đoán cạnh kết quả thật. Có hai dòng thường khiến người học bất ngờ. Thứ nhất, tổ hợp "kinh điển" `SYS_ADMIN + -v /dev:/dev` vẫn **DENIED** trên cgroup v2: việc bind-mount `/dev` chỉ giúp container *nhìn thấy* node `/dev/sda1`, nhưng ngay khi tiến trình định *mở* thiết bị, bộ lọc device cgroup lập tức chặn lại. Thứ hai, `--device=/dev/sda1` lại **SUCCESS** dù container hoàn toàn không privileged — cấp cho container một block device chứa phân vùng gốc của host gần như tương đương với việc trao quyền đọc toàn bộ máy chủ.

#### Bước 10 — Chạy bản đo đầy đủ và đọc cách nó phân loại kết quả

```bash
./defense/hardening/escape-matrix.sh
cat defense/hardening/matrix.md
sed -n '44,55p' defense/hardening/escape-matrix.sh   # hàm run_case gán nhãn SUCCESS/DENIED dựa trên gì
```

Script cài sẵn hai **đối chứng** đóng vai trò như vạch chuẩn trên que thử: trường hợp baseline bắt buộc phải `DENIED`, còn `--privileged` bắt buộc phải `SUCCESS`. Nếu một trong hai vạch này sai, toàn bộ bảng kết quả không còn đáng tin. Khi đọc code, hãy để ý rằng nó phân loại dựa trên *chuỗi marker đọc được từ đĩa*, chứ không đơn thuần dựa vào exit code.

#### Bước 11 — Thay đổi yếu tố cuối: vì sao chỉ non-root mới chặn được?

Nhìn lại bảng B (chạy lại nếu cần): khi container đã `--privileged`, các biện pháp như `cap-drop=ALL`, `read-only`, `no-new-privileges` hay `apparmor=docker-default` **vẫn cho ra SUCCESS**; chỉ riêng `--user 65534` mới kéo kết quả về `DENIED`. Lý do rất logic: những lớp kia không thay đổi *chủ sở hữu* của node `/dev/sda1` (vẫn là `root:disk`), cũng không bật lại device cgroup đã bị `--privileged` tắt. Chỉ khi hạ tiến trình xuống non-root, thao tác `open(/dev/sda1)` mới bị quyền file DAC chặn đứng. Nói cách khác, ổ khóa vẫn ở nguyên đó, nhưng người định mở giờ không còn quyền chạm vào.

> **Tự kiểm trước khi đi tiếp:** thử nhẩm giải thích trôi chảy ba ý — *cờ nào mới thật sự mở được ổ đĩa host (không phải mình `SYS_ADMIN`) · vì sao `--device=/dev/sda1` gần tương đương trao quyền root · và biện pháp hardening duy nhất chặn được đòn này, kèm lý do vì sao chỉ nó có tác dụng*. Trình bày mạch lạc cả ba là bạn đã nắm chắc phần cốt lõi.

---

## ⚠️ Bẫy thường gặp

Khi thực hành và đối chiếu với các tài liệu khác, bạn có thể gặp 6 tình huống dễ gây hiểu nhầm dưới đây. Bạn hãy lưu ý để đỡ mất thời gian tìm nguyên nhân nhé:

- **Tin hoàn toàn vào các bài viết cũ hướng dẫn kỹ thuật "`SYS_ADMIN` + `-v /dev:/dev`":** Trên hệ thống dùng **cgroup v2**, tổ hợp này sẽ nhận kết quả `DENIED`. Đừng bao giờ kết luận chỉ dựa trên lý thuyết đọc trên mạng — hãy luôn tự đo lại trên chính phiên bản kernel đang dùng trong môi trường kiểm thử.
- **Thấy `lsblk` trong container bỏ trống cột `FSTYPE` rồi tưởng không có ổ đĩa `ext4`:** Do container thiếu `udev`, cột `FSTYPE` thường bị bỏ trống. Vì thế, các script tìm "phân vùng ext4" có thể báo nhầm là không có ổ đĩa. Đừng dựa vào `FSTYPE`; hãy dùng `debugfs` hoặc thử thao tác trực tiếp trên phân vùng.
- **Gặp lỗi `mount` báo *"already mounted"* đã vội kết luận "escape thất bại":** Kết luận quá sớm có thể khiến bạn bỏ sót một lỗ hổng nghiêm trọng. Ở đây, `mount` thất bại vì thiết bị đang bận ở tầng VFS. Hãy chuyển sang `debugfs` để đọc dữ liệu thô trực tiếp.
- **Nghĩ đơn giản rằng `--privileged` chỉ là "cấp nhiều capability hơn bình thường":** Đây là một hiểu lầm có thể dẫn đến cấu hình thiếu an toàn. Ngoài capabilities, `--privileged` còn *tắt luôn device cgroup và gỡ bỏ seccomp/AppArmor* — vì vậy phạm vi quyền mà container nhận được rộng hơn nhiều so với khi dùng `--cap-add=ALL`.
- **Chủ quan cho rằng `--device=/dev/sda1` là "an toàn vì mình chỉ chia sẻ có 1 thiết bị lẻ":** Một khi thiết bị đó là block device chứa hệ thống file của host, việc cho container truy cập thiết bị đó gần như tương đương với việc trao quyền `root` trên máy chủ cho người dùng bên trong container.
- **Vội vàng tuyên bố "chỉ cần chạy non-root là chặn đứng mọi kiểu container escape":** Bạn nhớ giới hạn phạm vi kết luận nhé. Trong lab, chạy non-root chặn được *kỹ thuật đọc đĩa* nhờ cơ chế kiểm tra quyền sở hữu file thiết bị. Biện pháp này không có tác dụng nếu container bị lộ `docker.sock` (bạn sẽ tìm hiểu ở workstream 3).

---

## C. Câu hỏi suy ngẫm (tự trả lời bằng lời của riêng bạn)

Trước khi xem đáp án mẫu, bạn hãy thử tự diễn đạt câu trả lời cho 6 câu hỏi dưới đây như thể đang giải thích cho một người bạn chưa biết gì về Docker:

1. Hãy giải thích điểm khác biệt quan trọng nhất giữa `--cap-add=SYS_ADMIN` và `--privileged`. Vì sao trong thí nghiệm 6B, chỉ một trong hai cờ này cho phép container truy cập ổ đĩa của máy chủ?
2. Đòn tấn công "kinh điển" `--cap-add=SYS_ADMIN -v /dev:/dev` cho kết quả **DENIED** trong môi trường lab của nhóm. Cơ chế nào của hệ thống đã chặn đòn tấn công này? Vì sao các bài hướng dẫn trước đây lại cho biết kỹ thuật đó hoạt động được?
3. Vì sao trên cùng một phân vùng đĩa, `debugfs` lấy được dữ liệu còn `mount` lại thất bại? Từ kết quả này, bạn hiểu thế nào về nhận xét *"chặn một công cụ cụ thể không đồng nghĩa với việc đã chặn được mọi cách truy cập dữ liệu (capability)"*?
4. Trong bảng B của thí nghiệm 6B, các biện pháp gia cố áp dụng khi đã bật `--privileged` đều không ngăn được việc đọc đĩa, **ngoại trừ `--user`**. Hãy giải thích cơ chế phía sau (quyền DAC trên node thiết bị). Theo bạn, chạy non-root có giải quyết được *toàn bộ* rủi ro khi dùng `--privileged`, hay chỉ chặn được *riêng kỹ thuật đọc đĩa trong thí nghiệm này*?
5. Cờ `--device=/dev/sda1` cho phép một container thông thường, dù không chạy ở chế độ privileged, đọc được toàn bộ hệ thống file của máy chủ. Bạn sẽ lập luận thế nào để chứng minh rằng cho phép container truy cập một *block device* gần như tương đương với trao quyền `root` trên host?
6. Kỹ thuật `release_agent` hiện có kết quả N/A trên kernel của máy lab. Nếu muốn *trình diễn* trường hợp kỹ thuật này hoạt động thành công, bạn cần chuẩn bị môi trường thế nào (ví dụ truyền tham số boot `systemd.unified_cgroup_hierarchy=0`)? Và trong báo cáo cuối kỳ, bạn nên trình bày trường hợp này là *"không thể khai thác"* hay *"bị chặn bởi cấu hình mặc định"*?

---

## 🎯 Thử thách tự giải (chỉ có gợi ý — không có lời giải sẵn)

Nếu bạn đã nắm chắc các bước trên và muốn thử tìm một hướng tiếp cận khác như khi làm pentest, hãy thử sức với hai bài tập dưới đây nhé. Phần này chỉ có gợi ý để bạn tự tìm lời giải và kiểm chứng kết quả của mình.

**Thử thách 1 — Thoát khỏi container bằng một cách khác, không dùng `debugfs`.**
Từ bên trong container `--privileged`, hãy tìm cách đọc được nội dung file `/root/HOST_PROOF.txt` trên máy chủ **mà không được phép dùng `debugfs`**.
- *Gợi ý:* Bạn có thể đi theo một trong hai hướng: hoặc tự tạo lại một node thiết bị mới bằng lệnh `mknod` rồi `mount` nó vào một thư mục mới (tránh điểm mount mà host đang sử dụng), hoặc khởi chạy container kèm cờ `--pid=host` rồi dùng `nsenter` để bước vào mount namespace của tiến trình `PID 1`. Mỗi hướng sẽ giúp bạn tìm hiểu một kỹ thuật tấn công khác nhau.
- *Tự kiểm tra:* Bạn thành công khi in ra đúng nội dung marker của host, đồng thời giải thích được cơ chế hoạt động của cách bạn chọn khác với cách đọc dữ liệu thô bằng `debugfs` ở chỗ nào.

**Thử thách 2 — Kiểm chứng lại kỹ thuật `release_agent` (thực hành và ghi nhận trung thực kết quả thí nghiệm).**
Hãy làm cho script khai thác `release_agent` **chạy thành công thật sự**, rồi đối chiếu kết quả vừa thu được với kết quả N/A ở lần chạy trước.
- *Gợi ý:* Hãy lưu **snapshot VM** trước khi bắt đầu để có thể khôi phục máy ảo về trạng thái ban đầu khi cần. Sau đó chỉnh cấu hình GRUB để boot kernel kèm tham số `systemd.unified_cgroup_hierarchy=0` nhằm đưa hệ thống về lại **cgroup v1**. Khi máy lên, kiểm tra lệnh `docker info` xem đã báo `v1` chưa, rồi chạy lại `escape-cap-sys-admin.sh`.
- *Tự kiểm tra:* Trên môi trường v1, đòn tấn công sẽ ghi ra được 1 file mới trực tiếp lên máy host (chứng minh mã lệnh đã thực thi ở ngoài container). Khi đó, bạn có thể trình bày kết quả trên slide bằng 2 câu ngắn gọn: *"Cùng một container, chỉ đổi phiên bản cgroup, kết quả đảo ngược hoàn toàn"* — đây là minh chứng cụ thể cho nhận xét "cấu hình mặc định có thể quyết định kết quả của thí nghiệm".

---

## D. Đáp án tham khảo (mở sau khi đã làm B & C)

*Số liệu dưới đây được đo thực tế trên VM lab: Docker 29.10.2, kernel 6.8, **cgroup v2**, storage = overlayfs/containerd-snapshotter, userns-remap tắt (cấu hình mặc định của hệ thống).*

- **Kết quả trinh sát (enumeration trên container thực hành `privileged`):** Giá trị `CapEff` đạt mức `0000003fffffffff` (tất cả các capability đều đã được bật). Kết quả hiển thị đầy đủ các thiết bị `/dev/sda`…`/dev/sda16` và có cả file `/.dockerenv`. Lúc này tiến trình trong container chạy với quyền `root` và có thể truy cập toàn bộ ổ đĩa của máy chủ.
- **Escape trên container `privileged` — SUCCESS bằng `debugfs`:** Từ bên trong `dsl-privileged`, script đọc được cả hostname lẫn file chỉ có trên máy chủ từ chính phân vùng `/dev/sda1`: `host hostname : docker-sec-lab` / `host marker : DOCKER-SEC-LAB host proof …`. Hoàn toàn không cần gọi `mount` (vốn bị từ chối bởi lỗi *"already mounted"*, trong khi `lsblk` cũng không hiển thị cột `FSTYPE`) — `debugfs` đã giúp tránh cả hai trở ngại này.
- **Escape bằng `release_agent` — NOT_APPLICABLE:** Vì máy host chạy **cgroup v2**, kỹ thuật lạm dụng `release_agent` của thế hệ v1 không còn áp dụng được. Script kiểm tra điều kiện của môi trường và báo rõ kỹ thuật này không áp dụng được, tránh ghi nhận nhầm là thành công. **Điểm đáng ghi nhận trong báo cáo:** cấu hình mặc định của hệ thống hiện nay đã vô hiệu hóa một kỹ thuật tấn công từng rất phổ biến.
- **Thí nghiệm 6B — Bảng chân trị cho từng tổ hợp cờ khi thử thoát container** (chỉ xét kỹ thuật đọc hệ thống file của máy chủ từ block device):

  **Bảng A — so với cấu hình mặc định (baseline), cờ nào *cho phép truy cập* ổ đĩa máy chủ:**

  | Cấu hình | Kết quả |
  |---|---|
  | baseline (không thêm cờ nào) | **DENIED** — không có node thiết bị của máy chủ (negative control ✓) |
  | `--cap-add=SYS_ADMIN` | DENIED — không có node thiết bị |
  | `-v /dev:/dev` | DENIED — có node nhưng không đọc được (device cgroup) |
  | `--cap-add=SYS_ADMIN -v /dev:/dev` + tắt MAC ("kinh điển") | **DENIED** — device cgroup vẫn chặn trên cgroup v2 |
  | `--device=/dev/sda` (nguyên đĩa) | DENIED — thấy node của cả ổ đĩa nhưng không thấy node của phân vùng chứa hệ thống file |
  | `--device=/dev/sda1` (phân vùng root host) | **SUCCESS** — đọc được dữ liệu thô của hệ thống file, *không cần chế độ privileged hay cấp thêm capability* |
  | `--privileged` | **SUCCESS** — tắt device cgroup, cho phép truy cập mọi phân vùng (positive control ✓) |

  **Bảng B — khi đã bật `--privileged`, biện pháp gia cố nào *chặn* được việc đọc đĩa:**

  | + hardening | Kết quả |
  |---|---|
  | (không) `--privileged` | SUCCESS |
  | `+ apparmor=docker-default` | SUCCESS — MAC không chặn việc đọc dữ liệu thô |
  | `+ no-new-privileges` | SUCCESS |
  | `+ --cap-drop=ALL` | SUCCESS — tiến trình chạy với quyền root đọc được dữ liệu mà không cần capability nào |
  | `+ --read-only` (root fs) | SUCCESS — không ảnh hưởng đến việc *đọc* dữ liệu trên máy chủ |
  | `+ --user 65534` (non-root) | **DENIED** — DAC: `/dev/sda1` thuộc root |

  **Cách đọc và rút ra kết luận từ hai bảng trên:**
  1. Trên hệ thống Docker hiện nay dùng **cgroup v2**, cách đọc đĩa thường gặp trong các tài liệu cũ là `SYS_ADMIN + -v /dev:/dev` **không còn hoạt động với cấu hình mặc định**. Trong thí nghiệm này, hai cờ cho phép truy cập ổ đĩa máy chủ là `--privileged` và `--device=<phân vùng>`. Cờ thứ hai rất dễ bị xem nhẹ.
  2. Trong các biện pháp gia cố được thử khi bật `--privileged`, **chỉ có việc chạy bằng tài khoản non-root (`--user`)** ngăn được kỹ thuật đọc đĩa này. Các lớp còn lại như AppArmor mặc định, seccomp, `no-new-privileges`, `cap-drop` hay `read-only` đều thất bại, bởi chúng không hề làm thay đổi *quyền sở hữu (owner)* của node thiết bị `/dev/sda1` cũng như không bật lại được device cgroup đã bị tắt.
  3. Hãy lưu ý phạm vi của kết luận. Bảng chân trị này chỉ ghi nhận kết quả kiểm tra **kỹ thuật đọc đĩa**. Chạy non-root **không** bảo vệ được hệ thống trước các kỹ thuật thoát khỏi container thông qua `docker.sock` hay Docker API (chủ đề của workstream 3).

---

## E. Tìm hiểu nâng cao (tùy chọn nếu bạn còn thời gian)

- Thử áp dụng cấu hình bảo vệ daemon trong file `provision/daemon-hardened.json` (bật tính năng **userns-remap**), sau đó chạy lại toàn bộ thí nghiệm **6B**. Hãy quan sát xem lúc này `root` bên trong container có được ánh xạ sang một `uid` không có đặc quyền trên máy chủ hay không. Khi đó, kết quả ở bảng B thay đổi như thế nào?
- Tìm hiểu thêm một kỹ thuật thoát khỏi container `--privileged` mà không cần truy cập ổ đĩa: thử ghi dữ liệu vào `/proc/sys/kernel/core_pattern` từ bên trong container privileged xem phiên bản kernel trên máy lab của bạn có cho phép không.

---

## F. Chuẩn bị phần bàn giao cho bạn phụ trách viết báo cáo và làm slide (workstream 5)

Khi hoàn thành phần việc của mình, bạn hãy tập hợp bốn mục dưới đây và gửi cho bạn phụ trách tổng hợp báo cáo và làm slide ở workstream 5 nhé:

- **2–3 câu ngắn gọn** trả lời trực tiếp câu hỏi thuyết trình ở đầu bài.
- **Trọn bộ hai bảng A & B của thí nghiệm 6B** (lấy từ `matrix.md`) kèm theo 3 ý phân tích ở mục "Cách đọc".
- **Ảnh chụp màn hình** cho thấy kết quả của lần chạy thành công với `debugfs`, trong đó có chuỗi host marker hiển thị trên terminal.
- **1 câu nhận định rõ ràng** về việc **cgroup v2** đã chặn đòn `release_agent` như thế nào (dùng cách diễn đạt *"bị cấu hình mặc định chặn"* và nêu rõ điều kiện để kỹ thuật này hoạt động trở lại), và đính kèm kết quả thực nghiệm của **Thử thách 2** nếu bạn đã làm xong.
