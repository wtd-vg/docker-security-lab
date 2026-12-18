# Workstream 1 — Images

> **Câu hỏi của bạn trên sân khấu:** *"Vì sao một image vừa build xong lại có thể làm lộ secret và dính hàng nghìn CVE — mà các công cụ scanner có thực sự đồng ý với nhau không?"*

Chủ mảng: ____________  ·  Lab: `docker-sec-lab/vuln-web` vs `docker-sec-lab/hardened-web`  ·  Thí nghiệm bạn sở hữu: **6A (scanner bất đồng)**

Nếu đây là lần đầu bạn làm quen với bảo mật Docker, cứ thật bình tĩnh nhé — bài hướng dẫn này được viết để đi cùng bạn từng bước một. Bí quyết để học nhanh và nhớ lâu ở đây rất đơn giản: trước mỗi lệnh quan trọng, bạn hãy dừng lại vài giây để **tự đoán kết quả**, rồi mới gõ lệnh chạy thật và khám phá cơ chế bên dưới. Đừng ngại đoán sai! Khoảnh khắc bạn bất ngờ vì kết quả khác với suy nghĩ ban đầu rồi hiểu ra lý do thật sự chính là lúc kiến thức biến thành của bạn. Nhớ tự tay làm trọn vẹn phần B và tự trả lời phần C trước khi kéo xuống mở **D. Đáp án tham khảo** nhé.

---

## A. Kiến thức nền tảng (hiểu bản chất để tự tin giải thích không cần nhìn giấy)

Nhiều người mới dùng Docker hay hình dung một image giống như một ổ đĩa ảo nguyên khối — tạo file rồi xóa đi là sạch. Thực tế hoàn toàn trái ngược, và hàng loạt tai nạn lộ mật khẩu ngoài đời thực đều bắt nguồn từ sự hiểu lầm này.

Hãy tưởng tượng một Docker image giống như **một xấp giấy kính trong suốt chỉ-đọc (`read-only layer`) xếp chồng lên nhau**. Mỗi khi bạn viết một lệnh làm thay đổi filesystem trong `Dockerfile` (chẳng hạn `RUN`, `COPY`, hay `ADD`), Docker sẽ đặt thêm một tờ giấy kính mới lên trên chồng cũ. Đến khi container thực sự chạy lên, Docker chỉ phủ thêm đúng một lớp mỏng ghi-được (`writable`) lên trên cùng để làm giấy nháp tạm thời.

Từ cấu trúc này sinh ra một hệ quả chí tử: **mỗi layer bên dưới là lịch sử bất biến**. Giả sử ở tờ giấy kính số 2, bạn lỡ viết mật khẩu bằng bút không xóa được. Sang tờ số 4, bạn nhận ra và lấy một miếng băng keo đục dán đè lên đúng chỗ đó. Nếu nhìn từ trên thẳng xuống (tức là nhìn vào filesystem cuối cùng khi container đang chạy), bạn thấy mật khẩu đã biến mất. Nhưng bất kỳ ai cầm cả xấp giấy kính (tức là tải được image về) chỉ cần nhấc tờ số 4 ra là đọc rõ mồn một chữ trên tờ số 2. Lệnh `rm` trong `Dockerfile` chính là miếng băng keo đó: nó chỉ **giấu** file khỏi bề mặt cuối cùng, chứ **không hề xóa** file khỏi image.

Khi phân tích một image, bạn sẽ thấy secret thường rò rỉ qua hai con đường rất khác nhau — và đáng sợ là **cả hai đều không cần khởi chạy container**:

Con đường thứ nhất là **lộ qua metadata**. Khi người viết đặt mật khẩu vào `ENV`, `ARG`, `LABEL`, hoặc gõ thẳng vào nội dung câu lệnh `RUN`, nó giống như in mật khẩu ngay lên nhãn dán ngoài vỏ hộp. Ai có image chỉ cần gõ `docker history` hoặc `docker inspect` là đọc được toàn bộ mà chưa tốn một giây nào chạy container. Con đường thứ hai là **lộ qua filesystem**, tức là file nhạy cảm đã được ghi ra đĩa ở layer trước rồi mới bị "xóa" ở layer sau. Kẻ tấn công chỉ cần xuất image thành gói nén (`tarball`) bằng `docker save`, bung các layer bên trong ra là khôi phục được nguyên bản.

Chưa dừng lại ở chuyện lộ secret, cách chọn nền tảng ban đầu còn quyết định việc image của bạn gánh bao nhiêu lỗ hổng đã biết (**CVE**). Khi bạn dùng một base image đồ sộ và cũ kỹ (ví dụ `python:3.9-bullseye`), chuyện đó giống như bạn chỉ cần một con dao gọt trái cây nhưng lại bê nguyên cả một nhà kho dụng cụ cũ về nhà. Base image và các thư viện phụ thuộc lôi theo hàng trăm gói của hệ điều hành và ngôn ngữ lập trình mà ứng dụng của bạn chẳng bao giờ đụng tới — và mỗi gói thừa đó là một ổ CVE tiềm tàng.

Để kiểm soát xem bên trong "nhà kho" ấy thực sự chứa những gì, người ta dùng **SBOM (Software Bill of Materials)** — một bản danh mục thành phần máy-đọc-được liệt kê mọi gói có trong image (ở lab này ta dùng công cụ Syft để tạo). Quy luật rất tự nhiên: càng ít gói thì `attack surface` (bề mặt tấn công) càng hẹp, và số CVE phải đau đầu theo dõi càng giảm.

Thế nhưng, khi bắt tay vào quét CVE bằng các công cụ phổ biến như Trivy, Grype hay Docker Scout, bạn sẽ gặp một cú sốc thú vị: **các scanner không hề đồng ý với nhau**. Hãy hình dung ba bác sĩ cùng khám một bệnh nhân nhưng mỗi người lại tra một cuốn cẩm nang y khoa riêng: các công cụ này dùng *cơ sở dữ liệu lỗ hổng khác nhau*, *luật so khớp phiên bản khác nhau*, và *nguồn chấm mức độ nghiêm trọng (`severity`) khác nhau*. Vì thế, đưa cùng một image vào lại cho ra những con số rất khác biệt. Nếu nhắm mắt tin tuyệt đối vào một scanner duy nhất, ta rất dễ bị ru ngủ bởi cảm giác an toàn giả tạo. **Đo lường sự bất đồng đó bằng số liệu thực tế chính là thí nghiệm 6A mà bạn làm chủ.**

Vậy hướng khắc phục căn cơ là gì? Đó là chuyển sang các **image tối giản hoặc `distroless`** — những base image đã lược bỏ hoàn toàn `shell`, bỏ luôn trình quản lý gói, chỉ giữ lại đúng phần `runtime` vừa đủ để chạy ứng dụng. Cách làm này vừa cắt giảm hàng loạt CVE thừa, vừa tước sạch đồ nghề mà kẻ tấn công cần dùng nếu chẳng may chui được vào bên trong container (đồng đội của bạn ở workstream 2 và 4 sẽ chứng minh rõ sức mạnh này).

Trước khi gõ bất kỳ lệnh nào trên máy, bạn hãy mở hai file `lab/images/vuln/Dockerfile` và `lab/images/hardened/Dockerfile` trong repo ra đọc song song nhé. Hãy thử tự mình chỉ ra những thói quen xấu (`anti-pattern`) ở file đầu tiên và cách người ta khắc phục ở file thứ hai — nhìn ra được trên code trước sẽ giúp bạn thấy mọi bước thực hành dưới đây sáng tỏ hơn rất nhiều.

---

## B. Tự tay thực hành (chạy trên VM lab)

> Trước khi bắt đầu, bạn hãy kiểm tra bằng lệnh `./lab/provision/setup.sh --status` để chắc chắn cả 2 image đều báo `OK`, sau đó di chuyển vào thư mục gốc của dự án: `cd ~/Final_pentest`.

### Bước 1 — Chạy thử kịch bản trinh sát để làm nóng

Trước khi tự tay mổ xẻ từng chi tiết, hãy đóng vai một pentester vừa vớ được chiếc image mục tiêu và chạy thử script trinh sát tự động xem bức tranh toàn cảnh lộ ra những gì:

```bash
bash attacks/01-image-recon/recon.sh docker-sec-lab/vuln-web:latest | tee /tmp/recon.txt
```

Khi lệnh chạy xong, bạn hãy thong thả đọc kết quả trên màn hình (hoặc mở lại `/tmp/recon.txt`). Bạn sẽ thấy bức chân dung của chiếc image bị lột tả qua 4 phần rõ rệt: lịch sử các bước tạo image từ `docker history`, danh sách biến môi trường rút từ `docker inspect`, những file nhạy cảm tưởng đã xóa nhưng vẫn bị khôi phục lại, và bảng thống kê CVE do Trivy quét. Hãy chú ý kỹ một chi tiết rất đắt ở phần lịch sử: dòng lệnh `RUN ... rm -rf /root/.aws /root/.ssh` nằm ở phía **trên** (nghĩa là được thực thi ở layer *sau*) dòng lệnh tạo ra các thư mục đó. Người viết `Dockerfile` rõ ràng đã cẩn thận xóa dấu vết trước khi hoàn tất, vậy mà ngay bên dưới, toàn bộ secret vẫn bị in ra không sót chữ nào!

### Bước 2 — Tự tay mổ xẻ các layer (bước cốt lõi — đừng chỉ tin vào script)

Chạy script có sẵn thấy ra kết quả thì nhanh thật, nhưng muốn thực sự làm chủ kiến thức để đứng trên sân khấu ai hỏi gì cũng giải thích được, bạn cần tự tay bóc tách image bằng những lệnh nền tảng nhất.

Khoan gõ lệnh vội nhé. Hãy dừng lại vài giây, lấy giấy nháp ghi nhanh câu dự đoán của riêng bạn: nếu `Dockerfile` tạo file `/root/.aws/credentials` ở một layer rồi sang layer sau dùng `rm` xóa đi, thì khi ta xuất image ra gói nén bằng `docker save` rồi bung `tarball` đó ra, file kia **vẫn còn nằm đó** hay **đã mất hẳn**? Tại sao bạn nghĩ vậy? Và thử đoán thêm một điều nữa: việc `docker inspect` đọc được biến môi trường chứa secret mà **không hề chạy container** chứng tỏ dữ liệu ấy đang nằm ở đâu, nếu không phải trong một filesystem đang hoạt động?

Giờ thì chạy từng lệnh dưới đây và đối chiếu với dự đoán của bạn xem sao:

```bash
# 2a. Lịch sử layer + câu lệnh:
docker history --no-trunc docker-sec-lab/vuln-web:latest | less   # q để thoát

# 2b. Đọc secret thẳng từ metadata, KHÔNG chạy container:
docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' docker-sec-lab/vuln-web:latest

# 2c. Khôi phục file "đã xóa" từ layer thô:
mkdir -p /tmp/img && docker save docker-sec-lab/vuln-web:latest -o /tmp/img/i.tar
cd /tmp/img && tar xf i.tar
for l in blobs/sha256/*; do tar -tf "$l" 2>/dev/null | grep -q 'aws/credentials' && echo "secret ở layer: $l"; done
cd ~/Final_pentest
```

Bạn thấy đấy: lệnh `2b` in thẳng cặp key AWS cùng mật khẩu database ra màn hình dù chẳng có container nào chạy cả. Còn vòng lặp ở `2c` chỉ đích danh cho bạn thấy một layer bên trong `blobs/sha256/*` **vẫn đang ôm nguyên** file `aws/credentials` bất chấp lệnh `rm` ở bước sau.

Tại sao bên dưới hậu trường mọi thứ lại vận hành như vậy? Đây là cơ chế quan trọng nhất của bài học hôm nay:

Theo chuẩn **OCI**, một container image thực chất gồm một tệp danh mục (`manifest`) trỏ tới nhiều khối dữ liệu gọi là **layer blob**. Mỗi layer như thế là một bản **tar diff** — tức là gói nén chỉ lưu lại *những điểm thay đổi* so với layer nằm ngay dưới nó. Khi bạn gọi `rm` xóa một file ở layer sau, Docker **không bao giờ** quay xuống sửa lại layer cũ, bởi các layer là bất biến và được định danh chặt chẽ bằng mã băm (`hash`) nội dung của chính chúng. Thay vì xóa thật, Docker chỉ ghi vào layer mới một **whiteout file** (có tên dạng `.wh.credentials`) — đóng vai trò như một tấm biển báo nhắc hệ thống *"khi nào gộp chung các layer lại thành filesystem cho container thì nhớ ẩn file này đi"*. Còn bản thân file gốc thì **vẫn nằm y nguyên** trong blob cũ. Khi bạn bung trực tiếp từng blob bằng `tar`, bạn đã đi vòng qua lớp hợp nhất đó và nhìn thẳng vào kho lưu trữ thô — thế là file gốc hiện nguyên hình.

Còn lý do `docker history` và `docker inspect` đọc được thông tin ngay lập tức là vì chúng truy xuất thẳng vào tệp **config JSON** của image (nơi lưu trữ `env`, `cmd`, và câu lệnh sinh ra từng layer). Tệp cấu hình này gắn liền với `manifest` và nằm **tách rời hoàn toàn** khỏi các layer filesystem. Do đó, một khi bạn đã gán secret vào `ENV`, nó nằm phơi bày ngay trong hồ sơ cấu hình của image mà chẳng cần đến một file nào trên ổ đĩa hay một tiến trình container nào đang chạy.

Nắm rõ cơ chế rồi, giờ bạn hãy mở file `attacks/01-image-recon/recon.sh` lên xem code thực tế viết gì. Hãy tìm tới đoạn xử lý `"Filesystem leak"`, nơi script gọi `docker save` rồi lần lượt duyệt qua các blob layer. Thử đọc hiểu xem vì sao tác giả lại lọc theo hai mẫu đường dẫn `root/.aws/*` và `root/.ssh/*`? Và bạn có nhìn ra dòng lệnh nào dùng để in bằng chứng xác nhận file vừa khôi phục thật sự chứa secret không (hãy để ý chỗ gọi `sed -n '1,6p'`)?

Để chắc chắn mình đã làm chủ thao tác, hãy thử đổi một chi tiết nhỏ trong câu lệnh `2c` vừa rồi: thay cụm `grep 'aws/credentials'` bằng `grep 'id_rsa'`. Trước khi nhấn Enter, hãy đoán xem chiếc SSH key này (vốn cũng bị xóa trong cùng dòng `rm` kia) có khôi phục được y hệt như AWS key không? Chạy thử rồi tự kiểm chứng nhé. Sau đó, hãy thử đổi tiếp thành `grep 'passwd'` — bạn sẽ thấy `/etc/passwd` xuất hiện ở nhiều layer khác nhau. Thử suy luận xem điều gì trong quá trình cài đặt image đã khiến file hệ thống này bị ghi lại ở nhiều layer như vậy?

Trước khi bước tiếp, hãy thử quay sang đồng đội (hoặc tự diễn đạt thành lời) trong đúng 3 câu ngắn gọn: *layer là gì*, *"whiteout" làm nhiệm vụ gì mà không xóa thật được secret*, và *vì sao `docker inspect` lại lấy được biến môi trường mà không cần chạy container*. Nếu giải thích trôi chảy không vấp, bạn đã nắm rất chắc phần này rồi đấy; còn nếu hơi khựng ở đâu thì cứ đọc chậm lại đoạn cơ chế OCI vừa rồi một lượt nhé.

### Bước 3 — Đặt kích thước và số lượng gói lên bàn cân

Bây giờ chúng ta chuyển sang vế thứ hai: tại sao một ứng dụng web bé nhỏ lại có thể cõng trên lưng hàng đống lỗ hổng? Trước khi chạy 3 lệnh dưới đây để xem dung lượng image và nhờ Syft đếm số lượng gói phần mềm (SBOM), bạn hãy thử nhẩm đoán xem tỉ lệ chênh lệch giữa bản `vuln-web` và bản `hardened-web` sẽ lớn cỡ nào — gấp đôi, gấp năm, hay hơn thế nữa?

```bash
docker images | grep docker-sec-lab
syft docker-sec-lab/vuln-web:latest     -q | wc -l
syft docker-sec-lab/hardened-web:latest -q | wc -l
```

Nhìn vào hai con số thực tế trên màn hình mà xem! Bản image lỗi không chỉ phình to gấp nhiều lần về dung lượng mà còn kéo theo số lượng gói phần mềm áp đảo hoàn toàn, dù code ứng dụng bên trong không hề khác nhau.

### Bước 4 — Thí nghiệm 6A: Khi các scanner bất đồng quan điểm (điểm nhấn của bạn)

Trong thực tế, rất nhiều đội phát triển chỉ tích hợp một công cụ quét lỗ hổng vào pipeline rồi tin sái cổ vào con số nó báo ra. Ở bước trọng tâm này, bạn sẽ tự tay tạo ra bộ dữ liệu thực nghiệm để chứng minh rằng: ngay cả những scanner tên tuổi nhất cũng nhìn cùng một image bằng những cặp kính rất khác nhau.

Trước khi bấm chạy, hãy thử đoán trước xem: khi đem cùng một chiếc image "béo" ra cho Trivy và Grype quét, số lượng CVE mức Critical và High mà hai bên báo cáo sẽ **khá tương đồng** hay **lệch nhau rất xa**? Nếu có sự chênh lệch, bạn nghiêng về khả năng công cụ nào sẽ "gắt" hơn — và hãy tự hỏi thêm một câu quan trọng: báo nhiều lỗi hơn ("gắt hơn") có đồng nghĩa với việc quét "đúng hơn" không?

Giờ thì khởi chạy bộ script đo đạc và dựng bảng tổng hợp:

```bash
./defense/scanners/compare.sh                       # quét nhiều image bằng Trivy/Grype/Syft (+Scout)
python3 -I ./defense/scanners/parse_results.py       # dựng bảng
cat defense/scanners/results/comparison.md           # đọc bảng
```

Khi bảng kết quả hiện ra, bạn hãy quan sát số lượng CVE được phân nhóm theo mức độ C/H/M/L (Critical / High / Medium / Low) ứng với từng image, và đặc biệt dừng lại ở cột cuối cùng: **agreement %** (tỉ lệ đồng thuận).

Để giải thích rành mạch bảng số liệu này khi thuyết trình, bạn cần hiểu rõ cách tính và nguyên nhân sâu xa phía sau nó. Chỉ số **agreement %** được đo bằng phép chia: lấy *(số lượng CVE mà **cả** Trivy lẫn Grype đều cùng xếp vào nhóm Critical/High)* chia cho *(tổng số CVE mà **ít nhất một trong hai** công cụ gắn nhãn Critical/High)*. Sở dĩ hai công cụ uy tín lại cho ra tỉ lệ trùng khớp thấp đến bất ngờ là vì ba khác biệt cốt lõi bên dưới:

Thứ nhất là **cơ sở dữ liệu (CSDL) lỗ hổng khác nguồn**: Trivy tự tổng hợp database riêng từ nhiều kênh khuyến cáo (`advisory` từ NVD, GitHub, nhà phát hành hệ điều hành…), trong khi Grype sử dụng database của Anchore — dẫn tới chuyện có mã CVE đã nằm trong kho của bên này nhưng lại chưa xuất hiện ở kho bên kia. Thứ hai là **luật so khớp phiên bản khác nhau**: đứng trước cùng một tên gói và chuỗi `version`, hai bộ máy phân tích có thể bất đồng trong việc xác định xem bản cài đặt đó có thực sự rơi vào dải phiên bản bị ảnh hưởng hay không. Thứ ba là **nguồn tham chiếu mức độ nghiêm trọng (`severity`) khác nhau**: một bên có thể lấy mức đánh giá từ chính nhà phát hành OS, còn bên kia lấy điểm chuẩn từ NVD — thành ra cùng một mã CVE nhưng công cụ này phán `High` (lọt vào thống kê C/H), còn công cụ kia chỉ chấm `Medium` (nằm ngoài tập C/H).

Sau khi hiểu lý thuyết, bạn hãy mở mã nguồn của bộ thí nghiệm ra kiểm chứng tính khách quan. Hãy đọc file `defense/scanners/compare.sh` để xác nhận xem **mỗi scanner có thực sự được gọi dưới cùng một điều kiện công bằng** (cùng bộ lọc `severity`, cùng đối tượng image) hay không — bởi trong nghiên cứu thực nghiệm, nếu điều kiện đầu vào không đồng nhất thì phép so sánh sẽ mất giá trị. Tiếp đó, hãy mở file `parse_results.py` và tìm xem công thức tính `agreement` nằm chính xác ở hàm nào.

Bây giờ, hãy thử thay đổi góc nhìn sang riêng chiếc image nhỏ gọn `hardened-web` (hoặc chạy quét tập trung vào nó). Hãy đoán thử trước khi đối chiếu số liệu: trên một chiếc image tối giản như vậy, tỉ lệ `agreement %` giữa hai công cụ sẽ **cao hơn** hay **thấp hơn** so với chiếc image béo? Sau khi xem kết quả, hãy thử lý giải xem vì sao khi rút gọn image lại làm cho hai công cụ dễ "đồng lòng" với nhau hơn.

Cuối cùng, hãy tự kiểm tra xem mình đã sẵn sàng lên sân khấu chưa bằng cách tóm tắt cho đồng đội trong 3 câu: *chỉ số `agreement %` thực chất đo cái gì*, *nêu ít nhất hai lý do kỹ thuật khiến hai tool báo lệch nhau*, và *nếu hệ thống CI/CD của nhóm chỉ đủ nguồn lực chạy đúng 1 scanner thì chúng ta giảm thiểu điểm mù bằng cách nào*.

---

## ⚠️ Bẫy thường gặp

- **"Mình gõ `rm` ở dòng dưới là xóa sạch rồi mà!"** — Không hề nhé. Như bạn vừa tận mắt chứng kiến, `rm` ở layer sau chỉ đắp thêm một dấu `whiteout` để ẩn file đi, còn dữ liệu gốc vẫn nằm nguyên ở layer trước. Tuyệt đối đừng bao giờ dùng `rm` để "chữa cháy" hay dọn dẹp secret trong `Dockerfile`.
- **Coi con số `agreement %` là hằng số tuyệt đối** — Số lượng CVE luôn biến động theo từng ngày cập nhật database của các hãng bảo mật. Vì vậy, hãy luôn ghi nhận lại phiên bản công cụ và thời điểm quét (lưu tại `results/manifest.txt`). Điều có giá trị bền vững để bạn lập luận không phải là con số lẻ từng đơn vị, mà là *hình dạng quy luật* (image béo luôn nhiều lỗi hơn hẳn image nhỏ, và độ lệch trên image béo luôn rất đáng kể).
- **Đánh đồng "số lỗi HIGH càng to nghĩa là công cụ càng xịn"** — Chưa chắc đâu! Báo nhiều cảnh báo hơn đôi khi chỉ là sinh ra nhiều nhiễu (`false positive`) hơn. Một công cụ quét tốt là công cụ báo đúng bản chất và ít bỏ lọt lỗ hổng thật, chứ không phải công cụ la làng to nhất.
- **Quét image local mà quên để ý chuyện đăng nhập hay cờ `--no-progress` / chế độ offline** — Điển hình là Docker Scout *đòi hỏi bạn phải `docker login`* mới chịu làm việc. Nếu thiếu bước xác thực khiến công cụ trả về rỗng, người mới chạy script tự động rất dễ hiểu nhầm tai hại rằng "image này sạch bóng không có lỗi nào".
- **Tuyên bố "`Distroless` = `zero-CVE`"** — Đây là cái bẫy ngôn từ rất dễ bị bắt lỗi khi bảo vệ đồ án. Ngay cả image `distroless` vẫn phải chứa các thư viện nền tảng tối thiểu, và những thư viện đó vẫn có CVE như thường. Hãy luôn diễn đạt chuẩn xác là *"giảm mạnh số lượng CVE"*, đừng bao giờ nói *"hết sạch hoàn toàn"*.

---

## C. Câu hỏi suy ngẫm (tự viết bằng lời của bạn — ghép lại sẽ thành sườn báo cáo)

Bạn hãy thử tự trả lời 6 câu hỏi dưới đây bằng giọng văn hiểu bài của chính mình nhé. Khi viết xong, bạn sẽ thấy mình đã có sẵn những đoạn phân tích sắc sảo nhất để đưa thẳng vào phần report của nhóm:

1. Vì sao lệnh `rm` trong `Dockerfile` *không thể* xóa được secret đã trót ghi ở layer trước? Vậy nếu cần dùng thông tin nhạy cảm trong quá trình đóng gói hoặc vận hành, cách làm **đúng chuẩn** là gì? *(Hãy liên hệ tới `multi-stage` build, cơ chế `--mount=type=secret` lúc build, và việc cấp phát qua secret manager ở thời điểm `runtime`.)*
2. Đứng ở góc độ kẻ tấn công, giữa **lộ metadata** và **lộ filesystem** thì kịch bản nào nguy hiểm / dễ khai thác hơn — và vì sao điểm chung đáng sợ của *cả hai* là đều không cần khởi chạy container?
3. Chiếc image béo và chiếc image tối giản thực chất chạy **cùng một đoạn code app** y hệt nhau. Tại sao tổng số CVE lại chênh lệch một trời một vực như thế? Từ đó bạn suy ra *phần lớn CVE của một container image thực chất nằm ở đâu*?
4. Hãy chọn thử 1 gói phần mềm đang dính CVE trong bản image lỗi: gói đó là thư viện mà *code app* trực tiếp sử dụng, hay là thứ mà *base image* tự động kéo theo? Quan sát này gợi ra bài học gì cho chiến lược vá lỗi?
5. Vì sao Trivy và Grype lại lệch nhau dữ dội trên chiếc image béo, nhưng lại đồng thuận cao hơn hẳn khi quét chiếc image nhỏ?
6. Trong bài lab vừa chạy, Docker Scout không trả về dữ liệu quét: nguyên nhân là gì? Theo bạn, việc một công cụ bảo mật *"bắt buộc phải có tài khoản online mới chạy được"* có phải là một rủi ro vận hành đáng ghi chú lại cho doanh nghiệp không?

---

## 🎯 Thử thách tự-giải (không có lời giải sẵn — chỉ gợi ý)

**Thử thách 1 — Tự tay bịt lỗ hổng lộ secret (thực hành hands-on).**
Bạn hãy sao chép `lab/images/vuln/Dockerfile` ra một bản riêng rồi chỉnh sửa lại sao cho sau khi build thành image mới, đem `recon.sh` ra quét thử sẽ **không còn khôi phục được bất kỳ secret nào** — sạch sẽ ở cả phần metadata lẫn filesystem — trong khi ứng dụng web vẫn khởi chạy bình thường.
- *Gợi ý:* nguyên tắc cốt lõi là secret dùng lúc build (`build-time`) tuyệt đối không bao giờ được nằm lại trong bất kỳ layer nào, còn secret dùng lúc chạy (`runtime`) không được khai báo cứng trong `ENV`. Hãy tìm hiểu cách kết hợp `multi-stage` cùng cú pháp `RUN --mount=type=secret` (cần bật BuildKit).
- *Tự kiểm đúng/sai:* chạy lại `recon.sh` trên chiếc image mới của bạn → cả 3 phần báo cáo rò rỉ đều phải trống trơn, và kiểm tra `docker history` cũng không còn dấu vết nào của secret.

**Thử thách 2 — Truy nguyên sự bất đồng giữa hai scanner (điều tra chuyên sâu).**
Từ bảng kết quả của thí nghiệm 6A, bạn hãy chọn ra **5 mã CVE** mà Trivy gắn nhãn `HIGH` nhưng Grype lại **không** báo ở mức đó (hoặc chọn theo chiều ngược lại). Với từng mã CVE, hãy điều tra đến tận gốc xem *vì sao hai bên lại bất đồng*: do công cụ kia hoàn toàn không có mã CVE đó trong CSDL? Có ghi nhận nhưng chấm mức `severity` khác? Hay do hai bên bất đồng về khoảng `version` bị ảnh hưởng?
- *Gợi ý:* hãy xuất báo cáo chi tiết ra định dạng JSON bằng `trivy image --format json` và `grype -o json`, lọc theo từng mã CVE-ID để đặt trường `severity` cũng như tên gói + `version` cạnh nhau. Sau đó tra cứu mã CVE ấy trên NVD cùng trang `advisory` của nhà phát hành OS để đối chiếu.
- *Tự kiểm:* bạn xếp loại chính xác được cả 5 mã CVE vào đúng 1 trong 3 nhóm nguyên nhân cơ chế đã tìm hiểu ở Bước 4.

---

## D. Đáp án tham khảo (mở sau khi đã làm B & C)

*Số liệu đo chuẩn trên VM lab với bộ công cụ: Docker 29.10.2, Trivy 0.77.0, Grype 0.124.0, Syft 1.58.0.*

- **Rò rỉ qua layer / secret — đã xác nhận thực tế.** Kết quả `docker history` chỉ rõ dòng `RUN /bin/sh -c rm -rf /root/.aws /root/.ssh` nằm ở layer **sau** layer đã tạo ra chúng. Bất chấp lệnh `rm` đó:
  - **Lộ qua metadata (env):** thu được trọn bộ `DB_PASSWORD=S3cr3t-Lab-DB-Pass!`, `INTERNAL_API_TOKEN=lab-tok-7f3a9c2e4b`, `AWS_ACCESS_KEY_ID=AKIAIOSFODNN7EXAMPLE`, và `AWS_SECRET_ACCESS_KEY=wJalr…EXAMPLEKEY`.
  - **Lộ qua filesystem (khôi phục lại sau khi đã `rm`):** lấy lại nguyên vẹn `/root/.aws/credentials` (chứa lại cặp key AWS) và `/root/.ssh/id_rsa` (SSH private key giả lập trong lab). Cả hai file đều được trích xuất trực tiếp từ tarball của layer cũ.

- **Tương phản kích thước & số lượng gói:** bản lỗi `vuln-web` nặng khoảng **1.38 GB** so với bản tối ưu `hardened-web` chỉ vỏn vẹn **87.6 MB** (nhỏ gọn hơn ~**16×**). Kiểm kê SBOM cho thấy sự chênh lệch tương ứng: **449** gói ở bản `vuln` so với chỉ **41** gói ở bản `hardened` (ít hơn ~**11×**).

- **Thí nghiệm 6A — mức độ bất đồng giữa các scanner theo từng loại image** (C/H = Critical/High):

  | Image | Trivy C/H | Grype C/H | Trivy∩Grype (C+H) |
  |---|---|---|---:|
  | `vuln-web` (base python:3.9-bullseye) | **38 / 1550** | **46 / 259** | **13%** |
  | `python:3.9-bullseye` (chỉ base) | 38 / 1547 | 46 / 256 | 13% |
  | `python:3.11-slim-bookworm` | 2 / 34 | 4 / 42 | 32% |
  | `gcr.io/distroless/python3-debian12` | 2 / 51 | 5 / 73 | 42% |
  | `hardened-web` (base distroless) | 2 / 51 | 5 / 73 | 42% |

  **Cách đọc bảng số liệu này để ghi điểm:**
  1. **Việc chọn base image gần như quyết định tất cả:** chỉ cần chuyển nền tảng từ `bullseye` sang nhánh `slim` hoặc `distroless` đã kéo số lỗi CRITICAL từ ~38 tụt thẳng xuống còn ~2.
  2. **Hai scanner chỉ đồng thuận ~13% ở nhóm lỗi C+H trên chiếc image béo:** bạn có thể thấy Trivy báo số lỗi HIGH vượt trội hoàn toàn (1550 vs 259), trong khi Grype lại báo số lỗi CRITICAL nhỉnh hơn (46 vs 38). Điều này chứng minh sự khác biệt đến từ nguồn CSDL và thuật toán so khớp, chứ không hề có chuyện một công cụ luôn "gắt" đều hơn công cụ kia ở mọi mức độ.
  3. **`Distroless` không có nghĩa là zero-CVE:** ngay trên nền `distroless`, các thư viện nền tảng vẫn còn tồn tại ~2 lỗi Critical và ~51 lỗi High (theo Trivy). Vì vậy, khi trình bày hãy khẳng định đây là giải pháp *"giảm mạnh bề mặt lỗ hổng"*, không nói *"sạch bóng hoàn toàn"*.

- **Trường hợp Docker Scout = N/A.** Công cụ này từ chối quét local nếu người dùng chưa thực hiện `docker login`. Bạn chỉ cần ghi chú gọn 1 dòng rất thực tế vào báo cáo: một scanner phụ thuộc vào tài khoản và dịch vụ đám mây online sẽ mang hồ sơ tin cậy (`trust profile`) cũng như tính sẵn sàng (`availability`) rất khác so với những công cụ chạy offline độc lập hoàn toàn như Trivy hay Grype.

> ⚠️ **Lưu ý trung thực khoa học:** Các con số cụ thể chắc chắn sẽ dịch chuyển nhẹ theo thời điểm database của từng scanner được cập nhật. Tuy nhiên, *quy luật cốt lõi* (image béo ≫ image nhỏ; Trivy và Grype có độ trùng khớp rất thấp trên image béo) thì luôn bền vững. Nếu lúc bạn chạy ra số lệch nhiều so với bảng trên, cứ yên tâm ghi rõ phiên bản công cụ cùng ngày quét (lấy trong `defense/scanners/results/manifest.txt`) và giải thích minh bạch trong báo cáo là hoàn toàn chuẩn mực.

---

## E. Mở rộng nâng cao (tùy chọn để ăn điểm cộng)

Nếu hoàn thành sớm và muốn phần trình bày của mình có thêm chiều sâu ấn tượng, bạn có thể thử thêm vài hướng nhỏ sau:

- Chạy công cụ `dive docker-sec-lab/vuln-web:latest` để quan sát trực quan cấu trúc từng layer — thử truy tìm xem layer nào gây lãng phí nặng nhất và định lượng chính xác dung lượng bị phung phí.
- Tạo một tài khoản Docker Hub miễn phí (chỉ dùng tạm cho lab rồi bỏ) để đăng nhập và mở khóa Docker Scout, từ đó nâng cấp bảng thí nghiệm 6A thành cuộc so găng giữa 3 scanner. Thử xem kết quả của Scout nghiêng về phía Trivy hay hợp ý với Grype hơn?
- Thử ký số chiếc image `hardened` bằng `cosign`, đồng thời giải thích rõ một nguyên lý bảo mật chuỗi cung ứng rất hay bị nhầm: xác thực nguồn gốc (`provenance` — chứng minh được ai đã build image và nó không bị đánh tráo) là câu chuyện hoàn toàn khác với việc image đó không chứa lỗ hổng (`vulnerability-free`).

---

## F. Gói ghém bàn giao cho đồng đội viết report & slide (Workstream 5)

Trước khi khép lại mảng công việc của mình, bạn hãy đóng gói gọn gàng những tư liệu sau gửi sang cho bạn phụ trách tổng hợp ở workstream 5 nhé:

- Đoạn đúc kết ngắn gọn (2–3 câu thật súc tích) trả lời thẳng vào câu hỏi sân khấu ở đầu bài.
- Bảng kết quả thí nghiệm 6A (`comparison.md`) kèm theo 2–3 luận điểm "cách đọc bảng" sắc bén nhất.
- Ảnh chụp màn hình minh chứng: dòng `docker history` phơi bày lệnh `rm` nằm sau bước tạo file, cùng ảnh chụp một secret thực tế vừa được khôi phục từ layer thô.
- Cặp số liệu tương phản ấn tượng về kích thước image và số lượng gói trong SBOM; kèm theo kết quả đối chiếu trước/sau (`before/after recon`) nếu bạn đã chinh phục thành công Thử thách 1.
