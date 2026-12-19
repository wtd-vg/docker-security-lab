# Workstream 1 — Images

> **Câu hỏi bạn cần trả lời khi thuyết trình:** *"Vì sao một image vừa build xong lại có thể làm lộ secret và chứa hàng nghìn lỗ hổng đã có mã CVE? Khi quét cùng một image, các trình quét có cho kết quả giống nhau không?"*

Người thực hiện: ____________  ·  Lab: `docker-sec-lab/vuln-web` vs `docker-sec-lab/hardened-web`  ·  Thí nghiệm phụ trách: **6A (độ lệch kết quả giữa các trình quét)**

Nếu đây là lần đầu bạn làm quen với bảo mật Docker, bạn cứ yên tâm nhé. Mình sẽ hướng dẫn bạn từng bước một. Bí quyết để học nhanh và nhớ lâu ở đây rất đơn giản: trước mỗi lệnh quan trọng, bạn hãy dừng lại vài giây để **tự đoán kết quả**, rồi mới chạy lệnh, quan sát kết quả và tìm hiểu cơ chế hoạt động. Đừng ngại đoán sai! Nếu kết quả khác với dự đoán ban đầu, hãy thử tìm xem vì sao lại có sự khác biệt đó. Khi tự mình giải thích được, bạn sẽ nhớ bài lâu hơn nhiều. Nhớ tự tay làm trọn vẹn phần B và tự trả lời phần C trước khi kéo xuống mở **D. Đáp án tham khảo** nhé.

---

## A. Kiến thức nền tảng (hiểu bản chất để tự tin giải thích không cần nhìn giấy)

Nhiều người mới dùng Docker hay hình dung một image giống như một ổ đĩa ảo nguyên khối — tạo file rồi xóa đi là sạch. Thực tế, Docker lưu dữ liệu theo cách khác. Chính hiểu lầm này đã dẫn đến nhiều sự cố lộ mật khẩu trong các ứng dụng thực tế.

Hãy tưởng tượng một Docker image giống như **một xấp giấy kính trong suốt xếp chồng lên nhau, mỗi tờ là một lớp chỉ đọc (`read-only layer`)**. Mỗi khi bạn viết một lệnh làm thay đổi filesystem trong `Dockerfile` (chẳng hạn `RUN`, `COPY`, hay `ADD`), Docker sẽ đặt thêm một tờ giấy kính mới lên trên chồng cũ. Khi bạn khởi chạy container, Docker phủ thêm một lớp mỏng có thể ghi dữ liệu (`writable`) lên trên cùng. Bạn có thể hình dung lớp này như một tờ giấy nháp dùng tạm.

Cách lưu trữ này có một hệ quả quan trọng về bảo mật. **Mỗi layer bên dưới vẫn giữ nguyên dữ liệu đã ghi vào thời điểm tạo layer đó**. Giả sử ở tờ giấy kính số 2, bạn lỡ viết mật khẩu bằng bút không xóa được. Sang tờ số 4, bạn nhận ra và lấy một miếng băng keo đục dán đè lên đúng chỗ đó. Nếu nhìn từ trên thẳng xuống (tức là nhìn vào filesystem cuối cùng khi container đang chạy), bạn thấy mật khẩu đã biến mất. Nhưng bất kỳ ai cầm cả xấp giấy kính (tức là tải được image về) chỉ cần nhấc tờ số 4 ra là đọc rõ mồn một chữ trên tờ số 2. Lệnh `rm` trong `Dockerfile` chính là miếng băng keo đó: nó chỉ **giấu** file khỏi hệ thống file mà bạn nhìn thấy trong container, chứ **không hề xóa** file khỏi image.

Khi phân tích một image, bạn sẽ thấy secret thường rò rỉ qua hai con đường rất khác nhau — điều đáng lưu ý là **ở cả hai trường hợp, người có image đều có thể đọc được secret mà không cần khởi chạy container**:

Con đường thứ nhất là **lộ qua metadata**. Khi người viết đặt mật khẩu vào `ENV`, `ARG`, `LABEL`, hoặc gõ thẳng vào nội dung câu lệnh `RUN`, nó giống như in mật khẩu ngay lên nhãn dán ngoài vỏ hộp. Ai có image chỉ cần gõ `docker history` hoặc `docker inspect` là có thể đọc được những thông tin đó ngay cả khi chưa chạy container lần nào. Con đường thứ hai là **lộ qua filesystem**, tức là file nhạy cảm đã được ghi ra đĩa ở layer trước rồi mới bị "xóa" ở layer sau. Kẻ tấn công chỉ cần xuất image thành gói nén (`tarball`) bằng `docker save`, bung các layer bên trong ra là khôi phục được nguyên bản.

Ngoài nguy cơ lộ secret, bạn cũng cần để ý đến việc chọn base image vì lựa chọn này ảnh hưởng trực tiếp đến số lỗ hổng đã biết trong image của bạn (**CVE**). Khi bạn dùng một base image có dung lượng lớn và đã cũ (ví dụ `python:3.9-bullseye`), chuyện đó giống như bạn chỉ cần một con dao gọt trái cây nhưng lại bê nguyên cả một nhà kho dụng cụ cũ về nhà. Base image và các thư viện phụ thuộc kéo theo hàng trăm gói của hệ điều hành và ngôn ngữ lập trình mà ứng dụng của bạn chẳng bao giờ đụng tới — và mỗi gói thừa đó là một thành phần có thể chứa lỗ hổng đã được gán mã CVE.

Để kiểm soát xem bên trong "nhà kho" ấy thực sự chứa những gì, người ta dùng **SBOM (Software Bill of Materials)** — danh mục liệt kê tất cả các gói có trong image, được lưu ở định dạng mà phần mềm có thể đọc và xử lý tự động (trong bài lab này, bạn sẽ dùng Syft để tạo danh mục). Nhìn chung, càng ít gói thì `attack surface` (bề mặt tấn công) càng hẹp, và số CVE bạn cần theo dõi cũng càng ít.

Khi dùng các công cụ phổ biến như Trivy, Grype hay Docker Scout để quét CVE, bạn sẽ thấy một điểm đáng chú ý. **Các trình quét có thể cho kết quả khác nhau ngay cả khi quét cùng một image**. Hãy hình dung ba bác sĩ cùng khám một bệnh nhân nhưng mỗi người lại tra một cuốn cẩm nang y khoa riêng: các công cụ này dùng *cơ sở dữ liệu lỗ hổng khác nhau*, *quy tắc so khớp phiên bản khác nhau*, và *nguồn đánh giá mức độ nghiêm trọng (`severity`) khác nhau*. Vì thế, số lượng CVE mà mỗi công cụ báo cáo có thể chênh lệch đáng kể. Nếu chỉ dựa vào một trình quét, bạn dễ bỏ sót lỗ hổng và tưởng rằng image đã an toàn. **Trong thí nghiệm 6A, bạn phụ trách đo độ lệch giữa các kết quả quét bằng số liệu thực tế.**

Vậy làm thế nào để giảm rủi ro ngay từ khâu chọn base image? Đó là chuyển sang các **image tối giản hoặc `distroless`** — những base image đã lược bỏ hoàn toàn `shell`, bỏ luôn trình quản lý gói, chỉ giữ lại đúng phần `runtime` vừa đủ để chạy ứng dụng. Cách làm này vừa giảm đáng kể số CVE do các gói không cần thiết mang theo, vừa loại bỏ những công cụ mà kẻ tấn công có thể tận dụng nếu đã vào được container (các bạn phụ trách workstream 2 và 4 sẽ minh họa rõ tác dụng này).

Trước khi gõ bất kỳ lệnh nào trên máy, bạn hãy mở hai file `lab/images/vuln/Dockerfile` và `lab/images/hardened/Dockerfile` trong repo ra đọc song song nhé. Hãy thử tự mình chỉ ra những cách làm dễ gây rủi ro (`anti-pattern`) ở file đầu tiên và cách người ta khắc phục ở file thứ hai — nếu nhận ra sự khác biệt ngay khi đọc mã nguồn, bạn sẽ dễ hiểu hơn vì sao mình cần thực hiện từng bước dưới đây.

---

## B. Tự tay thực hành — phân tích image như một pentester

> **Chuẩn bị:** mở terminal trên VM lab, chạy `./lab/provision/setup.sh --status` để chắc cả 2 image đều báo `OK`, rồi `cd ~/Final_pentest`.

Trong phần này, bạn đóng vai người kiểm thử vừa lấy được một image và cần đánh giá nó có an toàn không. Hành trình đi theo bốn chặng: moi thông tin rò rỉ qua metadata, khôi phục những file tưởng đã bị xóa, đo xem image "nặng" tới đâu, rồi so sánh kết quả giữa các máy quét. Ở mỗi bước, bạn hãy đoán kết quả trước khi gõ Enter — thói quen đó giúp bạn hiểu cơ chế chứ không chỉ chép lệnh. Script `recon.sh` để dành cuối chặng, dùng đối chiếu cho chắc.

### Giai đoạn 1 — Moi rò rỉ qua metadata (chưa cần chạy container)

#### Bước 1 — Kiểm kê: trong tay đang có gì?

```bash
docker images | grep docker-sec-lab
docker image inspect docker-sec-lab/vuln-web:latest --format 'layers={{len .RootFS.Layers}}  size={{.Size}}'
```

Bạn có hai image cùng chạy một ứng dụng: bản đầy lỗ hổng `vuln-web` và bản đã gia cố `hardened-web`. Hãy chú ý ngay tới chênh lệch về số layer và dung lượng giữa chúng — đó là manh mối đầu tiên cho thấy bên trong mỗi image chứa nhiều hay ít thứ.

#### Bước 2 — Rò rỉ metadata (1): đọc lịch sử tạo image

```bash
docker history --no-trunc docker-sec-lab/vuln-web:latest | less   # q để thoát
```

Đọc kỹ danh sách, bạn sẽ thấy một dòng `RUN ... rm -rf /root/.aws /root/.ssh` nằm ở layer *sau* layer đã tạo ra chúng — rõ ràng người viết Dockerfile đã cố dọn dấu vết. Nhớ lại hình ảnh xấp giấy kính ở phần A và thử đoán: lệnh `rm` đó có thật sự gỡ được secret ra khỏi image, hay chỉ là miếng băng keo đục dán đè lên? Giữ câu trả lời của bạn lại tới Bước 5 để đối chiếu.

#### Bước 3 — Rò rỉ metadata (2): đọc secret thẳng từ config, không chạy container

```bash
docker image inspect docker-sec-lab/vuln-web:latest \
  --format '{{range .Config.Env}}{{println .}}{{end}}' | grep -Ei 'key|token|pass|secret|aws'
```

Màn hình in thẳng ra `AWS_ACCESS_KEY_ID`, `DB_PASSWORD`… dù chưa có container nào khởi chạy. Lý do là `docker inspect` đọc từ phần **config JSON** của image — nơi lưu `ENV`, `CMD` và lịch sử layer — vốn gắn với manifest và tách rời khỏi filesystem. Nói cách khác, ai đặt secret vào `ENV` thì chẳng khác gì in nó lên nhãn dán ngoài vỏ hộp, mở ra là thấy.

### Giai đoạn 2 — Khôi phục file đã "xóa" từ layer thô

#### Bước 4 — Xuất image thành tarball và mở bung các layer

```bash
mkdir -p /tmp/img && docker save docker-sec-lab/vuln-web:latest -o /tmp/img/i.tar
cd /tmp/img && tar xf i.tar && ls blobs/sha256/ | head
```

Mỗi file trong `blobs/sha256/` là một **layer blob** — một bản *tar diff* chỉ chứa phần thay đổi so với layer bên dưới. Đây chính là hình hài "trần" của image, tức từng tờ giấy kính riêng lẻ trước khi được xếp chồng lại thành filesystem cho container.

#### Bước 5 — Tự tay tìm và lấy lại secret "đã bị rm"

```bash
# layer nào CÒN giữ file credentials?
for l in blobs/sha256/*; do tar -tf "$l" 2>/dev/null | grep -q 'root/.aws/credentials' && echo "secret ở layer: $l"; done
# lấy nguyên nội dung ra màn hình (không cần chạy container):
for l in blobs/sha256/*; do tar -xOf "$l" root/.aws/credentials 2>/dev/null; done
# thử tiếp khóa SSH và /etc/passwd:
for l in blobs/sha256/*; do tar -tf "$l" 2>/dev/null | grep -qE 'root/.ssh/id_rsa' && echo "ssh key ở: $l"; done
cd ~/Final_pentest
```

Đây là câu trả lời cho câu hỏi ở Bước 2: dù lệnh `rm` đã chạy, bạn vẫn moi lại được nguyên vẹn cặp khóa AWS và SSH key từ blob của layer cũ. Miếng băng keo chỉ che được bề mặt, còn chữ trên tờ giấy kính bên dưới vẫn còn đó.

#### Bước 6 — Vì sao `rm` không xóa được? (cơ chế cốt lõi)

Theo chuẩn **OCI**, một image gồm một manifest trỏ tới nhiều layer blob, và mỗi layer là một *tar diff* bất biến, được định danh bằng hash nội dung. Khi bạn `rm` một file ở layer sau, Docker không quay xuống sửa layer cũ — nó chỉ ghi vào layer mới một **whiteout file** (ví dụ `.wh.credentials`), đóng vai trò như tấm biển dặn "khi hợp nhất thì ẩn file này đi". Bản thân file gốc vẫn nằm nguyên trong blob cũ, và vì ở bước trước bạn bung thẳng blob ra chứ không nhìn qua filesystem đã hợp nhất, nên dữ liệu gốc hiện ra đầy đủ. Bài học rút ra rất dứt khoát: đừng bao giờ dùng `rm` trong Dockerfile để "dọn" secret — hãy làm sao để secret không bao giờ được ghi vào image ngay từ đầu.

<figure class="diagram">
<svg viewBox="0 0 860 340" role="img" aria-label="Sơ đồ: image là xấp layer bất biến; credentials được ghi ở layer 2, layer 4 chỉ thêm whiteout để ẩn nó. Khi hợp nhất lúc chạy, file trông như đã bị xóa; nhưng docker save rồi bung blob của layer 2 thì đọc lại được nguyên văn secret." xmlns="http://www.w3.org/2000/svg" style="max-width:100%;height:auto;font-family:inherit">
  <defs>
    <marker id="w_ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="currentColor"/></marker>
    <marker id="w_ahr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="#dc2626"/></marker>
  </defs>
  <text x="40" y="86" font-size="12" font-weight="600" opacity="0.8">Image = xấp layer bất biến (OCI)</text>
  <!-- stack bottom→top -->
  <rect x="40" y="250" width="210" height="42" rx="6" fill="none" stroke="currentColor" stroke-width="1.4"/>
  <text x="56" y="276" font-size="11.5">Layer 1 · base OS</text>
  <rect x="40" y="200" width="210" height="42" rx="6" fill="none" stroke="#d97706" stroke-width="1.9"/>
  <text x="56" y="221" font-size="11.5" fill="#d97706">Layer 2 · COPY credentials</text>
  <text x="56" y="236" font-size="10" fill="#d97706" opacity="0.9">← secret ghi thật vào đây</text>
  <rect x="40" y="150" width="210" height="42" rx="6" fill="none" stroke="currentColor" stroke-width="1.4"/>
  <text x="56" y="176" font-size="11.5">Layer 3 · RUN app</text>
  <rect x="40" y="100" width="210" height="42" rx="6" fill="none" stroke="#dc2626" stroke-width="1.6"/>
  <text x="56" y="120" font-size="11.5" fill="#dc2626">Layer 4 · RUN rm</text>
  <text x="56" y="135" font-size="10" fill="#dc2626" opacity="0.9">chỉ thêm .wh.credentials (ẩn)</text>
  <!-- two views -->
  <path d="M250 135 C 360 135, 360 134, 468 134" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#w_ah)"/>
  <text x="300" y="124" font-size="10.5" text-anchor="middle" opacity="0.75">hợp nhất khi chạy</text>
  <path d="M250 260 C 360 260, 360 262, 468 262" fill="none" stroke="#dc2626" stroke-width="1.8" marker-end="url(#w_ahr)"/>
  <text x="305" y="282" font-size="10.5" text-anchor="middle" fill="#dc2626">docker save → bung blob</text>
  <!-- merged view box -->
  <rect x="470" y="98" width="360" height="74" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="486" y="120" font-size="11.5" font-weight="600">Filesystem container (runtime)</text>
  <text x="486" y="142" font-size="11.5">credentials</text>
  <line x1="484" y1="138" x2="560" y2="138" stroke="currentColor" stroke-width="1.3"/>
  <text x="486" y="160" font-size="10.5" opacity="0.8">✓ bị ẩn — nhìn qua tưởng đã sạch</text>
  <!-- raw blob box -->
  <rect x="470" y="226" width="360" height="74" rx="8" fill="none" stroke="#dc2626" stroke-width="1.6"/>
  <text x="486" y="248" font-size="11.5" font-weight="600" fill="#dc2626">Blob thô của Layer 2</text>
  <text x="486" y="270" font-size="11.5">AKIA… / id_rsa / DB_PASSWORD</text>
  <text x="486" y="288" font-size="10.5" fill="#dc2626">✗ đọc lại nguyên văn — không cần chạy container</text>
</svg>
<figcaption><strong>Vì sao <code>rm</code> không xóa được secret:</strong> lệnh <code>rm</code> ở Layer 4 chỉ thêm một <em>whiteout</em> để ẩn file khi hợp nhất, còn bản gốc vẫn nằm trong blob bất biến của Layer 2. Nhìn qua filesystem lúc chạy thì tưởng đã sạch, nhưng <code>docker save</code> rồi bung blob ra là đọc lại được.</figcaption>
</figure>

#### Bước 7 — Đối chiếu với script recon

```bash
bash attacks/01-image-recon/recon.sh docker-sec-lab/vuln-web:latest | tee /tmp/recon.txt
sed -n '28,44p' attacks/01-image-recon/recon.sh   # đoạn docker save + duyệt blob lấy credentials
```

Khi đọc code, hãy tìm xem vì sao tác giả lọc theo `root/.aws/*` và `root/.ssh/*`, và dòng nào in ra bằng chứng xác nhận file khôi phục được đúng là secret chứ không phải file rỗng.

### Giai đoạn 3 — Đo bề mặt tấn công (vì sao bản lỗi vừa nặng vừa nhiều CVE)

#### Bước 8 — So kích thước và đếm số gói (SBOM) bằng tay

```bash
docker images | grep docker-sec-lab
syft docker-sec-lab/vuln-web:latest     -q | wc -l    # số gói bản lỗi
syft docker-sec-lab/hardened-web:latest -q | wc -l    # số gói bản gia cố
```

Trước khi xem con số, hãy đoán mức chênh lệch: gấp đôi, gấp năm, hay hơn nữa? Cùng một mã ứng dụng, nhưng base image kiểu "nhà kho" kéo theo hàng trăm gói mà ứng dụng chẳng bao giờ đụng tới — và như đã nói ở phần A, mỗi gói thừa là một ổ CVE tiềm tàng. Đây là lúc bạn nhìn thấy bằng số liệu cái giá của việc bê cả nhà kho về chỉ để dùng một con dao gọt.

#### Bước 9 — Chứng minh "distroless làm RCE trơ" (nối sang Pillar 2/3)

```bash
docker run --rm --entrypoint sh docker-sec-lab/hardened-web:latest -c 'id'   # thử lấy shell trong bản gia cố
```

Lệnh này thất bại, vì image distroless không hề có `/bin/sh`. Hãy ngẫm ý nghĩa: cùng một lỗ hổng command-injection trong mã ứng dụng, nhưng trên bản distroless kẻ tấn công không tìm đâu ra một cái shell để chạy lệnh chèn thêm. Việc gọn hóa image vì thế vừa cắt bớt CVE, vừa tước luôn bộ đồ nghề mà attacker cần — đồng đội làm WS3 sẽ cho bạn thấy bản `vuln` có sẵn shell nên RCE chạy ngon lành, trong khi bản này thì không.

### Giai đoạn 4 — Thí nghiệm 6A: các máy quét có đồng ý với nhau không?

#### Bước 10 — Tự quét bằng từng công cụ rồi tự so

```bash
trivy image -q --scanners vuln --severity CRITICAL,HIGH --no-progress docker-sec-lab/vuln-web:latest | tail -5
grype docker-sec-lab/vuln-web:latest 2>/dev/null | grep -Ec 'High|Critical'
```

Trước khi chạy, hãy đoán: hai công cụ quét *cùng một image* thì số CVE mức Critical/High sẽ sát nhau hay lệch xa? Và công cụ nào báo nhiều hơn có chắc là chính xác hơn không? Nhớ lại hình ảnh ba bác sĩ cùng khám một bệnh nhân nhưng mỗi người tra một cuốn cẩm nang khác nhau ở phần A.

#### Bước 11 — Chạy bộ so sánh đầy đủ và đọc công thức

```bash
./defense/scanners/compare.sh
python -I ./defense/scanners/parse_results.py
cat defense/scanners/results/comparison.md
```

Hãy dừng lại ở cột cuối, **agreement %**, được tính bằng số CVE mà *cả hai* cùng xếp hạng C/H chia cho số CVE mà *ít nhất một* bên xếp C/H. Mở `parse_results.py` để tìm đúng hàm tính chỉ số này, rồi mở `compare.sh` xác nhận các máy quét chạy trong *cùng điều kiện* (cùng bộ lọc severity, cùng image) — chỉ khi điều kiện đồng nhất thì con số so sánh mới có ý nghĩa.

#### Bước 12 — Đổi một biến: quét bản distroless thì sao?

```bash
trivy image -q --scanners vuln --severity CRITICAL,HIGH --no-progress docker-sec-lab/hardened-web:latest | tail -5
```

Hãy đoán rồi đối chiếu: với image tối giản, tỉ lệ **agreement %** giữa hai công cụ sẽ cao hơn hay thấp hơn? Vì sao càng ít gói thì hai công cụ càng dễ đồng thuận? (Ghi nhận thêm: Docker Scout trả về N/A vì cần `docker login` — bản thân điều đó là một *finding* về rủi ro khi phụ thuộc vào một dịch vụ trực tuyến.)

> **Tự kiểm trước khi qua phần sau:** thử nói trôi chảy ba ý — *vì sao `rm` không xóa được secret khỏi image (whiteout cộng với layer bất biến) · phần lớn CVE của một image thực chất đến từ đâu · chỉ số agreement % đo điều gì, kèm hai lý do kỹ thuật khiến hai máy quét lệch nhau*. Trình bày mạch lạc cả ba là bạn đã làm chủ phần cốt lõi.

---

## ⚠️ Bẫy thường gặp

- **"Mình gõ `rm` ở dòng dưới là xóa sạch rồi mà!"** — Không hề nhé. Như bạn vừa tận mắt chứng kiến, `rm` ở layer sau chỉ ghi thêm một dấu `whiteout` để ẩn file đi, còn dữ liệu gốc vẫn nằm nguyên ở layer trước. Tuyệt đối đừng bao giờ dùng `rm` để "chữa cháy" hay dọn dẹp secret trong `Dockerfile`.
- **Coi con số `agreement %` là hằng số tuyệt đối** — Số lượng CVE được báo cáo có thể thay đổi hằng ngày khi các hãng bảo mật cập nhật cơ sở dữ liệu. Vì vậy, hãy luôn ghi nhận lại phiên bản công cụ và thời điểm quét (lưu tại `results/manifest.txt`). Khi phân tích, bạn nên chú ý đến *xu hướng chung của kết quả* thay vì quá chú trọng vào chênh lệch vài đơn vị (image chứa nhiều gói có nhiều lỗi hơn hẳn image tối giản, và độ lệch giữa các trình quét trên image nhiều gói cũng rất đáng kể).
- **Cho rằng "công cụ nào báo nhiều lỗi HIGH hơn thì quét tốt hơn"** — Chưa chắc đâu! Số cảnh báo cao hơn đôi khi chỉ là do có nhiều cảnh báo sai (`false positive`) hơn. Để đánh giá một trình quét, bạn cần xem công cụ đó nhận diện lỗ hổng chính xác đến đâu và bỏ sót bao nhiêu lỗ hổng thực sự.
- **Quét image trên máy mà quên kiểm tra yêu cầu đăng nhập, cờ `--no-progress` / chế độ offline** — Chẳng hạn, Docker Scout *yêu cầu bạn đăng nhập bằng `docker login`* trước khi quét. Nếu thiếu bước xác thực khiến công cụ trả về rỗng, người mới chạy script tự động rất dễ hiểu nhầm rằng "image này không có lỗ hổng nào".
- **Tuyên bố "`Distroless` = `zero-CVE`"** — Đây là cái bẫy ngôn từ rất dễ bị bắt lỗi khi bảo vệ đồ án. Ngay cả image `distroless` vẫn phải chứa các thư viện nền tảng tối thiểu, và những thư viện đó vẫn có CVE như thường. Hãy luôn diễn đạt chuẩn xác là *"giảm mạnh số lượng CVE"*, đừng bao giờ nói *"hết sạch hoàn toàn"*.

---

## C. Câu hỏi suy ngẫm (tự viết bằng lời của bạn — ghép lại sẽ thành sườn báo cáo)

Bạn hãy thử trả lời 6 câu hỏi dưới đây bằng lời của mình, như khi giải thích cho một bạn cùng nhóm nhé. Khi viết xong, bạn sẽ có sẵn những đoạn phân tích để đưa vào báo cáo của nhóm:

1. Vì sao lệnh `rm` trong `Dockerfile` *không thể* xóa được secret đã trót ghi ở layer trước? Vậy nếu cần dùng thông tin nhạy cảm trong quá trình đóng gói hoặc vận hành, cách làm **đúng chuẩn** là gì? *(Hãy liên hệ tới `multi-stage` build, cơ chế `--mount=type=secret` lúc build, và việc cấp phát qua secret manager ở thời điểm `runtime`.)*
2. Đứng ở góc độ kẻ tấn công, giữa **lộ metadata** và **lộ filesystem** thì kịch bản nào nguy hiểm / dễ khai thác hơn — và vì sao điểm chung đáng sợ của *cả hai* là đều không cần khởi chạy container?
3. Image chứa nhiều gói và image tối giản đều chạy **cùng một đoạn mã ứng dụng**. Vậy tại sao tổng số CVE trên hai image lại chênh lệch nhiều đến thế? Từ đó bạn suy ra *phần lớn CVE của một container image thực chất nằm ở đâu*?
4. Hãy chọn thử 1 gói phần mềm có lỗ hổng đã được gán mã CVE trong bản image chưa gia cố: gói đó là thư viện mà *mã ứng dụng* trực tiếp sử dụng, hay là gói mà *base image* tự động kéo theo? Quan sát này gợi ra bài học gì cho chiến lược vá lỗi?
5. Vì sao kết quả của Trivy và Grype chênh lệch nhiều khi quét image chứa nhiều gói phần mềm, nhưng lại trùng khớp nhiều hơn hẳn khi quét image tối giản?
6. Trong bài lab vừa chạy, Docker Scout không trả về dữ liệu quét: nguyên nhân là gì? Theo bạn, việc một công cụ bảo mật *"bắt buộc phải có tài khoản online mới chạy được"* có phải là một rủi ro vận hành đáng ghi chú lại cho doanh nghiệp không?

---

## 🎯 Thử thách tự giải (không có lời giải sẵn — chỉ gợi ý)

**Thử thách 1 — Tự khắc phục lỗi làm lộ secret (thực hành trực tiếp trên Dockerfile).**
Bạn hãy sao chép `lab/images/vuln/Dockerfile` ra một bản riêng rồi chỉnh sửa lại sao cho sau khi build thành image mới, đem `recon.sh` ra quét thử sẽ **không còn khôi phục được bất kỳ secret nào** — dù kiểm tra trong metadata hay trong filesystem — trong khi ứng dụng web vẫn khởi chạy bình thường.
- *Gợi ý:* nguyên tắc cốt lõi là secret dùng lúc build (`build-time`) tuyệt đối không bao giờ được nằm lại trong bất kỳ layer nào, còn secret dùng lúc chạy (`runtime`) không được khai báo cứng trong `ENV`. Hãy tìm hiểu cách kết hợp `multi-stage` cùng cú pháp `RUN --mount=type=secret` (cần bật BuildKit).
- *Tự kiểm tra kết quả:* chạy lại `recon.sh` trên image mới của bạn → kết quả ở cả 3 phần báo cáo rò rỉ đều phải trống. Khi kiểm tra `docker history`, bạn cũng không được thấy dấu vết nào của secret.

**Thử thách 2 — Tìm nguyên nhân khiến hai trình quét cho kết quả khác nhau (điều tra chuyên sâu).**
Từ bảng kết quả của thí nghiệm 6A, bạn hãy chọn ra **5 mã CVE** mà Trivy gắn nhãn `HIGH` nhưng Grype lại **không** báo ở mức đó (hoặc chọn theo chiều ngược lại). Với từng mã CVE, hãy tìm hiểu *vì sao hai trình quét cho kết quả khác nhau*. Có phải CSDL của công cụ kia chưa có mã CVE đó? Hay công cụ có ghi nhận nhưng đánh giá mức `severity` khác? Cũng có thể hai công cụ xác định khoảng `version` bị ảnh hưởng khác nhau chăng?
- *Gợi ý:* hãy xuất báo cáo chi tiết ra định dạng JSON bằng `trivy image --format json` và `grype -o json`, lọc theo từng mã CVE-ID để đặt trường `severity` cũng như tên gói + `version` cạnh nhau. Sau đó tra cứu mã CVE ấy trên NVD cùng trang `advisory` của nhà phát hành OS để đối chiếu.
- *Tự kiểm:* với cả 5 mã CVE, bạn có thể giải thích vì sao kết quả chênh lệch và xếp từng mã vào đúng 1 trong 3 nhóm nguyên nhân đã tìm hiểu ở Bước 4.

---

## D. Đáp án tham khảo (mở sau khi đã làm B & C)

*Số liệu đo chuẩn trên VM lab với bộ công cụ: Docker 29.10.2, Trivy 0.77.0, Grype 0.124.0, Syft 1.58.0.*

- **Đã xác nhận secret bị lộ qua các layer trong lần chạy thực tế.** Kết quả `docker history` chỉ rõ dòng `RUN /bin/sh -c rm -rf /root/.aws /root/.ssh` nằm ở layer **sau** layer đã tạo ra chúng. Bất chấp lệnh `rm` đó:
  - **Lộ qua metadata (env):** thu được trọn bộ `DB_PASSWORD=S3cr3t-Lab-DB-Pass!`, `INTERNAL_API_TOKEN=lab-tok-7f3a9c2e4b`, `AWS_ACCESS_KEY_ID=AKIAIOSFODNN7EXAMPLE`, và `AWS_SECRET_ACCESS_KEY=wJalr…EXAMPLEKEY`.
  - **Lộ qua filesystem (khôi phục file sau khi đã `rm`):** lấy lại nguyên vẹn `/root/.aws/credentials` (vẫn chứa nguyên cặp khóa AWS) và `/root/.ssh/id_rsa` (SSH private key giả lập trong lab). Cả hai file đều được trích xuất trực tiếp từ tarball của layer cũ.

- **So sánh kích thước image và số lượng gói phần mềm:** bản chưa gia cố `vuln-web` nặng khoảng **1.38 GB** so với bản tối ưu `hardened-web` chỉ vỏn vẹn **87.6 MB** (nhỏ gọn hơn ~**16×**). Kiểm kê SBOM cho thấy sự chênh lệch tương ứng: **449** gói ở bản `vuln` so với chỉ **41** gói ở bản `hardened` (ít hơn ~**11×**).

- **Thí nghiệm 6A — độ lệch kết quả giữa các trình quét theo từng loại image** (C/H = Critical/High):

  | Image | Trivy C/H | Grype C/H | Trivy∩Grype (C+H) |
  |---|---|---|---:|
  | `vuln-web` (base python:3.9-bullseye) | **38 / 1550** | **46 / 259** | **13%** |
  | `python:3.9-bullseye` (chỉ base) | 38 / 1547 | 46 / 256 | 13% |
  | `python:3.11-slim-bookworm` | 2 / 34 | 4 / 42 | 32% |
  | `gcr.io/distroless/python3-debian12` | 2 / 51 | 5 / 73 | 42% |
  | `hardened-web` (base distroless) | 2 / 51 | 5 / 73 | 42% |

  **Cách đọc và giải thích bảng số liệu khi thuyết trình:**
  1. **Việc chọn base image gần như quyết định số lượng CVE trong thí nghiệm này:** chỉ cần chuyển nền tảng từ `bullseye` sang nhánh `slim` hoặc `distroless` đã giúp giảm số lỗi CRITICAL từ ~38 xuống còn ~2.
  2. **Kết quả của hai trình quét chỉ trùng khớp ~13% ở nhóm lỗi C+H trên image chứa nhiều gói:** bạn có thể thấy Trivy báo số lỗi HIGH cao hơn hẳn (1550 so với 259), trong khi Grype lại báo số lỗi CRITICAL nhỉnh hơn (46 so với 38). Chênh lệch này phản ánh sự khác nhau về nguồn CSDL và thuật toán so khớp. Bạn có thể thấy không có công cụ nào luôn báo nhiều lỗi hơn công cụ kia ở mọi mức độ nghiêm trọng.
  3. **`Distroless` không có nghĩa là zero-CVE:** ngay trên nền `distroless`, các thư viện nền tảng vẫn còn tồn tại ~2 lỗi Critical và ~51 lỗi High (theo Trivy). Vì vậy, khi trình bày hãy khẳng định đây là giải pháp *"thu hẹp đáng kể bề mặt tấn công"*, không nói *"không còn lỗ hổng nào"*.

- **Trường hợp Docker Scout = N/A.** Công cụ này không thực hiện quét image trên máy nếu người dùng chưa thực hiện `docker login`. Bạn có thể ghi nhận xét này trong 1 dòng của báo cáo. Khi một trình quét phụ thuộc vào tài khoản và dịch vụ đám mây, các bên mà người dùng cần tin cậy (`trust profile`) và khả năng sẵn sàng của dịch vụ (`availability`) sẽ rất khác so với các công cụ có thể chạy độc lập, không cần kết nối mạng như Trivy hay Grype.

> ⚠️ **Lưu ý để báo cáo trung thực kết quả thực nghiệm:** Các số liệu cụ thể có thể thay đổi đôi chút tùy thời điểm từng trình quét cập nhật cơ sở dữ liệu. Điều bạn cần chú ý là *xu hướng chung* (số CVE trên image nhiều gói ≫ số CVE trên image tối giản, và kết quả của Trivy và Grype rất ít trùng khớp trên image nhiều gói). Nếu số liệu bạn thu được chênh lệch nhiều so với bảng trên, hãy ghi rõ phiên bản công cụ cùng ngày quét (lấy trong `defense/scanners/results/manifest.txt`) rồi giải thích sự chênh lệch đó trong báo cáo. Như vậy, người đọc có thể hiểu rõ kết quả bạn thực sự quan sát được.

---

## E. Tìm hiểu nâng cao (tùy chọn nếu bạn muốn có thêm điểm cộng)

Nếu hoàn thành sớm và muốn phân tích sâu hơn khi thuyết trình, bạn có thể thử thêm vài hướng nhỏ sau:

- Chạy công cụ `dive docker-sec-lab/vuln-web:latest` để xem cấu trúc của từng layer. Hãy thử tìm xem layer nào gây lãng phí nhiều dung lượng nhất và tính chính xác phần dung lượng bị lãng phí.
- Tạo một tài khoản Docker Hub miễn phí (chỉ dùng tạm cho lab rồi bỏ) để đăng nhập và mở khóa Docker Scout, rồi bổ sung kết quả vào bảng thí nghiệm 6A để so sánh cả 3 trình quét. Theo bạn, kết quả của Scout gần với kết quả của Trivy hay của Grype hơn?
- Thử ký số image `hardened` bằng `cosign`, đồng thời giải thích rõ một nguyên lý bảo mật chuỗi cung ứng rất hay bị nhầm: xác thực nguồn gốc (`provenance` — chứng minh được ai đã build image và nó không bị đánh tráo) không đồng nghĩa với việc xác nhận image đó không chứa lỗ hổng (`vulnerability-free`).

---

## F. Chuẩn bị phần bàn giao cho bạn phụ trách viết báo cáo & làm slide (Workstream 5)

Khi hoàn thành phần việc của mình, bạn hãy tập hợp đầy đủ những tài liệu dưới đây và gửi cho bạn phụ trách tổng hợp báo cáo ở workstream 5 nhé:

- Một đoạn ngắn (2–3 câu súc tích) trả lời trực tiếp câu hỏi thuyết trình ở đầu bài.
- Bảng kết quả thí nghiệm 6A (`comparison.md`) kèm theo 2–3 nhận xét quan trọng nhất giúp người đọc hiểu ý nghĩa của các số liệu trong bảng.
- Ảnh chụp màn hình minh chứng: kết quả `docker history` cho thấy lệnh `rm` nằm sau bước tạo file, cùng ảnh chụp một secret mà bạn vừa khôi phục được từ dữ liệu gốc của layer.
- Số liệu so sánh kích thước của hai image và số lượng gói trong từng SBOM, kèm theo kết quả đối chiếu trước/sau (`before/after recon`) nếu bạn đã hoàn thành Thử thách 1.
