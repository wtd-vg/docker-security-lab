# Workstream 4 — Detection & Hardening

> **Câu hỏi dành cho bạn khi thuyết trình:** *"Nhóm mình có thực sự *phát hiện* được cuộc tấn công không? Nếu chạy cùng một kịch bản trước và sau khi gia cố, mình có thể đo xem bề mặt tấn công đã thu hẹp được bao nhiêu không?"*

Người thực hiện: ____________  ·  Công cụ: **Falco** (phát hiện hành vi bất thường khi container chạy), **docker-bench-security** (CIS), stack **hardened**  ·  Phần việc phụ trách: **6C (độ phủ cảnh báo của Falco)** + **chạy đối chiếu trước và sau khi gia cố**

Ở ba mảng trước, cả nhóm đã thử nhìn Docker từ góc độ của người tấn công. Sang Workstream 4, bạn sẽ đứng ở vị trí của đội phòng thủ (Blue Team). Sau khi xem nhóm minh họa những cách thoát khỏi container để giành quyền root trên máy chủ, có lẽ người nghe cũng đang tự hỏi hai câu ở đầu bài. Nếu chỉ khuyên *"hãy cấu hình bảo mật cho tốt"* thì người nghe vẫn chưa biết biện pháp nào thực sự có tác dụng. Bạn sẽ dùng số liệu từ các lần chạy thử để trả lời cụ thể hơn. Hệ thống có phát cảnh báo đúng lúc không? Khi nhóm chạy lại đúng kịch bản vừa trình bày, các biện pháp phòng thủ có chặn được cuộc tấn công không?

Một lời khuyên nhỏ trước khi bắt đầu: bạn đừng vội sao chép rồi chạy hết các lệnh một lượt chỉ để lấy kết quả. Ở mỗi bước thực hành bên dưới, hãy dành vài giây dự đoán điều gì sẽ xảy ra rồi chạy lệnh để kiểm chứng. Để hiểu *tại sao* bạn lại thu được kết quả đó, hãy mở tệp chứa các luật hoặc cấu hình để đọc, thử bỏ bớt một thành phần xem kết quả thay đổi ra sao, rồi tập giải thích lại bằng lời của chính mình. Nhớ để dành mục **D. Đáp án tham khảo** mở sau cùng nhé, tự mình thấy kết quả trước sẽ thú vị hơn rất nhiều!

---

## A. Bức tranh lớn — hiểu mục đích của từng phép thử trước khi gõ lệnh

Hãy hình dung chuyện bảo vệ một ngôi nhà. Bạn cần phối hợp hai việc. **Ngăn chặn** (*Prevention / Hardening*) là lắp ổ khóa chắc chắn, cất chìa khóa dự phòng ở nơi an toàn thay vì để dưới thảm và đóng các lối đi phụ không cần thiết. Trong Docker, các biện pháp tương ứng là dùng image tối giản, gỡ bớt `capabilities`, chỉ gắn `socket` khi thực sự cần và cô lập mạng. Còn **Phát hiện** (*Detection*) là hệ thống cảm biến chuyển động và camera hành lang — nếu có người lẻn vào được qua cửa trước, chuông báo động sẽ reo để bạn kịp xử lý. Một báo cáo pentest thuyết phục cần trình bày đầy đủ cả hai phần, đặc biệt là chỉ ra khi nào hệ thống vẫn có thể cảnh báo kịp thời dù biện pháp ngăn chặn chưa phát huy hết tác dụng.

Vậy làm sao để đặt "camera" theo dõi hoạt động của hàng chục container mà không phải cài phần mềm giám sát trong từng container? Câu trả lời nằm ở cách Docker hoạt động: mọi container đều dùng chung nhân Linux (**kernel**) của máy chủ. Mỗi khi một chương trình trong container muốn chạy tệp thực thi, mở tài liệu hay tạo kết nối mạng, nó buộc phải đi qua "cửa hải quan" của kernel bằng các lời gọi hệ thống (**syscall**). **Falco** theo dõi các sự kiện ngay tại cửa này thông qua một đầu dò (probe) **eBPF** hiện đại, ghi nhận các `syscall` theo thời gian thực rồi đối chiếu với bộ **luật (rules)**.

Khi mở một luật của Falco ra, bạn sẽ thấy ba phần rất dễ đọc: `condition` (điều kiện để phát cảnh báo), `output` (thông tin hiển thị trong cảnh báo), và `priority` (mức độ khẩn cấp). Để người viết không phải định nghĩa lại từ đầu những khái niệm cơ bản, các luật của chúng ta tái sử dụng nhiều **macro** dựng sẵn (như `spawned_process`, `container`, `open_read`) nằm trong `ruleset` chuẩn của Falco. Vì các macro này được định nghĩa trong bộ luật chuẩn nên Falco chỉ nạp được tệp luật riêng của nhóm *khi đi kèm* `ruleset` nền.

Mục tiêu của chúng ta là đối chiếu cảnh báo với từng bước trong chuỗi tấn công. Mỗi bước diễn ra bên trong container cần kích hoạt ít nhất một (`≥1`) luật. Các hành vi cần theo dõi bao gồm việc bất ngờ mở shell trong container (RCE), chạy công cụ dò tìm thông tin (recon), đọc tệp nhạy cảm trên máy chủ, truy cập `docker.sock`, khởi động container có gắn ổ đĩa của host và kết nối đến cổng Docker API.

Có một kết quả rất đáng để đưa vào báo cáo: **khi một hành vi không tạo ra cảnh báo như dự đoán, có thể bạn vừa tìm ra điểm mù của hệ thống phát hiện.** Hãy nhớ lại đòn thoát container bằng `debugfs` ở mảng trước. Thay vì mở tệp theo đường dẫn trên hệ thống tệp, `debugfs` đọc trực tiếp dữ liệu thô từ thiết bị khối (**block device**) của máy chủ — bạn có thể hình dung sự khác biệt giữa việc mở tài liệu có tên `HOST_PROOF.txt` và việc đọc trực tiếp từng vùng dữ liệu trên đĩa. Ở tầng `syscall`, kernel **không hề ghi nhận** thao tác mở tệp nào có tên `HOST_PROOF.txt` trong lần thử này. Vì vậy, những luật chỉ kiểm tra *tên tệp* đều bỏ sót hành vi đó. Khi xây dựng cơ chế phát hiện (*detection engineering*), bạn có thể chuyển sang theo dõi **hành động** vì một container thông thường hiếm khi cần mở trực tiếp thiết bị đĩa. Cách trình bày theo trình tự *"tìm ra điểm mù → giải thích vì sao luật bỏ sót → viết luật bổ sung"* sẽ giúp hội đồng đánh giá cao quá trình phân tích của nhóm.

Sau khi tìm hiểu cách Falco phát hiện từng hành vi, bạn sẽ thực hành **gia cố hệ thống (Hardening)** với stack `hardened`, kết hợp các biện pháp ở cả ba mảng trước:
- **Pillar 1 (Image):** dùng image `distroless` kết hợp chạy bằng user `non-root`.
- **Pillar 2 (Quyền hạn & Runtime):** thu hồi toàn bộ capability với `cap_drop: ALL`, bật `no-new-privileges`, đặt hệ thống tệp gốc ở chế độ chỉ đọc (`read_only`), chạy với người dùng `non-root`, và giữ lớp lọc `seccomp`/AppArmor.
- **Pillar 3 (Socket & Mạng):** tuyệt đối **không gắn trực tiếp socket** vào container ứng dụng. Hãy dùng một **proxy lọc yêu cầu gửi qua socket** đặt riêng trên mạng `internal`. Bên cạnh đó, tầng daemon cũng có cấu hình gia cố trong `provision/daemon-hardened.json` (`userns-remap`, tắt `icc`, bật `live-restore`).

Để đánh giá khách quan hiệu quả của các biện pháp gia cố, chúng ta sẽ dùng hai thước đo bổ sung cho nhau. Thứ nhất là **CIS Docker Benchmark** (chạy qua công cụ `docker-bench-security`), một bộ tiêu chí chuẩn để kiểm tra cấu hình daemon, host, image và runtime. Điểm số trước và sau khi gia cố là cơ sở đối chiếu đáng tin cậy, nhưng điểm cao chưa đủ để kết luận rằng hệ thống chặn được một cuộc tấn công cụ thể. Vì thế, **thiết kế thí nghiệm cốt lõi (quyết định 7A)** của chúng ta là chạy lại **đúng chuỗi tấn công đã thử** trên stack `hardened`. Bạn giữ nguyên đầu vào, chỉ thay đổi cấu hình phòng thủ, rồi ghi lại chính xác bước nào bị chặn và *vì sao* bước đó bị chặn.

Trước khi bắt tay vào gõ lệnh, bạn có thể dành ít phút làm quen với các tệp chính sẽ dùng trong repo: `defense/detection/falco-rules.yaml` (cùng tệp README trong cùng thư mục), `defense/hardening/README.md`, `lab/compose/hardened.yml`, và `lab/provision/daemon-hardened.json`.

---

## B. Làm từng bước — tự tay dựng "đài quan sát" rồi đo phòng thủ (full detection lab)

> **Chuẩn bị:** `cd ~/Final_pentest`, và nên mở **2 cửa sổ terminal** trên VM lab: một cửa sổ để *xem cảnh báo Falco trực tiếp*, một cửa sổ để *bắn từng bước tấn công*. Cách làm này cho bạn cảm giác thật của một SOC analyst: tấn công một bên, chuông báo nổ bên kia.
>
> Mạch làm việc: dựng đài quan sát → bắn từng bước tấn công và xem alert nổ realtime (6C) → tự tìm điểm mù và vá luật → chạy đối chiếu trước/sau khi gia cố → chấm điểm CIS.

### Giai đoạn 1 — Dựng đài quan sát (Falco)

#### Bước 1 — Xác nhận Falco chạy và đã nạp luật của nhóm

```bash
sudo systemctl restart falco-modern-bpf
sudo journalctl -u falco-modern-bpf -n 20 --no-pager | grep -i 'rules.d\|validation'
```

Tìm dòng `/etc/falco/rules.d/dsl-lab-rules.yaml | schema validation: ok` — nghĩa là bộ luật riêng của nhóm đã qua kiểm tra cấu trúc và được nạp cùng ruleset nền.

#### Bước 2 — Mở "màn hình radar": theo dõi cảnh báo trực tiếp

Ở **cửa sổ A**, bật chế độ xem log cuộn theo thời gian thực rồi để yên đó:

```bash
sudo journalctl -u falco-modern-bpf -f -o cat     # để chạy, sang cửa sổ B để tấn công
```

Từ giờ, mỗi hành vi đáng ngờ bạn tạo ra ở cửa sổ B sẽ hiện ngay tại đây. Đây là khác biệt lớn so với "chạy script rồi mới đọc log": bạn thấy **nhân–quả tức thì**.

### Giai đoạn 2 — Bắn từng bước tấn công, xem luật nào nổ (Thí nghiệm 6C)

> Tất cả các lệnh dưới đây gõ ở **cửa sổ B**. Trước mỗi lệnh, đoán xem luật Falco nào sẽ nổ, rồi liếc cửa sổ A để đối chiếu.

#### Bước 3 — Bắn RCE: shell lạ trong container

```bash
( cd lab/compose && docker compose -f vulnerable.yml up -d )
curl -s --get http://localhost:8080/ping --data-urlencode 'host=127.0.0.1; id' ; echo
```

Liếc cửa sổ A: bạn sẽ thấy cảnh báo **`DSL Shell In Container`** (và có thể cả luật built-in "shell với terminal"). Cơ chế: kernel xử lý `execve` khi một shell mới khởi chạy trong container — Falco bắt ngay mẫu syscall đó.

#### Bước 4 — Bắn recon + đọc đĩa thô: công cụ lạ & raw-disk

```bash
docker exec dsl-privileged sh -c 'lsblk; debugfs -R "cat /root/HOST_PROOF.txt" /dev/sda1 2>/dev/null | head -1'
```

Cửa sổ A sẽ nổ **`DSL Suspicious Tool In Container`** (thấy `lsblk`/`debugfs`) và **`DSL Raw Disk Device Opened In Container`** (thấy tiến trình mở `/dev/sda1`). Hãy ghi nhớ luật raw-disk này — Bước 8 bạn sẽ tự chứng minh vì sao nó *bắt buộc* phải tồn tại.

#### Bước 5 — Bắn truy cập socket

```bash
docker exec dsl-socket docker -H unix:///var/run/docker.sock version >/dev/null
```

Cửa sổ A nổ **`DSL Docker Socket Opened In Container`**: kernel thấy `connect` tới tệp socket → luật khớp.

#### Bước 6 — Bắn chuỗi chính (đọc file host qua API)

```bash
bash attacks/02-container-rce/chain-via-rce.sh http://localhost:8080 api-exposed 2375 >/dev/null 2>&1
```

Cửa sổ A: để ý **`DSL Sensitive Host File Read In Container`** nổ khi container mới đọc `/host/root/HOST_PROOF.txt`, kèm cảnh báo mức NOTICE **`DSL Outbound Docker API Connection`** (web mở kết nối tới `api-exposed:2375`). *Lưu ý tinh tế:* chuỗi chính tạo container qua **Docker API trực tiếp** (không gọi `docker` CLI), nên luật `DSL Host-Mounting Container Launched` **không** nổ cho chuỗi này — nó chỉ nổ với kịch bản dùng CLI (như Bước 5). Đây là một điểm trung thực quan trọng khi thuyết trình.

#### Bước 7 — Thống kê độ phủ một cách hệ thống + đọc luật

Giờ dừng theo dõi realtime (Ctrl-C ở cửa sổ A), rồi chạy trọn chuỗi một lần để lập bảng đếm 6C:

```bash
START=$(date "+%Y-%m-%d %H:%M:%S")
./scripts/run-chain.sh vulnerable >/tmp/chain.out 2>&1 ; sleep 5
sudo journalctl -u falco-modern-bpf --since "$START" -o cat --no-pager > /tmp/falco.log
grep -oE 'DSL [A-Za-z/ -]+' /tmp/falco.log | sort | uniq -c | sort -rn
sed -n '1,60p' defense/detection/falco-rules.yaml    # đọc condition/output/priority từng luật
```

Đối chiếu bảng đếm với dự đoán của bạn. Mục tiêu 6C: **mỗi bước trong container kích hoạt ≥1 luật**. Đọc kỹ luật `DSL Raw Disk Device Opened In Container` — vì sao nó bắt theo *tên thiết bị* `/dev/sd*` chứ không theo tên tệp?

### Giai đoạn 3 — Detection engineering: tự tìm điểm mù

#### Bước 8 — Tắt luật raw-disk → thấy `debugfs` lọt lưới → bật lại

Đây là phần "đắt" nhất để kể trên slide. Tạm **comment** luật raw-disk trong `/etc/falco/rules.d/dsl-lab-rules.yaml` (thêm `#`), restart Falco, rồi bắn lại riêng bước `debugfs`:

```bash
sudo sed -i 's/^- rule: DSL Raw Disk/#- rule: DSL Raw Disk/' /etc/falco/rules.d/dsl-lab-rules.yaml   # (hoặc sửa tay)
sudo systemctl restart falco-modern-bpf
docker exec dsl-privileged sh -c 'debugfs -R "cat /root/HOST_PROOF.txt" /dev/sda1 >/dev/null 2>&1'
sudo journalctl -u falco-modern-bpf -n 15 -o cat --no-pager | grep -i 'sensitive\|raw disk' || echo "(không có cảnh báo nào cho debugfs!)"
```

Đoán trước: khi tắt luật raw-disk, liệu luật `Sensitive Host File Read` (theo tên tệp) có bắt được không? Kết quả: **không** — vì `debugfs` mở *thiết bị đĩa*, không hề gọi `open` theo tên `HOST_PROOF.txt`. Nhớ hình ảnh ở phần A: kẻ trộm không mở phong bì ghi tên `HOST_PROOF.txt`, mà tháo luôn mặt đĩa cứng ra đọc từng rãnh từ — ở tầng syscall, kernel chỉ thấy thao tác mở `/dev/sda1`, nên luật canh theo *tên tệp* nhìn không ra. Giờ bật lại luật và xác nhận nó nổ trở lại:

```bash
sudo sed -i 's/^#- rule: DSL Raw Disk/- rule: DSL Raw Disk/' /etc/falco/rules.d/dsl-lab-rules.yaml
sudo systemctl restart falco-modern-bpf
```

Bạn vừa tự tay đi hết vòng **"tìm điểm mù → hiểu vì sao luật cũ bỏ sót → viết/bật luật theo hành vi"** — đúng quy trình detection engineering.

<figure class="diagram">
<svg viewBox="0 0 822 344" role="img" aria-label="Sơ đồ: Falco nghe dòng syscall ở kernel qua eBPF. Khi container dùng debugfs đọc /dev/sda1, kernel chỉ thấy syscall mở block device chứ không thấy tên HOST_PROOF.txt. Luật canh theo tên file bỏ sót, còn luật canh theo hành động mở thiết bị /dev/sd* thì bắt được." xmlns="http://www.w3.org/2000/svg" style="max-width:100%;height:auto;font-family:inherit">
  <defs>
    <marker id="f_ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="currentColor"/></marker>
    <marker id="f_ahr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="#dc2626"/></marker>
    <marker id="f_ahg" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="#16a34a"/></marker>
  </defs>
  <!-- container -->
  <rect x="286" y="16" width="250" height="54" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="411" y="40" text-anchor="middle" font-size="12">Container (hành vi tấn công)</text>
  <text x="411" y="58" text-anchor="middle" font-size="10.5" opacity="0.75">debugfs đọc /dev/sda1</text>
  <path d="M411 70 L411 112" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#f_ah)"/>
  <text x="421" y="94" font-size="10" opacity="0.72">syscall: open(/dev/sda1) — KHÔNG có tên "HOST_PROOF.txt"</text>
  <!-- kernel bar -->
  <rect x="86" y="114" width="650" height="46" rx="8" fill="none" stroke="currentColor" stroke-width="1.6"/>
  <text x="411" y="142" text-anchor="middle" font-size="12">Kernel — "cửa hải quan" mà MỌI syscall phải đi qua</text>
  <path d="M411 160 L411 196" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#f_ah)"/>
  <!-- falco -->
  <rect x="300" y="198" width="222" height="50" rx="8" fill="none" stroke="currentColor" stroke-width="1.6"/>
  <text x="411" y="220" text-anchor="middle" font-size="12">Falco (eBPF)</text>
  <text x="411" y="238" text-anchor="middle" font-size="10.5" opacity="0.75">nghe dòng syscall, so với bộ luật</text>
  <!-- two rule strategies -->
  <path d="M372 248 L236 288" fill="none" stroke="#dc2626" stroke-width="1.7" marker-end="url(#f_ahr)"/>
  <path d="M450 248 L588 288" fill="none" stroke="#16a34a" stroke-width="1.7" marker-end="url(#f_ahg)"/>
  <rect x="34" y="288" width="372" height="52" rx="8" fill="none" stroke="#dc2626" stroke-width="1.6"/>
  <text x="50" y="310" font-size="11">Luật canh <tspan font-weight="600">TÊN FILE</tspan> (HOST_PROOF.txt)</text>
  <text x="50" y="328" font-size="10.5" fill="#dc2626">✗ bỏ sót — kernel chỉ thấy /dev/sda1</text>
  <rect x="416" y="288" width="372" height="52" rx="8" fill="none" stroke="#16a34a" stroke-width="1.6"/>
  <text x="432" y="310" font-size="11">Luật canh <tspan font-weight="600">HÀNH ĐỘNG</tspan> (mở /dev/sd*)</text>
  <text x="432" y="328" font-size="10.5" fill="#16a34a">✓ cảnh báo nổ</text>
</svg>
<figcaption><strong>Điểm mù và cách vá:</strong> Falco bắt hành vi ở tầng syscall của kernel, không phải bên trong container. Vì <code>debugfs</code> mở thẳng <code>/dev/sda1</code>, kernel không bao giờ thấy cái tên <code>HOST_PROOF.txt</code> — luật canh theo tên file trượt sạch. Bài học detection engineering: canh <em>hành động</em> (mở thiết bị đĩa thô) thay vì canh <em>tên</em>.</figcaption>
</figure>

### Giai đoạn 4 — Đo phòng thủ: chạy lại chuỗi trên bản hardened (before/after)

#### Bước 9 — Chạy cùng chuỗi trên `hardened` và đặt 2 kết quả cạnh nhau

Ứng dụng bản `hardened` **vẫn giữ nguyên** lỗi command-injection. Đoán: RCE còn chạy không? Nếu không, thuộc tính nào của image đã chặn?

```bash
./scripts/run-chain.sh hardened
cat evidence/run-hardened-*/SUMMARY.md
cat evidence/run-vulnerable-*/SUMMARY.md     # so cạnh nhau
```

Bạn sẽ thấy mỗi bước ở bản hardened đều bị chặn kèm **lý do kỹ thuật**: `"distroless: no /bin/sh"`, `"network isolation"`, `"POST=0 → 403"`. Chuỗi bị chặn dù chưa vá dòng mã nào — nhờ 3 lớp độc lập:
1. **Image (distroless):** gọi `/bin/sh` để chạy lệnh chèn → thất bại vì không có shell.
2. **Quyền & runtime:** `cap=0`, `uid≠0`, `rootfs ro`, seccomp bật → chặn leo thang.
3. **Socket & mạng:** app không gắn `docker.sock`; proxy bị cô lập mạng `internal` **và** allow-list chặn `POST` (→ 403).

```bash
sed -n '1,40p' lab/compose/hardened.yml       # tìm từng dòng tạo nên 3 lớp
```

#### Bước 10 — Gỡ đúng MỘT lớp để chứng minh phòng thủ nhiều tầng

Mở `lab/compose/hardened.yml`, tạm đổi image web về `vuln-web` (để có lại `/bin/sh`) nhưng **giữ** `cap_drop` + user non-root. Đoán: bước nào chạy lại được, chuỗi dừng ở đâu?

```bash
# sửa hardened.yml (image: docker-sec-lab/vuln-web:latest cho service web), rồi:
( cd lab/compose && docker compose -f hardened.yml up -d )
./scripts/run-chain.sh hardened ; cat evidence/run-hardened-*/SUMMARY.md | tail -8
# XONG NHỚ khôi phục hardened.yml về distroless!
```

Kết quả này trả lời được câu phản biện "nếu distroless đã chặn RCE rồi thì sao biết các lớp sau có tác dụng?".

### Giai đoạn 5 — Chấm điểm chuẩn CIS

#### Bước 11 — docker-bench-security

Đoán trước 2 mục dễ `WARN` nhất trên một VM thực hành:

```bash
sudo bash defense/hardening/docker-bench/docker-bench-security.sh 2>/dev/null | tee /tmp/bench.txt | grep -E '^\[(WARN|PASS|INFO)\]' | head -40
```

Để ý mục nào `PASS` nhờ stack `hardened`, mục `WARN` nào ở tầng host/daemon còn phải xử lý. Nhớ: docker-bench là *checklist cấu hình*, bổ sung cho — chứ không thay — bằng chứng chạy lại chuỗi tấn công.

> **Tự kiểm trước khi qua phần sau:** nói trôi chảy 3 ý — *Falco dựa vào dữ liệu gì ngoài tên tệp để cảnh báo · vì sao luật theo tên tệp bỏ sót `debugfs` và `condition` nào vá được · phân biệt "phát hiện" vs "ngăn chặn", và vì sao đặt before/after cạnh docker-bench thuyết phục hơn*. Nói mạch lạc là bạn đã làm chủ phần cốt lõi.

---

## ⚠️ Bẫy thường gặp

Trong lúc làm lab cũng như khi đứng thuyết trình trước hội đồng, các bạn thường gặp 6 nhầm lẫn dưới đây — bạn lưu ý trước để tránh mất điểm đáng tiếc nhé:

- **Đánh đồng chuyện "Falco thấy" với "Falco chặn":** Ở chế độ mặc định, Falco hoạt động như chuông báo trộm. Nó chỉ *ghi nhận sự kiện và phát cảnh báo*, không tự chặn lệnh hay dừng tiến trình độc hại. Khi viết báo cáo hay trả lời câu hỏi, hãy dùng đúng từ **"phát hiện"**, tránh nói rằng Falco "ngăn chặn" đòn tấn công.
- **Chỉ kiểm tra cú pháp (validate) của một tệp luật rồi gặp lỗi `"undefined macro"`:** Nếu bạn chỉ đưa mỗi tệp luật riêng của nhóm cho Falco kiểm tra, Falco sẽ không tìm thấy định nghĩa của các macro cơ bản như `container` hay `spawned_process`. Hãy đưa cả hai tệp vào cùng một câu lệnh, đặt bộ luật gốc trước tệp luật của nhóm: `sudo falco --validate /etc/falco/falco_rules.yaml --validate /etc/falco/rules.d/dsl-lab-rules.yaml`.
- **Chỉ dựa vào tên tệp để phát hiện hành vi thoát container:** Như bạn đã thấy với `debugfs`, các luật chỉ theo dõi tên tệp nhạy cảm sẽ bỏ sót thao tác đọc trực tiếp từ thiết bị khối. Để luật phát hiện được nhiều trường hợp hơn, hãy theo dõi cả **hành động bất thường** (chẳng hạn container tự ý mở thiết bị đĩa cứng) bên cạnh tên tệp.
- **Vội vàng khẳng định "coverage 100% đảm bảo tuyệt đối" chỉ dựa vào bảng đếm số cảnh báo:** Số lượng cảnh báo thu được có thể chênh lệch đôi chút giữa các lần chạy tùy nhịp độ xử lý của kernel và bộ đệm sự kiện. Cách diễn đạt trung thực, chuẩn mực nhất là: *"Mọi bước tấn công trong container đều kích hoạt ≥1 alert trong các lần chạy thực nghiệm của nhóm"*, tránh khẳng định "đảm bảo phát hiện 100%".
- **Ngộ nhận rằng dùng `distroless` là đã vá xong lỗ hổng ứng dụng:** Lỗ hổng `command-injection` vẫn còn nguyên trong mã nguồn ứng dụng. Image `distroless` trong lab không chứa `/bin/sh` và các công cụ hệ thống nên kẻ tấn công không thể mở shell theo cách vừa thử.
- **Xem bảng điểm `docker-bench` là bằng chứng phòng thủ duy nhất:** `docker-bench` thực chất là bài kiểm tra đối chiếu cấu hình (checklist), không phải phép thử bằng một chuỗi tấn công thực tế. Nó rất hữu ích làm thước đo tham chiếu, nhưng bạn vẫn cần đưa ra kết quả chạy đối chiếu trước và sau khi gia cố (`before/after`) với cùng một chuỗi khai thác.

---

## C. Câu hỏi suy ngẫm (trả lời bằng lời của mình)

Khi đã chạy xong toàn bộ thực nghiệm trên máy, bạn hãy tạm ẩn cửa sổ terminal và thử tự trả lời 6 câu hỏi dưới đây bằng ngôn ngữ tự nhiên của chính mình — đây cũng chính là những câu hỏi mà giảng viên thường đặt ra trong buổi bảo vệ:

1. Đi dọc theo từng bước của chuỗi tấn công, những luật nào (do nhóm tự viết hay có sẵn của Falco) đã phát cảnh báo? Khi xem lại toàn bộ chuỗi, bạn thấy bước nào đã được theo dõi đầy đủ và bước nào còn ít dấu hiệu để phát hiện?
2. Hãy kể lại thật gãy gọn lý do hành vi của `debugfs` bị bỏ sót: ở tầng `syscall`, Falco thực chất nhìn thấy những gì, vì sao luật chỉ kiểm tra đường dẫn tệp lại không phát hiện được, và chính xác dòng `condition` nào đã giúp phát hiện hành vi này?
3. Giữa *phát hiện* và *ngăn chặn* đối với kịch bản thoát container qua `docker.sock`: nếu chỉ có thể đầu tư cho một trong hai biện pháp, bạn sẽ chọn biện pháp nào và vì sao? Liệu câu trả lời của đội Ứng cứu sự cố (SOC/IR) có khác với góc nhìn của đội Kỹ sư nền tảng (Platform Team) không?
4. Ứng dụng web ở stack `hardened` vẫn có **đúng** lỗi `command-injection` đó nhưng cách khai thác RCE vừa thử lại bị chặn. Thuộc tính nào đã tạo nên khác biệt ấy, và qua đó bạn phân biệt thế nào giữa việc *"vá lỗi phần mềm"* và việc *"giới hạn phạm vi ảnh hưởng của lỗi"*?
5. Socket proxy ở bản `hardened` vừa (a) được cô lập trên mạng riêng khiến container ứng dụng không kết nối được, vừa (b) từ chối mọi yêu cầu `POST`. Tại sao cần áp dụng *cả hai* biện pháp cùng lúc? Mỗi biện pháp xử lý tình huống rủi ro nào mà biện pháp còn lại chưa giải quyết được?
6. Một bên là bảng điểm chuẩn hóa của `docker-bench`, một bên là kết quả chạy lại cùng một chuỗi khai thác trước và sau khi gia cố (`before/after`). Theo bạn, bằng chứng nào có sức thuyết phục mạnh hơn, và vì sao đặt *cả hai cạnh nhau* lại giúp người đọc đánh giá đầy đủ hơn hiệu quả phòng thủ?

---

## 🎯 Thử thách tự giải (không có lời giải sẵn — chỉ gợi ý)

Nếu đã nắm chắc các bước trên và muốn có thêm ví dụ do chính mình thực hiện để đưa vào bài thuyết trình, bạn hãy thử sức với hai bài toán mở dưới đây. Hai bài này chỉ có gợi ý để bạn tự tìm lời giải. Cảm giác tự kiểm chứng được dự đoán của mình rất thú vị đấy!

**Thử thách 1 — Đóng vai Red Team để kiểm thử bộ luật của chính mình.**
Bộ luật hiện tại phát hiện đầy đủ các bước trong kịch bản chuẩn trong lab, nhưng trong thực tế không có bộ luật nào là hoàn hảo. Bạn hãy thử thực hiện **một** kỹ thuật chiếm quyền máy chủ mà bộ luật hiện tại **KHÔNG** phát cảnh báo (tự tìm ra một "điểm mù" — *blind spot*). Sau đó, hãy viết luật mới để khắc phục điểm mù ấy và chứng minh rằng Falco đã phát hiện được hành vi vừa thử.
- *Gợi ý:* Bạn có thể thử hướng dùng `nsenter` kết hợp `--pid=host` (như ở Thử thách WS3), hoặc kỹ thuật ghi đè vào `/proc/sys/kernel/core_pattern`, hoặc mở một dạng shell không gắn `tty`. Hãy quan sát xem những `syscall` sinh ra lúc đó có bị các luật hiện tại bỏ sót không.
- *Tự kiểm:* Trước khi thêm luật, bước tấn công đó tạo ra đúng `0` cảnh báo. Sau khi nạp luật mới, cùng bước đó tạo ra `≥1` cảnh báo. Vậy là bạn đã có ví dụ thứ hai về quá trình "tìm điểm mù → bổ sung luật" do chính mình thực hiện!

**Thử thách 2 — Thiết lập phản ứng tự động khi Falco phát cảnh báo.**
Ngoài việc để Falco ghi cảnh báo vào tệp log, bạn hãy thử thiết lập để một cảnh báo về hành vi nguy hiểm (chẳng hạn hành vi mở `docker.sock` từ trong container) kích hoạt một phản ứng tự động — như ghi cảnh báo khẩn ra tệp, gửi thông báo qua webhook, hoặc tự động dừng ngay container vi phạm — thông qua `falcosidekick` hoặc cơ chế output program.
- *Gợi ý:* Tìm hiểu cấu hình `program_output` của Falco hoặc dựng `falcosidekick`, rồi kiểm thử bằng cách chạy lại riêng bước khai thác socket.
- *Tự kiểm:* Hãy kiểm tra xem mỗi cảnh báo có kích hoạt phản ứng đúng `1` lần hay không (tránh tạo vòng lặp vô hạn nhé!). Bạn hãy viết thêm 2 câu bàn về cả lợi ích và rủi ro của tự động hóa. Trong thực tế, một *false positive* (cảnh báo nhầm) có thể khiến hệ thống tự động dừng nhầm `workload` quan trọng đang phục vụ khách hàng như thế nào?

---

## D. Đáp án tham khảo (mở sau khi đã làm B & C)

*Số liệu đo thực tế trên VM lab: Docker 29.10.2, Falco 0.45.x (modern-eBPF), cgroup v2.*

- **Thí nghiệm 6C — độ phủ (coverage) của bộ luật do nhóm viết trong một lần chạy `vulnerable`** (số lần ghi nhận có thể chênh lệch nhẹ giữa các lần chạy):

  | Luật do nhóm viết | Số lần | Bước được phát hiện |
  |---|---:|---|
  | DSL Shell In Container | 9 | 02 RCE (shell khởi chạy trong `dsl-web`) |
  | DSL Suspicious Tool In Container | 6 | 03a/03b công cụ thu thập thông tin và thoát container (`lsblk`, `debugfs`, …) |
  | DSL Docker Socket Opened In Container | 4 | 04b socket được mount hoặc mở (`dsl-socket`, `dsl-api`) |
  | DSL Sensitive Host File Read In Container | 3 | thoát container qua API/socket và đọc `/host/root/HOST_PROOF.txt` |
  | **DSL Raw Disk Device Opened In Container** | 2 | 03b `debugfs` đọc `/dev/sda1` (đã bổ sung luật để phát hiện) |
  | DSL Host-Mounting/Privileged Container Launched | 1 | khởi động container có bind-mount từ host |

  **Các luật có sẵn (built-in) của Falco cũng ghi nhận những cảnh báo sau:** `"Debugfs launched in a privileged container"` (×2), `"Detected AWS credentials search activity"` (×1, phát hiện lệnh `grep` khi tìm chuỗi khóa `AKIA…`), và `"Shell … with an attached terminal"` (×1). **Như vậy, mỗi bước diễn ra trong container đều kích hoạt ≥1 luật do nhóm viết. Một luật có sẵn của Falco cũng phát hiện bước thu thập thông tin (recon) từ phía host.**

  **Cách nhóm tìm ra điểm mù và bổ sung luật:** Trước khi nhóm bổ sung luật theo dõi truy cập trực tiếp vào ổ đĩa, hành vi thoát container bằng `debugfs` đã **lọt qua** luật `DSL Sensitive Host File Read` (vốn chỉ kiểm tra tên tệp), bởi vì `debugfs` mở trực tiếp thiết bị khối `/dev/sda1` chứ không gọi lệnh mở tệp thông thường. Sau khi nhóm viết thêm luật **`DSL Raw Disk Device Opened In Container`** (với điều kiện phát hiện hành vi container mở `/dev/sd*|/dev/nvme*|/dev/dm-*|/dev/mapper/*`) đồng thời bổ sung `debugfs` và `dd` vào danh mục công cụ đáng ngờ, *chính bộ luật riêng của nhóm* đã phát hiện hành vi này **2 lần**. Nhờ vậy, nhóm có thể chủ động phát hiện hành vi này mà không còn phụ thuộc vào luật có sẵn của Falco.

  **Hai lưu ý khi đọc bảng độ phủ để trình bày chính xác kết quả trước hội đồng:**
  - Luật `DSL Host-Mounting/Privileged Container Launched` chỉ phát cảnh báo khi người dùng khởi động container bằng **công cụ dòng lệnh** (`docker`/`runc`) có chuỗi `/:/host` hoặc `--privileged` trong dòng lệnh. Vì vậy, con số "1" ở trên thuộc về kịch bản dùng Docker CLI (ví dụ qua `docker.sock`). Còn **chuỗi tấn công chính lại tạo container có bind-mount từ host trực tiếp qua Docker API** (không hề gọi lệnh CLI), nên luật này *không* phát cảnh báo cho chuỗi chính. Tuy vậy, luật `DSL Sensitive Host File Read` vẫn phát hiện được bước này ngay khi container mới đọc `/host/root/HOST_PROOF.txt`. Vì vậy khi thuyết trình, đừng khẳng định luật host-mounting "phát hiện được mọi cách khởi động container".
  - Còn một luật *đã phát cảnh báo* nhưng nhóm không đưa vào bảng. Luật `DSL Outbound Docker API Connection` (mức NOTICE) được kích hoạt khi container web mở kết nối tới `api-exposed:2375` trong chuỗi chính. Vì cảnh báo này ở mức NOTICE nên nhóm thống kê riêng. Bạn vẫn sẽ thấy cảnh báo trong log khi thực hành (số lần xuất hiện tùy từng lần chạy).

- **Chạy đối chiếu trước và sau khi gia cố (chạy lại cùng một chuỗi tấn công trên stack `hardened`):**

  | Bước | Vulnerable | Hardened |
  |---|---|---|
  | Image recon | lộ thông tin bí mật (secret), ~1550 HIGH CVE (Trivy) | **không lộ secret**, số CVE ít hơn nhiều |
  | RCE trong ứng dụng | `uid=0` (shell chạy) | **DENIED** — distroless không có `/bin/sh`, `docker exec /bin/sh` cũng thất bại nhưng `/healthz` vẫn phản hồi (ứng dụng vẫn chạy, lệnh chèn vào không thực thi được) |
  | Kiểm tra quyền | `CapEff`=tất cả capability, thấy `/dev/sda` của host | **least privilege** — `CapEff=0000000000000000`, uid 1000, Seccomp bật, NoNewPrivs=1, root fs `ro`, **không thấy thiết bị khối của host** |
  | Escape socket/API | docker.sock + 2375 → quyền root trên host | proxy **không truy cập được từ mạng của ứng dụng** (internal `proxynet`) **và** `POST /containers/create` → **403** (allow-list `POST=0`) |

  **Cách đọc và bình luận bảng này:** Ứng dụng chạy trên bản `hardened` *vẫn còn nguyên lỗi trong mã nguồn* (cùng lỗ hổng injection đó), nhưng chuỗi tấn công bị chặn nhờ ba biện pháp: **loại bỏ shell để lệnh chèn vào không thực thi được, thu hồi đặc quyền để ngăn leo thang và không gắn trực tiếp socket để chặn đường truy cập sang host (pivot)**. Ý tưởng *"giới hạn phạm vi ảnh hưởng của lỗi ở từng lớp"* là luận điểm xuyên suốt phần phòng thủ của nhóm.

- **Kết quả chấm điểm `docker-bench`:** Trên stack `hardened`, bạn có thể kỳ vọng `PASS` ở phần lớn các hạng mục kiểm tra tầng runtime, và còn lại một số cảnh báo `WARN` ở tầng host hoặc daemon mà nhóm chưa điều chỉnh (ví dụ cấu hình auditing hệ thống, `live-restore`, hay `userns-remap` nếu bạn chưa áp dụng thêm cấu hình `daemon-hardened.json`). Hãy sử dụng bảng điểm này như một thước đo chuẩn ngành đáng tin cậy để củng cố lập luận, chứ không xem nó là bằng chứng duy nhất.

> **Lưu ý khi trình bày kết quả:** Độ phủ cảnh báo của Falco (coverage) **không đồng nghĩa** với việc Falco *ngăn chặn* được cuộc tấn công. Falco làm nhiệm vụ phát cảnh báo. Ở cấu hình mặc định, Falco không chặn hành vi. Số lần mỗi luật được kích hoạt cũng có thể chênh lệch nhẹ tùy lần chạy và tùy phiên bản kernel. Khi viết báo cáo hay thuyết trình, hãy trình bày chuẩn xác là *"mọi bước đều kích hoạt ≥1 alert trong các lần chạy thực nghiệm của mình"*, tuyệt đối không tuyên bố *"đảm bảo phát hiện 100%"*.

---

## E. Nâng cao (tùy chọn)

Nếu còn thời gian và muốn tìm hiểu sâu hơn để có thêm điểm nhấn khi trình bày trước hội đồng:

- Thử áp dụng cấu hình gia cố cho chính Docker daemon trong `provision/daemon-hardened.json` (kích hoạt `userns-remap`), sau đó chạy lại `docker-bench` để xem có thêm bao nhiêu mục đạt yêu cầu và điểm số cải thiện được bao nhiêu.
- Tự tạo một **seccomp profile có giới hạn chặt chẽ hơn** phù hợp với nhu cầu của ứng dụng (xem hướng dẫn chi tiết trong `defense/hardening/README.md`) và minh họa trực tiếp cách cấu hình này chặn một `syscall` mà profile mặc định của Docker vẫn cho phép.

---

## F. Bàn giao cho bạn phụ trách tổng hợp báo cáo và slide (workstream 5)

Khi hoàn tất phần việc của mình, bạn hãy tập hợp 4 nội dung sau rồi gửi cho bạn phụ trách tổng hợp báo cáo và slide ở Workstream 5 nhé:

- **2–3 câu trả lời ngắn gọn, rõ ý** cho câu hỏi thuyết trình ở đầu tài liệu.
- **Bảng thống kê độ phủ 6C** đi kèm phần giải thích cách nhóm phát hiện điểm mù liên quan đến `debugfs` rồi viết luật bổ sung (quá trình "tìm điểm mù → bổ sung luật" là một ví dụ đáng đưa lên slide).
- **Bảng đối chiếu `before/after`** cho cùng một chuỗi tấn công, ghi rõ kết quả ở từng bước và **lý do kỹ thuật** khiến bước đó bị chặn.
- **Một dòng tóm tắt điểm số `docker-bench`** (so sánh trước và sau khi chuyển sang `hardened`) kèm lời lưu ý rõ ràng rằng bảng điểm này đóng vai trò *bổ sung* chứ không thay thế kết quả chạy lại chuỗi khai thác thực tế — và đừng quên gửi kèm kết quả **Thử thách 1** nếu bạn đã hoàn thành nhé!
