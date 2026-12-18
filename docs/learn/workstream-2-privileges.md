# Workstream 2 — Container Privileges

> **Câu hỏi của bạn trên sân khấu:** *"Quyền/cờ nào thật sự biến container thành root trên host — và hardening nào thật sự chặn được?"*

Chủ mảng: ____________  ·  Fixture lab: `dsl-privileged`, `dsl-capadmin` (lỗi) · `dslh-workload` (hardened)  ·  Thí nghiệm bạn sở hữu: **6B (bảng chân trị cờ escape)**

Nếu đây là lần đầu bạn tự tay làm một bài lab về *container escape*, đừng lo lắng nếu những thuật ngữ như `capability`, `cgroup` hay `block device` nghe có vẻ hơi "nặng đô". Cứ đi thong thả từng bước cùng mình. Ở mỗi bước thực hành, bạn hãy tập một thói quen nhỏ của dân làm bảo mật: khoan bấm Enter ngay, dừng lại vài giây đoán thử xem chuyện gì sắp xảy ra, chạy lệnh để xem thực tế trả lời ra sao, rồi cùng mở script ra xem cơ chế bên dưới kernel vận hành thế nào. Nhớ khoan kéo xuống phần **Đáp án tham khảo** ở cuối bài nhé — khoảnh khắc bạn tự tay đọc được file của máy chủ thật từ bên trong một container bị nhốt kín sẽ thú vị hơn đọc lời giải sẵn rất nhiều.

---

## A. Chuyện gì đang giữ chân một container? (Nền tảng cần nắm)

Trước khi tìm cách "vượt ngục" khỏi container, chúng ta cần hiểu bức tường giam giữ nó thực chất được xây bằng gì. Nắm chắc 6 ý cốt lõi dưới đây, bạn không chỉ làm lab trôi chảy mà còn tự tin trả lời bất kỳ câu hỏi phản biện nào của giảng viên.

**1. `root` trong container không phải là `root` trên máy thật — nhưng đôi khi chỉ cách đúng một chiếc cờ.**
Hãy hình dung container giống như một căn phòng khách sạn. Khi bạn là `root` ở bên trong, bạn có toàn quyền sắp xếp lại bàn ghế trong căn phòng đó, nhưng không được phép đập tường sang phòng bên cạnh hay tự ý bước vào phòng kỹ thuật của cả tòa nhà. Mặc định, Docker "rút nanh" `root` bên trong container bằng nhiều lớp khóa cùng lúc: tước bớt quyền hệ thống (**capabilities**), chặn các lời gọi hệ thống nhạy cảm bằng **seccomp** và **AppArmor**, rồi giới hạn tầm nhìn bằng **namespaces**. Thế nhưng ngoài đời thực, nhiều admin khi thấy ứng dụng báo lỗi thiếu quyền lại tặc lưỡi thêm vài chiếc cờ lúc `docker run` cho "đỡ phiền" — và chính những chiếc cờ làm yếu hàng rào ấy là nơi các lỗ hổng escape bắt đầu.

**2. Capabilities và chiếc búa tạ mang tên `--privileged`.**
Trên Linux truyền thống, quyền `root` giống như một chiếc chìa khóa vạn năng mở được mọi cánh cửa. Để hạn chế rủi ro, nhân Linux hiện đại chia quyền `root` thành khoảng ~40 mảnh nhỏ gọi là **capabilities** — mảnh chuyên chỉnh giờ hệ thống, mảnh chuyên quản lý mạng, v.v. Trong số đó, mảnh quyền lực và nguy hiểm bậc nhất là **`CAP_SYS_ADMIN`** (cho phép `mount` và gọi hàng loạt syscall quản trị hệ thống). Còn cờ `--privileged` thì sao? Đừng nhầm nó với việc "cấp thêm vài quyền". `--privileged` thực chất là một chiếc búa tạ đập phẳng mọi bức tường: nó trao *tất cả* capabilities cho container, **đồng thời tắt luôn bộ lọc thiết bị (device cgroup) và gỡ bỏ cả hai lớp giáp seccomp lẫn AppArmor**.

**3. Device cgroup — người gác cổng thầm lặng chặn đường đọc ổ đĩa.**
Đây là chi tiết giải thích vì sao rất nhiều bài hướng dẫn pentest cũ trên mạng đem chạy hôm nay lại thất bại. Kể cả khi `root` trong container đã nắm trong tay `CAP_SYS_ADMIN`, nó vẫn không thể tùy tiện chạm vào ổ cứng vật lý của máy chủ như `/dev/sda`. Lý do là bên dưới kernel có một người gác cổng tên là **device cgroup** (trên **cgroup v2**, bộ điều khiển này hoạt động bằng **eBPF**). Người gác cổng này cầm một danh sách trắng (allow-list) cực kỳ khắt khe: container mặc định chỉ được phép mở vài thiết bị ảo vô hại (như `/dev/null`, `/dev/random`), chứ **tuyệt đối không có** ổ đĩa host như `/dev/sda`. Lát nữa ở thí nghiệm **6B**, bạn sẽ tự tay đo đạc sức mạnh của chốt chặn này.

**4. Sự chuyển dịch từ `cgroup v1` sang `cgroup v2` làm thay đổi cuộc chơi.**
Nếu bạn từng tìm đọc các blog về Docker escape, gần như chắc chắn bạn đã nghe danh đòn tấn công `release_agent` — lợi dụng một cơ chế callback dọn dẹp của cgroup để lừa kernel chạy lệnh ngay trên máy host. Tuy nhiên, kỹ thuật lẫy lừng đó sống dựa vào ngữ nghĩa của **cgroup v1**. Các bản phân phối hiện đại như Ubuntu 22.04/24.04 đều đã chuyển mặc định sang **cgroup v2**, vốn bỏ hẳn cơ chế phơi `release_agent` kiểu cũ. Kết quả là đòn tấn công đó nay *bị mặc định chặn đứng*. Khi đi làm pentest hay viết báo cáo đồ án, việc bạn kiểm chứng, hiểu rõ nguyên nhân và báo cáo trung thực chuyện này chính là một **finding thực thụ**, chứ không phải một ca "chạy tool bị lỗi".

**5. Đọc thẳng ổ đĩa bằng `debugfs` để né hai cái bẫy quen thuộc.**
Về nguyên tắc, nếu container mở được block device chứa phân vùng gốc (root-fs) của máy host, nó có thể đọc sạch mọi file trên máy thật. Nhưng khi bắt tay vào làm từ bên trong container, người mới rất dễ sập hai cái bẫy sau:
- Gõ lệnh `lsblk` trong container thường **không hiện cột `FSTYPE`** (vì bên trong thiếu dịch vụ `udev`). Những ai viết logic tự động kiểu *"tìm phân vùng nào ghi chữ ext4 để tấn công"* sẽ trượt ngay từ bước đầu.
- Khi cố chạy lệnh `mount` phân vùng đó ra một thư mục để đọc, hệ thống có thể từ chối với thông báo *"already mounted"*, bởi chính Docker đã bind-mount các file như `/etc/hostname` từ thiết bị đó vào trong container rồi.

Để không vướng vào hai rắc rối này, công cụ "chắc ăn" nhất là **`debugfs`**. Nó cho phép đọc file thẳng từ block device `ext4` ở mức dữ liệu thô **mà không cần `mount`** — nhẹ nhàng đi vòng qua cả hai cái bẫy trên.

**6. Quyền file cơ bản (DAC) vẫn đứng vững — sức mạnh bất ngờ của non-root.**
Sau cùng, dù các cơ chế container có phức tạp đến đâu thì luật phân quyền cơ bản nhất của Linux là **DAC** (quyền sở hữu user/group thông thường) vẫn luôn áp dụng. Bản thân node thiết bị như `/dev/sda1` thuộc quyền sở hữu của `root:disk`. Điều đó có nghĩa là một tiến trình chạy dưới quyền **non-root** bên trong container sẽ không tài nào mở được `/dev/sda1`, cho dù container đó được khởi chạy với cờ `--privileged` đi chăng nữa! Nhờ vậy, nguyên tắc "chạy ứng dụng bằng user non-root" trở thành một biện pháp giảm thiểu rủi ro (mitigation) mạnh đến bất ngờ trước kỹ thuật đọc đĩa này — điều bạn sẽ chứng minh rõ ràng ở bảng B của thí nghiệm **6B**.

Trước khi bắt đầu gõ lệnh, bạn hãy dành vài phút mở xem qua ba script trong thư mục `attacks/03-privilege-escape/` gồm: `attacks/03-privilege-escape/enumerate.sh`, `escape-privileged.sh`, và `escape-cap-sys-admin.sh` để quen mặt các công cụ mình sắp dùng nhé.

---

## B. Thực hành từng bước trên VM lab

Trước tiên, hãy mở terminal trên máy ảo lab, di chuyển vào thư mục gốc của dự án bằng lệnh `cd ~/Final_pentest`, rồi dựng cụm container chứa lỗi cấu hình lên bằng lệnh: `( cd lab/compose && docker compose -f vulnerable.yml up -d )`.

### Bước 1 — Trinh sát từ bên trong container `privileged` (khởi động làm nóng)

Trong một ca kiểm thử thực tế, giả sử bạn vừa khai thác được lỗi ứng dụng web và chui được vào bên trong một container. Việc đầu tiên cần làm luôn là ngó quanh xem căn phòng đang nhốt mình rộng hẹp thế nào, có ổ khóa nào bị bỏ quên không.

Khoan gõ lệnh vội. Bạn thử đoán nhanh trong đầu một câu thôi: nếu đứng bên trong một container bình thường, không cấu hình gì đặc biệt, liệu bạn có nhìn thấy ổ cứng thật `/dev/sda` của máy chủ không?

Giờ hãy chép script trinh sát vào container `dsl-privileged` và chạy thử xem sao:

```bash
docker cp attacks/03-privilege-escape/enumerate.sh dsl-privileged:/tmp/e.sh
docker exec dsl-privileged bash /tmp/e.sh
```

Hãy quan sát kết quả vừa trượt qua trên màn hình. Bạn sẽ thấy trường `CapEff` mang một dãy số cực lớn (báo hiệu toàn bộ capabilities đều đã được bật), và đáng chú ý nhất là dưới mục "host block devices", ổ cứng `/dev/sda` hiện ra rõ mồn một. Với một container thông thường, bạn sẽ chẳng bao giờ thấy nó; nhưng ở đây, cánh cửa dẫn thẳng ra ổ đĩa máy chủ đang mở sẵn chờ chúng ta.

### Bước 2 — Thoát khỏi container `privileged` bằng `debugfs` (bước trọng tâm)

Đã thấy ổ đĩa máy chủ ngay trước mắt, bước tiếp theo tất nhiên là thử thò tay ra ngoài đọc dữ liệu của host. Nhưng khoan chạy script tấn công đã — hãy lấy giấy ghi nhanh dự đoán của bạn cho ba câu hỏi này: container chạy `--privileged` có đọc được file tuyệt mật như `/etc/shadow` của host không? Nó sẽ đọc bằng cách `mount` phân vùng lên, hay đọc *thẳng* từ block device? Và theo bạn, vì sao câu lệnh quen thuộc `mount /dev/sda1 /mnt` ở đây lại dễ bị từ chối với lỗi *"already mounted"*?

Giờ chúng ta chạy thật để xem thực tế trả lời thế nào nhé:

```bash
docker cp attacks/03-privilege-escape/escape-privileged.sh dsl-privileged:/tmp/esc.sh
docker exec dsl-privileged bash /tmp/esc.sh
```

Nhìn kỹ những dòng vừa in ra trên màn hình: chuỗi xác nhận "host proof" cùng với `hostname` của máy chủ thật đã xuất hiện ngay từ *bên trong* container — dù từ đầu đến cuối chúng ta **chưa hề `mount`** bất kỳ phân vùng nào!

Tại sao phép màu này lại chạy được? Hãy lật mở cơ chế bên dưới để thấy mọi thứ hoàn toàn logic:
- Khi admin bật `--privileged`, Docker đã **tắt hẳn device cgroup**. Không còn người gác cổng chặn ở cửa, container thoải mái nhìn thấy và gọi lệnh mở (open) trực tiếp lên mọi block device của máy chủ (`/dev/sda*`).
- Thay vì gọi lệnh `mount` (vốn bị kernel từ chối với mã lỗi bận `EBUSY` vì hệ thống file đó đang được máy host sử dụng), script đã dùng `debugfs`. Hãy hình dung `mount` giống như việc bạn làm thủ tục mượn sách qua thủ thư (lớp hệ thống file ảo VFS của kernel), còn `debugfs` là việc bạn cầm đèn pin đọc thẳng từng dòng chữ in trên trang giấy thô: công cụ này tự mình phân tích **superblock và bảng inode ngay trên `/dev/sda1`**.
- Cũng chính vì không đi qua kernel-mount và lớp VFS, `debugfs` **bỏ qua toàn bộ quyền kiểm soát truy cập file (DAC)** bên trong phân vùng đó. Dù file trên máy chủ có đặt quyền khắt khe đến mấy, một khi block device đã mở được ở mức thô thì mọi dữ liệu bên trong đều đọc được hết.

Để hiểu trọn vẹn hơn, bạn hãy mở file `attacks/03-privilege-escape/escape-privileged.sh` lên đọc code bên trong. Thử tìm xem vì sao script lại chủ động thử nhánh `debugfs` *trước* rồi mới tính đến `mount`? Và dòng lệnh nào đóng vai trò so sánh `hostname` để chứng minh thuyết phục rằng dữ liệu vừa lấy được thực sự nằm trên máy host chứ không phải file cục bộ của container?

Bây giờ, hãy thử làm một phép thử nhỏ bằng cách **đổi đúng một biến số**: giả sử bạn bỏ cờ `--privileged` đi, rồi chạy lại bài kiểm tra với tổ hợp cờ "kinh điển" từng làm mưa làm gió trên các diễn đàn cũ là `--cap-add=SYS_ADMIN -v /dev:/dev`. Hãy đoán thử kết quả trước khi chạy nhé. Khi chạy thật, bạn sẽ thấy mình vẫn **KHÔNG** đọc được ổ đĩa, dù container đã có quyền `SYS_ADMIN` và nhìn thấy rõ ràng node `/dev/sda1` nằm trong `/dev`! Thủ phạm chặn bạn lại chính là **device cgroup**: việc bind-mount `-v /dev:/dev` chỉ giúp bạn nhìn thấy "cái nắm cửa" `/dev/sda1`, nhưng ngay khoảnh khắc tiến trình định vặn nắm cửa để *mở* thiết bị, bộ lọc của device cgroup vẫn lập tức gạt tay bạn ra.

Trước khi chuyển sang bước kế tiếp, bạn hãy thử tự kiểm tra bằng cách nhẩm giải thích cho đồng đội cùng nhóm ba câu ngắn: *cờ `privileged` đã phơi bày cái gì ra · `debugfs` làm được điều gì mà `mount` chịu thua · và vì sao cơ chế phân quyền file (DAC) lại bị vô hiệu hóa khi đọc thô*. Giải thích trôi chảy ba điểm này là bạn đã nắm trọn trái tim của bài lab rồi.

### Bước 3 — Thử đòn `release_agent` kinh điển (và xem hệ thống từ chối)

Ở bước vừa rồi, bạn đã thấy một mẹo tấn công cũ bị chặn lại bởi kiến trúc hiện đại. Giờ chúng ta sẽ thử tiếp một kỹ thuật còn nổi tiếng hơn nữa, có mặt trong hầu hết các tài liệu dạy "Docker escape" thế hệ đầu: đòn tấn công qua `release_agent` trên container được cấp quyền `CAP_SYS_ADMIN` (`dsl-capadmin`).

Hãy đoán thử xem: trên nhân Linux của bản Ubuntu 24.04 mà máy lab đang chạy, đòn `release_agent` trứ danh này liệu có phát huy tác dụng không?

Chạy ba dòng lệnh dưới đây để vừa thử nghiệm vừa kiểm tra phiên bản cgroup của máy chủ:

```bash
docker cp attacks/03-privilege-escape/escape-cap-sys-admin.sh dsl-capadmin:/tmp/e.sh
docker exec dsl-capadmin bash /tmp/e.sh
docker info --format '{{.CgroupVersion}}'     # xác nhận host cgroup version
```

Màn hình trả về dòng chữ rất rõ ràng: `RESULT: NOT_APPLICABLE`, kèm lời giải thích rằng máy host đang sử dụng **cgroup v2**.

Khoan nghĩ rằng "chán thế, script không chạy được"! Hiểu được vì sao nó bị chặn mới là thứ phân biệt một kỹ sư bảo mật thực thụ với người chỉ biết chạy tool có sẵn. Ở thế hệ **cgroup v1** cũ, hệ thống quản lý tài nguyên có một file cấu hình tên là `release_agent`. Quy tắc của nó là: mỗi khi một nhóm cgroup không còn tiến trình nào bên trong (trở nên rỗng), kernel sẽ tự động kích hoạt chương trình có đường dẫn ghi trong `release_agent` để dọn dẹp — và điểm chí mạng là chương trình ấy được kernel chạy **với tư cách máy host, nằm hoàn toàn bên ngoài container**. Kẻ tấn công ngày xưa chỉ cần ghi đường dẫn script độc hại vào `release_agent`, tạo một tiến trình con cho chạy xong rồi thoát để cgroup rỗng đi là nghiễm nhiên chiếm quyền host.

Thế nhưng khi chuyển sang **cgroup v2**, Linux đã thay đổi hoàn toàn mô hình thông báo trạng thái và **khai tử cơ chế `release_agent` kiểu cũ**. Không còn file đó để ghi đè, cả con đường tấn công tự khắc biến mất. Đây là một ví dụ cực hay về việc *"một thiết lập mặc định mới có thể xóa sổ cả một lớp kỹ thuật tấn công cũ"*.

Bạn hãy thử dừng lại vài giây và tự hỏi: vì sao kết quả `NOT_APPLICABLE` này lại là một *finding* rất đáng trân trọng trong báo cáo nghiên cứu, chứ không phải "kịch bản dở"? Và khi viết report cho nhóm, bạn nên diễn đạt lỗ hổng này là *"không thể khai thác"* hay là *"bị cấu hình mặc định chặn (chỉ chạy lại khi có điều kiện X)"*?

### Bước 4 — Thí nghiệm 6B: Bảng chân trị cờ escape (phần đinh của mảng bạn phụ trách)

Nãy giờ chúng ta đã đi qua từng mảnh ghép rời rạc. Bây giờ là lúc ghép tất cả lại thành vũ khí sắc bén nhất mà bạn sẽ mang lên slide thuyết trình: **Thí nghiệm 6B**. Thay vì nói chung chung "cờ này nguy hiểm lắm", bạn sẽ đưa ra một bảng chân trị đo đạc rạch ròi từng tổ hợp cờ một.

Trước khi cho máy tự động chạy phép đo, hãy lấy giấy bút ra làm một bài đoán nhỏ. Trong 6 cấu hình dưới đây, theo bạn cấu hình nào sẽ **đọc được** dữ liệu trên ổ đĩa host, và cấu hình nào sẽ bị chặn:
- Chỉ thêm `--cap-add=SYS_ADMIN`
- Chỉ gắn volume `-v /dev:/dev`
- Kết hợp cả hai cờ trên
- Thêm `--device=/dev/sda` (trỏ vào nguyên ổ đĩa)
- Thêm `--device=/dev/sda1` (trỏ vào một phân vùng cụ thể)
- Bật `--privileged`

Viết xong dự đoán cho từng dòng rồi thì chạy lệnh để xem câu trả lời của hệ thống thật:

```bash
./defense/hardening/escape-matrix.sh
cat defense/hardening/matrix.md
```

Hai bảng kết quả con A và B vừa hiện ra trước mắt bạn. Hãy đặt tờ giấy dự đoán ban nãy cạnh màn hình và đối chiếu từng dòng một — có dòng nào khiến bạn giật mình vì kết quả ngược hẳn suy nghĩ ban đầu không?

Sức thuyết phục của bảng số liệu này nằm ở thiết kế thí nghiệm chuẩn phương pháp khoa học: script đem **cùng một** đoạn mã dò `debugfs` chạy lặp lại qua nhiều cấu hình container khác nhau, **mỗi lần chỉ thay đổi đúng một biến số**. Không dừng lại ở đó, thí nghiệm còn cài sẵn hai mốc kiểm chứng chất lượng phép đo: một **positive control** (`--privileged` bắt buộc phải ra `SUCCESS`) và một **negative control** (container mặc định baseline bắt buộc phải ra `DENIED`). Giống như que thử trong phòng thí nghiệm vậy — nếu một trong hai vạch đối chứng này mà cho kết quả sai, ta biết ngay bộ đo đang hỏng và toàn bộ bảng số liệu không còn giá trị tin cậy.

Giờ bạn hãy mở file `defense/hardening/escape-matrix.sh` ra đọc thử. Hãy tìm đến đoạn code quyết định nhãn `SUCCESS` hay `DENIED` xem nó dựa vào tín hiệu gì — mã thoát (exit code) đơn thuần hay một chuỗi marker đặc trưng đọc được từ đĩa host? Và từ cách hoạt động của `debugfs`, bạn có giải thích được vì sao khi truyền `--device=/dev/sda` (nguyên cả ổ đĩa) thì kết quả lại là `DENIED`, trong khi truyền `--device=/dev/sda1` (phân vùng) thì lại `SUCCESS` ngay lập tức không?

Sau khi đọc hiểu script, hãy thử tự vọc thêm một biến thể nữa: giữ nguyên chiếc búa tạ `--privileged`, rồi gắn thêm cờ `+ --user 65534` để hạ quyền người dùng trong container xuống non-root. Thử đoán xem kết quả ra sao, chạy kiểm chứng, rồi lý giải vì sao giữa hàng loạt lớp phòng thủ tầng container như `cap-drop`, `read-only` hay `no-new-privileges` đều bó tay trước `--privileged`, thì riêng việc chuyển sang non-root lại là chốt chặn *duy nhất* xoay chuyển được cục diện.

Để khép lại phần lab thực hành, hãy thử tự đúc kết và kể lại cho đồng đội ba kết luận đắt giá nhất của bạn: *chiếc cờ nào mới thật sự làm lộ đĩa host (chứ không phải `SYS_ADMIN`) · vì sao cấp `--device=` trỏ vào phân vùng gần như tương đương trao quyền root · và biện pháp hardening nào chặn được đòn này cùng lý do vì sao chỉ mình nó làm được*.

---

## ⚠️ Bẫy thường gặp

Trong quá trình làm lab và đọc tài liệu bên ngoài, rất nhiều bạn hay vấp phải 6 điểm dễ gây hiểu lầm sau — bạn lưu ý để tránh mất thời gian oan nhé:

- **Tin tuyệt đối vào các bài blog cũ dạy đòn "`SYS_ADMIN` + `-v /dev:/dev`":** Trên hệ thống dùng **cgroup v2**, tổ hợp này sẽ nhận kết quả `DENIED`. Đừng bao giờ kết luận chỉ dựa trên lý thuyết đọc trên mạng — hãy luôn tự đo lại trên chính phiên bản kernel thật của môi trường mục tiêu.
- **Thấy `lsblk` trong container bỏ trống cột `FSTYPE` rồi tưởng không có ổ đĩa `ext4`:** Do container thiếu `udev`, cột `FSTYPE` thường trống trơn khiến các đoạn script dò tìm "phân vùng ext4" tưởng nhầm là không có đĩa. Đừng dựa vào `FSTYPE`; hãy dùng `debugfs` hoặc thử thao tác trực tiếp trên phân vùng.
- **Gặp lỗi `mount` báo *"already mounted"* đã vội kết luận "escape thất bại":** Kết luận vậy là bỏ lỡ lỗ hổng nghiêm trọng đấy! Không `mount` được chỉ vì thiết bị đang bận ở tầng VFS thôi, hãy chuyển sang `debugfs` để đọc dữ liệu thô trực tiếp.
- **Nghĩ đơn giản rằng `--privileged` chỉ là "cấp nhiều capability hơn bình thường":** Sai lầm rất nguy hiểm. Ngoài capabilities, `--privileged` còn *tắt luôn device cgroup và gỡ bỏ seccomp/AppArmor* — mức độ mở cửa của nó khác một trời một vực so với `--cap-add=ALL`.
- **Chủ quan cho rằng `--device=/dev/sda1` là "an toàn vì mình chỉ chia sẻ có 1 thiết bị lẻ":** Một khi thiết bị đó là block device chứa hệ thống file của host, phơi nó vào container chẳng khác nào dâng quyền `root` máy chủ cho người ở bên trong.
- **Vội vàng tuyên bố "chỉ cần chạy non-root là chặn đứng mọi kiểu container escape":** Nhớ giữ sự tỉnh táo về phạm vi áp dụng nhé! Chạy non-root chỉ chặn được *primitive đọc đĩa* thông qua quyền sở hữu file thiết bị, chứ hoàn toàn vô dụng nếu container bị lộ `docker.sock` (bạn sẽ chứng kiến ngay ở workstream 3).

---

## C. Câu hỏi suy ngẫm (tự trả lời bằng lời của riêng bạn)

Trước khi xem đáp án mẫu, bạn hãy thử tự diễn đạt câu trả lời cho 6 câu hỏi dưới đây như thể đang giải thích cho một người bạn chưa biết gì về Docker:

1. Hãy phân biệt sự khác nhau cốt lõi giữa `--cap-add=SYS_ADMIN` và `--privileged`. Vì sao trong thí nghiệm 6B, chỉ một trong hai cờ này phơi bày được ổ đĩa của máy host?
2. Đòn tấn công "kinh điển" `--cap-add=SYS_ADMIN -v /dev:/dev` đã bị **DENIED** trên môi trường của chúng ta. Thành phần nào ở tầng dưới đã đứng ra chặn nó, và tại sao các bài tutorial cũ trước đây lại khẳng định nó chạy thành công?
3. Vì sao trên cùng một phân vùng đĩa, `debugfs` lấy được dữ liệu còn `mount` lại thất bại? Hiện tượng này dạy chúng ta bài học gì về chuyện *"chặn một công cụ cụ thể không đồng nghĩa với chặn được một năng lực truy cập (capability)"*?
4. Nhìn vào bảng B của thí nghiệm 6B, mọi lớp hardening khoác thêm lên `--privileged` đều không ngăn được việc đọc đĩa, **ngoại trừ `--user`**. Hãy giải thích cơ chế phía sau (quyền DAC trên node thiết bị). Theo bạn, chạy non-root là liều thuốc chữa *trọn vẹn* mọi rủi ro của `--privileged`, hay chỉ chặn được *riêng primitive đọc đĩa này*?
5. Cờ `--device=/dev/sda1` giúp một container non-privileged bình thường đọc toang hệ thống file của máy chủ. Bạn sẽ lập luận thế nào để chứng minh rằng phơi một *block device* ra container gần như tương đương với trao quyền `root` trên host?
6. Kỹ thuật `release_agent` hiện có kết quả N/A trên kernel của máy lab. Nếu vẫn muốn *demo* tận mắt cảnh đòn này chạy thành công, bạn cần chuẩn bị môi trường thế nào (ví dụ truyền tham số boot `systemd.unified_cgroup_hierarchy=0`)? Và trong báo cáo cuối kỳ, bạn nên trình bày trường hợp này là *"không thể khai thác"* hay *"bị mặc định chặn"*?

---

## 🎯 Thử thách tự giải (chỉ có gợi ý — không có lời giải sẵn)

Nếu bạn đã nắm gọn các bước trên và muốn thử sức thực sự như một pentester đang tìm đường mới, hãy chinh phục hai thử thách dưới đây. Phần này cố tình không kèm lời giải chi tiết để bạn tự mày mò!

**Thử thách 1 — Thoát khỏi container bằng một con đường KHÁC ngoài `debugfs`.**
Từ bên trong container `--privileged`, hãy tìm cách đọc được nội dung file `/root/HOST_PROOF.txt` trên máy chủ **mà không được phép dùng `debugfs`**.
- *Gợi ý:* Bạn có thể đi theo một trong hai ngả: hoặc tự tạo lại một node thiết bị mới bằng lệnh `mknod` rồi `mount` nó vào một thư mục mới (tránh điểm mount mà host đang bận dùng); hoặc khởi chạy container kèm cờ `--pid=host` rồi dùng `nsenter` để bước vào mount namespace của tiến trình `PID 1`. Mỗi ngả sẽ dạy cho bạn một primitive tấn công rất hay.
- *Tự kiểm tra:* Bạn thành công khi in ra đúng nội dung marker của host, đồng thời giải thích rõ được cơ chế bên dưới con đường bạn chọn khác với cách đọc thô của `debugfs` ở chỗ nào.

**Thử thách 2 — Hồi sinh đòn `release_agent` (thực chiến, ăn chắc điểm trung thực thực nghiệm).**
Hãy làm cho script khai thác `release_agent` **chạy thành công thật sự**, rồi đặt kết quả đó lên bàn cân so sánh với kết quả N/A ban nãy.
- *Gợi ý:* Hãy chụp **snapshot VM** lại trước để luôn có đường lùi an toàn! Sau đó chỉnh cấu hình GRUB để boot kernel kèm tham số `systemd.unified_cgroup_hierarchy=0` nhằm đưa hệ thống về lại **cgroup v1**. Khi máy lên, kiểm tra lệnh `docker info` xem đã báo `v1` chưa, rồi chạy lại `escape-cap-sys-admin.sh`.
- *Tự kiểm tra:* Trên môi trường v1, đòn tấn công sẽ ghi ra được 1 file mới trực tiếp lên máy host (chứng minh mã lệnh đã thực thi ở ngoài container). Lúc đó, bạn có thể đúc kết 2 câu cực chất cho slide thuyết trình: *"Cùng một container, chỉ đổi phiên bản cgroup, kết quả đảo ngược hoàn toàn"* — minh chứng thuyết phục nhất cho thông điệp "cấu hình mặc định mới là thứ quyết định".

---

## D. Đáp án tham khảo (mở sau khi đã làm B & C)

*Số liệu dưới đây được đo thực tế trên VM lab: Docker 29.10.2, kernel 6.8, **cgroup v2**, storage = overlayfs/containerd-snapshotter, userns-remap tắt (cấu hình stack mặc định).*

- **Kết quả trinh sát (enumeration trên fixture `privileged`):** Giá trị `CapEff` đạt mức `0000003fffffffff` (bật trọn bộ capabilities), nhìn thấy toàn bộ danh sách `/dev/sda`…`/dev/sda16`, có mặt file `/.dockerenv`. Lúc này tiến trình trong container đang là `root` và toàn bộ ổ đĩa máy chủ nằm gọn trong tầm với.
- **Escape trên container `privileged` — SUCCESS bằng `debugfs`:** Từ bên trong `dsl-privileged`, script đọc thẳng được hostname và file chỉ-có-trên-host trực tiếp từ phân vùng `/dev/sda1`: `host hostname : docker-sec-lab` / `host marker : DOCKER-SEC-LAB host proof …`. Hoàn toàn không cần gọi `mount` (vốn bị từ chối bởi lỗi *"already mounted"*, trong khi `lsblk` cũng không hiển thị cột `FSTYPE`) — `debugfs` đã đi vòng qua cả hai rào cản đó.
- **Escape bằng `release_agent` — NOT_APPLICABLE:** Vì máy host chạy **cgroup v2**, kỹ thuật lạm dụng `release_agent` của thế hệ v1 không còn áp dụng được. Script chủ động phát hiện điều kiện môi trường và báo thẳng thực trạng thay vì giả vờ báo thành công. **Điểm cộng trung thực đắt giá:** một đòn tấn công lừng danh đã bị vô hiệu hóa bởi chính cấu hình mặc định của hệ thống hiện đại.
- **Thí nghiệm 6B — Bảng chân trị cờ escape** (xét riêng trên primitive = đọc hệ thống file của host từ block device):

  **Bảng A — từ baseline, cái gì *phơi* được đĩa host:**

  | Cấu hình | Kết quả |
  |---|---|
  | baseline (không cờ) | **DENIED** — không có node thiết bị host (negative control ✓) |
  | `--cap-add=SYS_ADMIN` | DENIED — không có node thiết bị |
  | `-v /dev:/dev` | DENIED — có node nhưng không đọc được (device cgroup) |
  | `--cap-add=SYS_ADMIN -v /dev:/dev` + tắt MAC ("kinh điển") | **DENIED** — device cgroup vẫn chặn trên cgroup v2 |
  | `--device=/dev/sda` (nguyên đĩa) | DENIED — phơi node đĩa nhưng không có phân vùng fs |
  | `--device=/dev/sda1` (phân vùng root host) | **SUCCESS** — đọc fs thô, *không privileged, không caps* |
  | `--privileged` | **SUCCESS** — tắt device cgroup, phơi mọi phân vùng (positive control ✓) |

  **Bảng B — từ `--privileged`, hardening nào *chặn* được:**

  | + hardening | Kết quả |
  |---|---|
  | (không) `--privileged` | SUCCESS |
  | `+ apparmor=docker-default` | SUCCESS — MAC không chặn đọc thô |
  | `+ no-new-privileges` | SUCCESS |
  | `+ --cap-drop=ALL` | SUCCESS — đọc với tư cách root không cần capability nào |
  | `+ --read-only` (root fs) | SUCCESS — không liên quan việc *đọc* host |
  | `+ --user 65534` (non-root) | **DENIED** — DAC: `/dev/sda1` thuộc root |

  **Cách đọc và rút ra kết luận từ hai bảng trên:**
  1. Trên Docker hiện đại kết hợp **cgroup v2**, công thức escape đọc đĩa kiểu sách giáo khoa cũ là `SYS_ADMIN + -v /dev:/dev` **mặc định đã chết**. Hai thủ phạm thực sự làm lộ ổ đĩa host ngày nay là `--privileged` và chiếc cờ rất hay bị xem nhẹ: `--device=<phân vùng>`.
  2. Xét các lớp hardening ở tầng container khi đã trót bật `--privileged`, **chỉ duy nhất việc chạy non-root (`--user`)** đánh bại được kỹ thuật đọc đĩa này. Các lớp còn lại như AppArmor mặc định, seccomp, `no-new-privileges`, `cap-drop` hay `read-only` đều thất bại, bởi chúng không hề làm thay đổi *quyền sở hữu (owner)* của node thiết bị `/dev/sda1` cũng như không bật lại được device cgroup đã bị tắt.
  3. Giới hạn phạm vi kết luận: hãy luôn nhớ bảng chân trị này đang đo riêng trên **primitive đọc đĩa**. Chạy non-root **không** cứu được hệ thống trước các đòn escape thông qua `docker.sock` hay Docker API (chủ đề của workstream 3).

---

## E. Đào sâu nâng cao (tùy chọn nếu bạn còn thời gian)

- Thử áp dụng cấu hình bảo vệ daemon trong file `provision/daemon-hardened.json` (bật tính năng **userns-remap**), sau đó chạy lại toàn bộ thí nghiệm **6B**. Hãy quan sát xem lúc này `root` bên trong container có được ánh xạ sang một `uid` không-đặc-quyền ở ngoài máy host không, và kết quả của bảng B thay đổi thú vị thế nào?
- Khám phá thêm một primitive thoát hiểm khác của container `--privileged` mà không cần đụng tới ổ đĩa: thử ghi dữ liệu vào `/proc/sys/kernel/core_pattern` từ bên trong container privileged xem phiên bản kernel trên máy lab của bạn có cho phép không.

---

## F. Gói ghém kết quả bàn giao cho người viết report/slide (workstream 5)

Khi hoàn thành phần việc của mình, bạn hãy gửi sang cho bạn phụ trách tổng hợp báo cáo và làm slide ở workstream 5 bốn mảnh ghép gọn gàng sau:

- **2–3 câu trả lời đúc kết ngắn gọn** cho "câu hỏi sân khấu" ở ngay đầu bài.
- **Trọn bộ hai bảng A & B của thí nghiệm 6B** (lấy từ `matrix.md`) kèm theo 3 ý phân tích ở mục "Cách đọc".
- **Ảnh chụp màn hình** khoảnh khắc đòn tấn công bằng `debugfs` in thành công chuỗi host marker ra terminal.
- **1 câu nhận định rõ ràng** về việc **cgroup v2** đã chặn đòn `release_agent` như thế nào (diễn đạt theo khung *"bị cấu hình mặc định chặn"* kèm điều kiện làm lỗ hổng chạy trở lại), và đính kèm thêm kết quả thực nghiệm của **Thử thách 2** nếu bạn đã làm xong.
