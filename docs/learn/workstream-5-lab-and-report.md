# Workstream 5 — Lab, Tích hợp & Tự viết report

> **Câu hỏi của bạn trên sân khấu:** *"Ai cũng dựng lại được lab từ code chứ, và làm sao biến finding của 5 người thành 1 report + 1 bài nói mạch lạc — bằng lời của tụi mình?"*

Chủ mảng: ____________  ·  Bạn sở hữu: **tính tái lập**, **tích hợp**, và **dẫn dắt report + slide** (do *nhóm tự viết*, bằng **tiếng Anh**)

Nếu mới nhìn qua phân công, có thể bạn sẽ hơi chạnh lòng: bốn bạn kia người thì bắn RCE, người thì leo quyền qua `debugfs`, người thì bật Falco bắt hành vi nghe rất "ngầu", còn mình lại ôm phần dựng lab và ghép report?

Đừng lo — thực ra bạn đang nắm **xương sống** của cả đồ án. Bốn mảng kia dù hay đến mấy mà đem lên máy khác chạy không ra, hoặc mỗi người viết một kiểu rời rạc như bốn bài tập nhỏ ghép vội, thì hội đồng chấm sẽ chỉ thấy một mớ thủ thuật lẻ tẻ. Chính bạn là người biến toàn bộ công sức của nhóm thành một công trình nghiên cứu đàng hoàng: ai dựng lại cũng ra đúng kết quả, và mọi con số đều kể chung một câu chuyện thuyết phục.

Mảng này ít "lệnh tấn công" hơn nhưng lại rèn tư duy làm nghề rất sát thực tế. Ở từng bước dưới đây, mình sẽ không gõ lệnh một cách máy móc: bạn hãy dừng lại đoán xem chỗ nào dễ vấp, tự tay chạy trên máy sạch để kiểm chứng, mở script ra xem bên trong làm gì, và tập giải thích lại thật gãy gọn cho đồng đội. Bạn hoàn toàn làm chủ được phần này — mình đi từng chút một nhé.

---

## A. Bức tranh lớn bạn cần nắm vững (để tự tin giải thích cho cả nhóm)

### 1. Lab-as-code — vì sao câu "trên máy em vẫn chạy mà" không có giá trị?

Trong nghiên cứu bảo mật, một kết quả mà người khác không thể dựng lại được thì chưa được coi là bằng chứng — nó mới chỉ là lời kể miệng. Vì vậy, thay vì cài cắm thủ công rồi quên mất mình đã sửa file nào, toàn bộ môi trường của nhóm được gói gọn thành code và file cấu hình nằm ngay trong repo (`lab/`, `scripts/`, `attacks/`, `defense/`). Cách làm này gọi là **lab-as-code**.

Mục tiêu của bạn rất rõ ràng: biến lời hứa *"chỉ cần `git clone` → chạy đúng 1 script → có ngay bộ lab y hệt"* thành sự thật 100%.

### 2. Kho code nền đã có sẵn hết rồi — bạn không phải code lại từ số 0

Nếu bạn đang lo *"Trời, mình phải tự viết hết đống lab này sao?"* thì thở phào đi nhé. "Repo code nền" chính là repo `Final_pentest` bạn đang mở trước mặt. Mọi thứ đã được chuẩn bị đầy đủ, không ai trong nhóm phải viết lại hạ tầng từ đầu cả.

Hãy hình dung repo này như một phim trường đã dựng sẵn:
- `lab/images/` chứa 2 Dockerfile (một bản đầy lỗ hổng, một bản đã gia cố).
- `lab/compose/` chứa 2 stack tương ứng để bật môi trường lên.
- `lab/provision/setup.sh` lo toàn bộ khâu cài đặt công cụ và cấu hình Docker daemon.
- `attacks/` chứa trọn bộ script khai thác (PoC 01→04).
- `defense/` chứa các thí nghiệm đo đạc phòng thủ (6A/6B/6C + hardening).
- `scripts/run-chain.sh` là kịch bản tự động chạy xuyên suốt chuỗi tấn công từ đầu đến cuối.

Năm workstream của nhóm không phải 5 bài lab riêng lẻ, mà là **5 góc máy quay** cùng chĩa vào hệ thống duy nhất này.

### 3. Report là một bài lập luận trước tòa, không phải bãi đổ công cụ

Lỗi kinh điển của sinh viên khi viết báo cáo pentest là liệt kê như hóa đơn siêu thị: *"Em chạy tool A ra kết quả X, chạy tool B ra kết quả Y, gõ lệnh Z lấy được root."* Người đọc lướt hai trang là ngợp vì không thấy sợi dây liên kết.

Một bản report sắc sảo hoạt động giống như lời lập luận của luật sư: nó đưa ra **đúng một luận điểm xuyên suốt** — *"container thực chất chỉ là một process trên Linux; ba lớp cấu hình sai sẽ lần lượt gỡ bỏ các hàng rào cách ly, và tụi mình có thể vừa khai thác vừa phòng thủ từng lớp một cách đo đếm được"* — rồi dùng chính những bảng số liệu, log và bằng chứng nhóm tự chạy ra để bảo vệ luận điểm đó.

### 4. Gắn lab với sự cố có thật (2024–2026) và ranh giới đạo đức

Tại sao một bài lab chạy trên máy ảo lại đáng để người nghe quan tâm? Vì đúng những bức tường cách ly mà nhóm bạn mổ xẻ trong lab chính là nơi thế giới thực liên tục vỡ trận giai đoạn 2024–2026: từ lỗ hổng thoát container ở tầng runtime runc **"Leaky Vessels" CVE-2024-21626**, hàng loạt CVE của BuildKit, lỗi **AuthZ bypass Docker Engine CVE-2024-41110**, cho tới vụ backdoor chấn động **xz-utils CVE-2024-3094** (bài học xương máu về rủi ro supply-chain trong base image) và các advisory mới của 2025–2026. Hiện **`agy` đang nghiên cứu + trích nguồn** chi tiết cho các vụ việc này — việc của bạn là đón nhận những ghi chép đã có nguồn chuẩn xác để đan vào bức tranh chung. Tuyệt đối đừng tự suy diễn hay bịa chi tiết CVE mà không có trích dẫn.

Tương tự, nếu nhóm muốn thêm phần thống kê phơi nhiễm ngoài đời thực (**pillar D tùy chọn** — xem trên thế giới đang có bao nhiêu máy mở toang Docker API), hãy lấy con số từ **các báo cáo công khai của Shodan/Censys** kèm nguồn và ngày công bố rõ ràng. Nguyên tắc bất di bất dịch: **chỉ tra cứu báo cáo công khai, tuyệt đối không tự quét (scan) bất kỳ hệ thống nào trên Internet.**

### 5. Trung thực học thuật — đâu là giàn giáo, đâu là ngôi nhà của nhóm

Hãy coi bộ lab và loạt bài hướng dẫn này như chiếc giàn giáo giúp nhóm leo lên nhanh hơn và nhìn rõ bản chất vấn đề. Còn "ngôi nhà" nộp cho giảng viên — toàn bộ phần văn tiếng Anh trong report, lời phân tích, bộ slide và bài thuyết trình trên sân khấu — phải do chính 5 thành viên tự viết bằng lời của mình. Đừng quên trích dẫn minh bạch mọi nguồn tham khảo (kể cả bộ kit học tập này và việc sử dụng AI hỗ trợ) đúng theo quy định của môn học.

---

## B. Bắt tay vào làm từng bước (tái lập + tích hợp)

### Bước 1 — Dựng lại lab từ số 0 (phép thử thật sự)

Tại sao máy của đứa bạn đã chạy ngon lành rồi mà mình vẫn phải tốn công tạo một máy ảo mới tinh để cài lại từ đầu? Bởi vì người dựng môi trường lần đầu luôn vô tình để lại những "kiến thức ngầm" trên máy họ — một gói thư viện cài sẵn từ tuần trước, một biến môi trường gõ tay mà quên ghi vào script. Chỉ khi một người **chưa từng đụng vào lab**, ngồi trước một chiếc VM trắng tinh và chạy đúng 1 script mà mọi thứ vẫn lên chuẩn chỉ, lúc đó chữ "tái lập" mới thực sự có trọng lượng.

Khoan gõ lệnh vội. Bạn thử đoán trong đầu một câu thôi: nếu đem nguyên bộ code này thả vào một máy ảo Ubuntu 24.04 mới cứng, khâu nào dễ trục trặc nhất? Lệch version của tool tải từ mạng về, khác phiên bản Linux kernel, hay chuyện quyền của user với nhóm `docker` chưa kịp nhận?

Giờ thì chuẩn bị một VM Ubuntu 24.04 sạch (nhớ chụp một bản snapshot trắng ngay trước khi làm để lỡ sai còn quay lại trong vài giây), rồi chạy thử xem dự đoán của bạn có trúng không:

```bash
git clone https://github.com/wtd-vg/docker-security-lab.git Final_pentest && cd Final_pentest
./lab/provision/setup.sh
#   đăng xuất/đăng nhập lại 1 lần (nhóm docker), rồi:
./lab/provision/setup.sh --status      # phải thấy mọi tool + 2 image OK
```

Khi màn hình hiện kết quả của `--status`, bạn hãy soi thật kỹ từng dòng. Đích đến của chúng ta là mọi công cụ và cả 2 image đều báo `OK`. Nếu có bất kỳ mục nào không hiện `OK`, đừng nản — đó chính là "mỏ vàng" của bạn đấy! Bạn vừa bắt được một lỗi tái lập thực tế để sửa vào script hoặc ghi chú rõ vào tài liệu. Nhân lúc này, hãy ghi chép lại chính xác version của OS, Docker và kernel trên máy ảo bạn vừa dựng.

Đừng chỉ chạy script như một chiếc hộp đen: hãy mở file `lab/provision/setup.sh` lên đọc lướt qua một lượt. Bạn sẽ thấy cách nó cài từng tool, cấu hình daemon, và hiểu vì sao khi gắn thêm cờ `--status` thì script chỉ đi kiểm tra sức khỏe hệ thống chứ không cài đè lại từ đầu. Cuối cùng, hãy nhờ một bạn khác trong nhóm (người không viết hay sửa script này) tự làm lại y hệt trên máy bạn ấy — đó mới là bài kiểm tra độc lập chuẩn xác nhất.

### Bước 2 — Chạy trọn bộ để đúc kho bằng chứng gốc

Khi môi trường đã báo `OK` toàn bộ, bước tiếp theo là biến chiếc VM sạch này thành nơi sản xuất bằng chứng thống nhất cho cả nhóm. Tại sao không để 4 bạn kia tự chụp kết quả lẻ tẻ trên máy riêng rồi gửi qua? Vì khi gom từ nhiều máy khác nhau, rất dễ xảy ra cảnh phần đầu report ghi một phiên bản kernel, phần sau lại ra số CVE của ngày hôm khác. Chạy tập trung một lượt trên máy chuẩn giúp toàn bộ con số của cả 5 phần khớp nhau từng chi tiết.

Trước khi chạy, bạn hãy mở file `scripts/run-chain.sh` ra đọc xem nó gọi các PoC trong `attacks/` theo thứ tự nào, và thử hình dung sự khác biệt khi bạn đổi tham số đầu vào từ `vulnerable` sang `hardened`: ở bản `vulnerable`, chuỗi khai thác sẽ đi tuốt một mạch tới đâu, còn sang bản `hardened` thì nó sẽ bị chặn đứng ở những chốt nào?

Giờ hãy chạy lần lượt bộ lệnh sau để thu thập toàn bộ dữ liệu cho chuỗi tấn công chính lẫn các thí nghiệm 6A và 6B (riêng 6C thì phối hợp làm theo hướng dẫn ở `workstream-4` Bước 2 để lấy bảng Falco coverage):

```bash
./scripts/run-chain.sh vulnerable
./scripts/run-chain.sh hardened
./defense/scanners/compare.sh && python3 -I defense/scanners/parse_results.py   # 6A
./defense/hardening/escape-matrix.sh                                             # 6B
# 6C: theo workstream-4 Bước 2 để lấy Falco coverage
ls -R evidence/
```

Chạy xong, bạn hãy mở thư mục `evidence/` ra kiểm tra. Hãy gom tất cả các file `SUMMARY.md`, `comparison.md`, `matrix.md` cùng với log Falco về một mối gọn gàng, đồng thời mở thử hai kết quả `vulnerable` và `hardened` đặt cạnh nhau để tận mắt thấy hiệu quả trước/sau khi gia cố. Kho `evidence/` này chính là "nguyên liệu thô" chuẩn chỉnh nhất để bạn phát cho 4 chủ mảng kia đọc, phân tích và chú giải sâu hơn.

### Bước 3 — Kỷ luật snapshot để không bao giờ "toang" khi demo trực tiếp

Ai từng đi bảo vệ đồ án cũng biết định luật Murphy trên sân khấu: ở nhà chạy mười lần mượt cả mười, lên bục giảng gõ lệnh tự nhiên báo lỗi port bận hoặc container cũ còn kẹt! Bí quyết để nhóm bạn lên sân khấu với tâm thế hoàn toàn bình thản nằm ở **kỷ luật snapshot**.

Ngay *sau khi* Bước 1 và Bước 2 đã chạy trơn tru (và môi trường đang ở trạng thái sạch sẽ, sẵn sàng diễn), hãy tạo một snapshot cho VM và đặt tên là `lab-ready`. Từ giờ tới ngày bảo vệ, hãy tập dượt đúng quy trình bấm giờ như thi thật: roll-back về `lab-ready` → chạy `run-chain.sh vulnerable` → chạy `run-chain.sh hardened`.

Và dù mạng trường hay laptop của bạn có khỏe tới đâu, hãy luôn **quay sẵn 1 video dự phòng** ghi lại trọn vẹn màn chạy demo mượt mà nhất. Có chiếc phao cứu sinh đó trong túi, bạn sẽ tự tin hơn gấp bội khi đứng trước hội đồng.

Tới đây, hãy tạm dừng vài phút để tự kiểm tra xem mình đã thực sự nắm chắc mảng này chưa. Bạn thử nhắm mắt và giải thích thành lời (như đang nói chuyện với một đứa bạn cùng nhóm) ba câu hỏi cốt lõi sau:
- *Vì sao trong bảo mật, khả năng tái lập lại được coi là bằng chứng chứ không phải thủ tục phụ?*
- *Vì sao nhất định phải nhờ một người không dựng lab làm phép thử cài lại từ số 0?*
- *Nếu con số nhóm tự chạy ra hơi khác so với bản đáp án tham khảo, mình sẽ bình tĩnh giải thích dựa vào đâu?*

Nếu bạn trả lời trôi chảy cả ba câu này, bạn đã sẵn sàng lên sân khấu cho phần phương pháp luận rồi đấy!

### Bước 4 — Thu 4 bản bàn giao và khâu thành một bức tranh chung

Bây giờ bạn chuyển sang vai "tổng biên tập" của nhóm. Bạn không cần (và cũng không nên) ngồi tự viết thay phần chuyên môn của 4 bạn kia. Thay vào đó, hãy thu về **4 bản bàn giao** từ 4 chủ mảng.

Từ mỗi bạn, bạn cần nhận đủ: 2–3 câu trả lời đinh cho phần hỏi đáp sân khấu, bảng số liệu đã chạy thực tế, ảnh chụp màn hình tiêu biểu, và phần ghi chú "cách đọc" (giải thích con số đó có ý nghĩa gì về mặt cơ chế). Ở cuối mỗi file guide của 4 mảng kia đều có mục **"Bàn giao"** liệt kê sẵn danh sách từng món — bạn chỉ việc căn theo đúng danh sách đó để nghiệm thu cùng đồng đội.

> **Chia repo cho nhóm / nộp kèm:** repo đã đẩy lên GitHub private của nhóm (xem `README` mục "Lấy lab về máy mình"); mỗi bạn chỉ cần `git clone` về rồi tự dựng trên VM của riêng mình. *(Nếu cần commit/đẩy bản mới, nhờ Claude làm gọn — mặc định không tự push.)*

---

## ⚠️ Bẫy thường gặp

- **Số liệu "trên trời rơi xuống", không truy ngược được về file gốc:** Mọi con số xuất hiện trong report bắt buộc phải chỉ rõ nó sinh ra từ file nào dưới thư mục `evidence/`. Viết một con số không rõ nguồn gốc đồng nghĩa với việc tự đánh mất điểm tái lập.
- **Chép y nguyên số trong đáp án tham khảo làm kết quả của nhóm:** Các con số ở phần tham khảo là kết quả của một lần chạy chuẩn tại một thời điểm cụ thể. Nhóm bạn bắt buộc phải tự chạy ra số của riêng mình — và nếu nó lệch đi một chút (do database CVE cập nhật hay khác bản build), việc *giải thích được vì sao nó khác* mới chính là điểm cộng ăn tiền.
- **Biến report thành "bãi chứa screenshot":** Đừng chụp hàng chục tấm hình terminal tối thui thả nối đuôi nhau bắt người đọc tự luận. Mỗi tấm hình đưa vào chỉ được phép phục vụ một luận điểm cụ thể, và phải có dòng caption bên dưới nói rõ bức hình này chứng minh điều gì.
- **Trộn lẫn phạm vi giữa lab nội bộ và số liệu ngoài đời:** Hãy luôn phân định rạch ròi đâu là thực nghiệm nhóm tự chạy bên trong máy ảo cô lập, đâu là số liệu phơi nhiễm ngoài Internet lấy từ báo cáo công khai (kèm trích dẫn nguồn).
- **Quên khai báo việc dùng AI và nguồn tham khảo:** Giấu giếm nguồn tài liệu hay công cụ hỗ trợ là vi phạm trung thực học thuật. Hãy ghi nhận rõ ràng, đàng hoàng theo đúng quy định của môn học.
- **Lên demo trực tiếp mà quên roll-back trước:** Chỉ cần một container cũ từ lần chạy thử trước còn sót lại cũng đủ làm `run-chain` văng lỗi ngay trên bục giảng. Hãy biến việc teardown hoặc roll-back về snapshot sạch trước giờ diễn thành phản xạ bắt buộc.

---

## C. Câu hỏi suy ngẫm (hãy tự trả lời bằng lời của riêng bạn)

1. Trong lần dựng lại lab từ con số 0 trên máy mới, nhóm bạn có ra khớp y hệt các con số của đáp án tham khảo không? Nếu có chỗ lệch đi, bạn có giải thích được nguyên nhân dựa trên sự khác biệt về version công cụ, kernel hay cơ chế cgroup không? *(Bật mí: câu trả lời của bạn ở đây chính là chất liệu đắt giá nhất cho chương Reproducibility trong report đấy!)*
2. Nếu bắt buộc phải gói gọn toàn bộ thông điệp của cuốn report vào **đúng 1 câu duy nhất**, câu đó sẽ là gì? Sau khi viết ra, bạn hãy rà lại từng chương xem mỗi phần đã thực sự góp sức bảo vệ câu đó chưa.
3. Trong tất cả kết quả của cả nhóm, phát hiện nào khiến bạn thấy *bất ngờ hoặc mang tính thời sự* nhất — chẳng hạn chuyện `cgroup-v2` âm thầm khai tử đòn container escape kinh điển; chuyện gán `--device=phân-vùng` thực chất nguy hiểm gần bằng trao luôn quyền `root`; chuyện các trình quét lỗ hổng chỉ đồng thuận với nhau khoảng `~13%`; hay chuyện image `distroless` chặt đứt đường RCE dù lỗ hổng trong code ứng dụng vẫn còn nguyên? Hãy dùng chính phát hiện đắt giá đó làm câu mở màn thu hút sự chú ý!
4. Nhìn lại toàn bộ đồ án, đâu là điểm nhóm bạn còn thấy mỏng hoặc chưa kiểm chứng tới nơi tới chốn? Làm sao để trình bày giới hạn đó một cách thẳng thắn, trung thực kiểu dân kỹ thuật thay vì cố giấu nhẹm đi?
5. Với màn demo trực tiếp trên lớp: đâu là tập lệnh *tối giản nhất* nhưng vẫn kể trọn vẹn câu chuyện từ lúc bị chọc thủng tới lúc phòng thủ thành công trong vỏn vẹn `~5 phút`? Và nếu đúng giây phút đó máy treo thì kịch bản xử lý dự phòng của nhóm là gì?

---

## 🎯 Thử thách tự-giải (không có lời giải sẵn — chỉ gợi ý)

**Thử thách 1 — Tái lập mù (phép thử reproducibility thực thụ).** Hãy chọn một bạn trong nhóm **chưa từng** tham gia dựng lab lần đầu, giao cho bạn ấy một chiếc VM sạch với đúng một yêu cầu: tự clone repo → chạy `setup.sh` → chạy đủ cả 3 thí nghiệm, và **tuyệt đối không được hỏi bất kỳ ai trong quá trình làm**. Nhờ bạn ấy ghi chép lại *mọi* khoảnh khắc phải khựng lại tự mò mẫm.
- *Gợi ý:* Mỗi chỗ bạn ấy bị vấp chính là một dòng hướng dẫn còn thiếu trong `README` hoặc một bước chưa tự động hóa hết trong `setup.sh`. Hãy vá từng chỗ đó cho tới khi trải nghiệm thực sự đạt chuẩn `"clone → 1 lệnh → xong"`.
- *Tự kiểm:* Tới lượt một người thứ ba làm lại trên VM mới, toàn bộ quy trình trôi tuột không vấp một nhịp nào; các con số sinh ra khớp với đáp án chuẩn (hoặc nếu lệch đều có lời giải thích rõ ràng về mặt kỹ thuật).

**Thử thách 2 — "Một câu luận điểm" và bài test tính nhất quán.** Hãy viết luận điểm cốt lõi của toàn bộ cuốn report gói gọn trong **đúng 1 câu**, sau đó đem **từng** finding của cả 5 mảng ra đối chiếu: phát hiện này đang *ủng hộ trực tiếp*, *làm rõ thêm sắc thái*, hay *chẳng liên quan gì* tới câu luận điểm kia?
- *Gợi ý:* Bất kỳ finding nào rơi vào ô "không liên quan" thì bạn chỉ có hai lựa chọn dứt khoát: một là mạnh dạn cắt bỏ khỏi bài để không làm loãng mạch, hai là viết lại câu luận điểm cho đủ sức bao quát. Chính khoảnh khắc biên tập này sẽ nâng tầm bài viết từ một danh sách liệt kê thành một *lập luận khoa học*.
- *Tự kiểm:* Mỗi chương từ mục 6 đến mục 10 của report (xem khung mục D bên dưới) đều có thể nối thẳng về câu luận điểm trung tâm chỉ bằng một dòng chuyển ý tự nhiên.

---

## D. Đáp án tham khảo — khung report *để nhóm tự điền bằng lời mình*

Hãy xem khung 16 mục dưới đây như bộ sườn gợi ý để nhóm khỏi bị sót ý; toàn bộ câu chữ phân tích bên trong do nhóm tự viết bằng tiếng Anh và trích dẫn nguồn đầy đủ.

1. **Executive summary** — nêu bật câu luận điểm duy nhất của nhóm + 3–4 kết quả đinh ấn tượng nhất (mỗi kết quả gói gọn trong 1 câu sắc nét).
2. **Introduction & scope** — giới thiệu bài toán, cách tiếp cận xuyên suốt bằng một chuỗi tấn công thống nhất, khẳng định phạm vi chỉ thực nghiệm trong lab cô lập và nguyên tắc đạo đức.
3. **Background** — giải thích ngắn gọn vì sao container ≠ VM; vai trò của các hàng rào namespaces, cgroups (v1/v2), capabilities, seccomp, LSM; cùng cơ chế hoạt động của Docker API. *(chất liệu từ guide 2 & 3)*
4. **Methodology & lab architecture** — trình bày tư duy lab-as-code, bảng version chi tiết, quy trình kiểm chứng tính tái lập và hướng dẫn dựng lại môi trường. *(chất liệu từ chính guide này)*
5. **Threat model** — xác định rõ kẻ tấn công là ai, xuất phát điểm họ nắm trong tay thứ gì, và chạm tới đâu thì được tính là "thắng" (chiếm trọn host).
6. **Pillar 1 — Images** — phơi bày rủi ro lộ layer/secret, bề mặt CVE, vai trò của SBOM, và thí nghiệm **6A về sự bất đồng giữa các scanner**. *(từ guide 1)*
7. **Pillar 2 — Privileges** — mổ xẻ capabilities/cgroups, kỹ thuật escape qua `debugfs`, cơ chế chặn tự nhiên của `cgroup-v2`, và **bảng chân trị 6B**. *(từ guide 2)*
8. **Pillar 3 — Sockets & API** — phân tích mối nguy từ `docker.sock`, cổng `2375` không xác thực, và **chuỗi tấn công chính đi từ RCE ứng dụng lên thẳng root của host**. *(từ guide 3)*
9. **Detection — 6C Falco coverage** — bảng độ phủ cảnh báo theo từng bước tấn công + câu chuyện thực tế khi kẻ tấn công tìm cách né luật và cách nhóm viết rule vá lại. *(từ guide 4)*
10. **Hardening & chạy-lại before/after** — bảng đối chiếu đối xứng trước/sau khi gia cố + điểm số cải thiện đo bằng `docker-bench`. *(từ guide 4)*
11. **Current landscape** — ánh xạ các CVE nổi bật giai đoạn 2024–2026 vào đúng 3 pillar của lab (**sử dụng kết quả nghiên cứu có trích nguồn của `agy`**) + số liệu thống kê phơi nhiễm thụ động từ báo cáo công khai.
12. **Discussion** — đính chính các ngộ nhận phổ biến mà thực nghiệm đã bóc trần (đòn escape kinh điển nay đã bị chặn; huyền thoại mount socket `:ro` là an toàn; thói quen tin tuyệt đối vào một scanner duy nhất; hay hiểu lầm rằng dùng `distroless` đồng nghĩa với zero-CVE).
13. **Recommendations** — danh sách khuyến nghị sắp theo thứ tự ưu tiên, thực tế và áp dụng được ngay cho từng tầng (image, runtime, socket, detection, daemon).
14. **Limitations & honesty** — thẳng thắn nhìn nhận những khía cạnh nhóm chưa test tới, những con số có thể thay đổi theo thời gian, và lưu ý riêng cho các hệ thống cũ còn chạy `cgroup-v1`.
15. **Reproducibility appendix** — phụ lục ghi trọn bộ lệnh chính xác, version từng công cụ và từng bước dựng lại lab cho người chấm kiểm tra.
16. **Mapping & references** — bảng đối chiếu với chuẩn CIS Docker Benchmark + MITRE ATT&CK (Containers); danh mục toàn bộ tài liệu trích dẫn; và lời khai báo minh bạch về việc dùng AI hỗ trợ.

**Gợi ý chia việc viết để không ai bị quá tải:** mỗi bạn phụ trách pillar nào thì tự chấp bút chương của mình (6/7/8); bạn nắm mảng detection/hardening viết chương 9/10; riêng bạn (chủ mảng WS5) viết các phần khung phương pháp (2/4/15) đồng thời đứng ra khâu nối phần mở bài và tổng kết (1/12/13/14); bạn nào phụ trách đào sâu CVE (cùng với `agy`) sẽ viết chương 11. Xong bản nháp, cả 5 người cùng đọc chéo từ đầu tới cuối để gọt lại giọng văn cho mượt như một người viết.

---

## E. Đáp án tham khảo — outline slide (~12–15 slide, ~15 phút)

1. Tiêu đề đồ án + tên các thành viên + câu luận điểm duy nhất của nhóm.
2. "Container chỉ là một process" — sơ đồ trực quan các lớp hàng rào bảo vệ.
3. Chuỗi tấn công thống nhất xuyên suốt đồ án (dùng sơ đồ tổng thể từ `00-START-HERE`).
4. Toàn cảnh bộ lab gói gọn trong 1 slide (kiến trúc lab-as-code, bảng version, cam kết phạm vi & đạo đức).
5. Pillar 1: minh họa lộ secret mà lệnh `rm` ở layer sau không thể xóa sạch + phép so sánh kích thước ấn tượng từ `1.38 GB` xuống còn `87.6 MB`.
6. Thí nghiệm 6A: bảng bất đồng giữa các scanner (mở đầu thật gọn bằng con số gây chú ý: `"trùng 13%"`).
7. Pillar 2: màn thoát container qua `debugfs` (kèm clip ngắn) + điểm nhấn "đòn escape kinh điển đã chết trên `cgroup v2`".
8. Thí nghiệm 6B: bảng chân trị các cờ phân quyền (nhấn mạnh hai kết luận đắt giá: chỉ chạy `non-root` mới chặn triệt để; còn trao `--device=phân-vùng` thì nguy hiểm xấp xỉ giao quyền `root`).
9. Pillar 3: chuỗi tấn công chính — chỉ từ một lỗi nhỏ ở tầng web app leo thẳng lên `root` của máy host (kèm clip ngắn).
10. Thí nghiệm 6C: độ phủ của Falco + câu chuyện đấu trí từ né cảnh báo tới vá rule.
11. Bức tranh Before/After: bảng đối chiếu đối xứng trước và sau gia cố (đây là slide "đinh" chốt hạ sức nặng của cả bài).
12. Bối cảnh thời sự: ánh xạ các CVE thực tế 2024–2026 vào từng pillar của nhóm (ghi rõ nguồn trích dẫn).
13. Checklist khuyến nghị phòng thủ ngắn gọn, dễ áp dụng.
14. Giới hạn của nghiên cứu & sự trung thực kỹ thuật.
15. Lời cảm ơn, Q&A / đường dẫn mở nhanh sang video demo dự phòng khi cần.

**Kế hoạch phối hợp demo trên sân khấu:** chạy trực tiếp `run-chain.sh vulnerable` nối tiếp bằng `hardened` ngay từ bản snapshot `lab-ready` vừa được roll-back sạch sẽ; luôn mở sẵn 1 tab chứa video quay dự phòng ở chế độ chờ; và nhớ phân vai **1 người chuyên gõ lệnh + 1 người chuyên thuyết minh** (vừa gõ vừa nói trên sân khấu rất dễ luống cuống gõ nhầm).

---

## F. Checklist tích hợp (tick trước khi nộp)

- [ ] Bộ lab đã được một thành viên không tham gia dựng ban đầu cài lại thành công từ con số 0; mọi thông số version đã được ghi chép đầy đủ.
- [ ] Cả 5 mảng chuyên môn đều do chính chủ mảng tự viết bằng lời của mình và cả nhóm đã đọc soát chéo cho nhau.
- [ ] Mọi con số đưa vào report đều truy xuất ngược được về một file kết quả cụ thể nằm dưới `evidence/`.
- [ ] Bất kỳ nhận định nào không thể tái lập được bằng thực nghiệm đều đã được lược bỏ hoặc gắn cờ ghi chú giới hạn thật rõ ràng.
- [ ] Mọi thông tin về CVE và bối cảnh thời sự đều có trích dẫn nguồn chuẩn xác (từ nguồn nghiên cứu của `agy`); số liệu thống kê phơi nhiễm ghi rõ lấy từ báo cáo công khai nào, ngày bao nhiêu.
- [ ] Trong bài có mục tuyên bố rõ về phạm vi thực nghiệm đạo đức, kèm phần khai báo sử dụng AI hỗ trợ đúng theo quy định môn học.
- [ ] Nội dung trên slide khớp hoàn toàn với số liệu trong report; kịch bản demo trực tiếp đã tập dượt bấm giờ trơn tru và đã có sẵn file video dự phòng.
