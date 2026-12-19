# Docker Security — Bộ tài liệu học & thực hành cho nhóm

**Môn:** Penetration Testing · **Đề tài:** Docker Security Testing — Images, Container Privileges & Exposed Sockets
**Dành cho:** 5 thành viên trong nhóm · **Mục tiêu:** Mỗi bạn *hiểu bản chất* và *tự mình thực hành thành thạo* phần việc được giao, để cả nhóm cùng tự tin viết báo cáo và thuyết trình trước lớp.

Chào mừng bạn đến với phòng lab Docker Security của nhóm mình! Nếu đây là lần đầu bạn tìm hiểu về bảo mật container hoặc bạn thấy những khái niệm về nhân Linux (Linux kernel) còn hơi khó hình dung thì cứ yên tâm nhé — bộ tài liệu này sẽ hướng dẫn bạn từng bước, từ lúc mới bắt đầu đến khi tự tay khai thác và phòng thủ được.

> Lưu ý nhỏ trước khi bắt đầu: đây **không phải** bản báo cáo để nộp cho giảng viên. Đây là **cẩm nang tự học kèm phòng lab thực hành** của riêng nhóm. Cách học hiệu quả nhất rất đơn giản: bạn đọc phần giải thích khái niệm → **tự tay gõ từng lệnh và quan sát kết quả ở mỗi bước** trên máy ảo lab → tự trả lời các câu hỏi gợi mở bằng lời của chính bạn → *khi đã trả lời xong* mới mở phần `"Đáp án tham khảo"` ở cuối mỗi bài để đối chiếu. Từ những gì tự tay làm và hiểu ở đây, cả nhóm sẽ cùng viết báo cáo và làm slide thuyết trình (bằng **tiếng Anh**).

---

## 1. Cách học với bộ tài liệu này để không bị "ngợp"

Khi mới làm quen với một lab bảo mật, bạn rất dễ mắc một lỗi quen thuộc là sao chép rồi dán lần lượt từng lệnh, thấy màn hình hiện cả loạt kết quả là nghĩ mình đã hiểu bài — đến lúc thầy cô hỏi *"Ủa em ơi, vì sao thêm cờ đó vào lệnh lại có thể thoát khỏi container và truy cập máy chủ?"* thì đứng hình.

Để bạn tự giải thích được kết quả vừa thấy, cả 5 bài hướng dẫn (guide) đều theo cùng một trình tự:

Trước hết, phần **A. Kiến thức cần nắm** sẽ giúp bạn nắm được các khái niệm cơ bản và mối liên hệ giữa chúng. Mục tiêu không phải thuộc lòng định nghĩa, mà là hiểu đủ rõ để đứng trước lớp kể lại cho các bạn khác nghe bằng lời lẽ đơn giản, dễ hiểu.

Tiếp theo là phần trọng tâm — **B. Thực hành từng bước**. Ở mỗi bước quan trọng, ngoài việc biết cần chạy lệnh nào, bạn còn được tập cách đặt câu hỏi, quan sát và kiểm chứng kết quả như một pentester:
- **Khoan gõ lệnh vội — hãy đoán trước:** Dừng lại vài giây, thử đoán xem sắp có chuyện gì xảy ra (thậm chí ghi nhanh một dòng ra giấy). Đừng sợ đoán sai! Khi kết quả trên màn hình khác với dự đoán, bạn hãy thử tìm xem mình đã hiểu nhầm ở đâu. Tự tìm ra lý do sẽ giúp bạn nhớ lâu hơn nhiều so với việc chỉ chép lệnh rồi chạy cho xong.
- **Chạy lệnh và quan sát kết quả:** Tự gõ lệnh trong môi trường lab và nhìn kỹ từng dòng kết quả trả về.
- **Tìm hiểu cơ chế hoạt động:** Thử giải thích xem Linux kernel và Docker vừa xử lý lệnh của bạn như thế nào. Khi thuyết trình, đây là phần giúp cả nhóm giải thích được vì sao mình thu được kết quả đó.
- **Mở mã nguồn và đọc từng dòng:** Bạn sẽ mở đúng file PoC trong repo để xem từng dòng lệnh làm gì và liên hệ với kết quả vừa thấy trên màn hình. Như vậy, bạn sẽ hiểu rõ cả những bước mà script tự động thực hiện.
- **Thử đổi một biến số:** Sửa đúng một cờ (flag) hoặc một tham số, đoán xem kết quả sẽ thay đổi như thế nào rồi chạy lại để kiểm chứng.
- **Tự kiểm tra bằng cách kể lại:** Thử quay sang giải thích cho một bạn cùng nhóm nghe trong khoảng 3 câu ngắn gọn. Nếu đang nói mà thấy ấp úng, không sao cả — đó chỉ là tín hiệu nhắc bạn đọc lướt lại phần giải thích cơ chế thêm một lượt cho thật trơn tru thôi.

Trong quá trình thực hành, bạn cũng sẽ bắt gặp mục **⚠️ Bẫy thường gặp** nhắc bạn về những chỗ dễ hiểu nhầm hoặc những lỗi thường gặp khi thiết lập môi trường để bạn không kết luận nhầm. Sau đó, phần **C. Câu hỏi suy ngẫm** là nơi bạn tự đúc kết lại bằng lời của mình — khi trả lời xong, bạn gần như đã có sẵn dàn ý và những nhận xét có thể đưa thẳng vào phần phân tích trong báo cáo của nhóm.

Để bạn tự kiểm tra xem mình đã hiểu bài và có thể vận dụng đến đâu, mỗi bài đều có mục **🎯 Thử thách** gồm 1–2 bài tập nhỏ **không có lời giải sẵn** (chỉ có gợi ý dẫn đường). Khi tự giải được các bài này, bạn sẽ thấy tự tin hơn và có thể tự nhủ *"À, mình đã nắm chắc phần này rồi!"*

Khi đã đi qua trọn vẹn phần thực hành và câu hỏi suy ngẫm, bạn mới mở mục **D. Đáp án tham khảo** ở cuối bài để so với kết quả chuẩn từ một lần chạy thật. Và nhớ kỹ điều này nhé: nếu màn hình của bạn ra kết quả hơi khác so với đáp án, **đừng hoảng — sự khác biệt đó nhiều khi chính là một phát hiện (finding) thú vị!** Hãy bình tĩnh ghi lại *vì sao* nó khác (do phiên bản công cụ mới hơn, khác phiên bản kernel, cơ chế cgroup, hay đơn giản là gõ nhầm cờ) trước khi bước tiếp.

Cuối cùng, mỗi bài hướng dẫn đều khép lại bằng phần **E. Nâng cao** (dành cho bạn nào muốn tìm hiểu sâu hơn để có thêm điểm cộng) và **F. Bàn giao** (danh sách những bằng chứng, số liệu cần gửi sang cho bạn phụ trách `workstream-5-lab-and-report.md` để tổng hợp thành báo cáo hoàn chỉnh). Cứ thong thả làm tuần tự từ trên xuống dưới là ổn.

---

## 2. Cách hình dung về container mà bạn sẽ dùng xuyên suốt đề tài

Trước khi bước vào hàng chục câu lệnh và công cụ khác nhau, hãy ghi nhớ **một hình ảnh duy nhất** dưới đây để dễ hình dung cách container hoạt động.

Nhiều người mới học hay tưởng tượng container giống như một "máy ảo thu nhỏ" — tức là một căn nhà xây riêng biệt, có móng riêng, tường gạch riêng. Thực tế không phải vậy!

> Container thực chất **chỉ là một tiến trình (process) bình thường** đang chạy ngay trên nhân (kernel) của máy chủ thật, nhưng được quây lại bằng những "tấm vách ngăn" và "nội quy" do kernel dựng lên (`namespaces`, `cgroups`, `capabilities`, `seccomp`, `LSM`).

Hãy tưởng tượng tiến trình đó đang đứng trong một căn phòng dựng bằng vách thạch cao giữa một nhà kho lớn. Tấm vách che không cho nó nhìn thấy các phòng bên cạnh, còn bác bảo vệ ở cửa giữ danh sách những dụng cụ nó không được phép sờ vào. **"Thoát container" (container escape)** đơn giản là tìm được khe hở trên vách ngăn, hoặc đánh lừa để kernel đối xử với tiến trình của bạn **như thể hàng rào đó chưa từng tồn tại**. Mọi đòn tấn công bạn sắp thực hiện trong lab này suy cho cùng đều chỉ là một cách cụ thể làm cho hàng rào ấy bị hở.

---

## 3. Ba mảnh ghép nối thành một câu chuyện tấn công liền mạch

Trong thực tế, những sơ suất nào thường làm suy yếu các lớp bảo vệ của container? Để bạn thấy rõ mối liên hệ giữa 3 phần demo, nhóm mình đã thiết kế bài lab thành **một câu chuyện tấn công xuyên suốt** đi qua 3 phần chính (3 pillar) — tương ứng với 3 mắt xích mà lập trình viên và quản trị viên hay sơ suất nhất:

<figure class="diagram">
<svg viewBox="0 0 900 288" role="img" aria-label="Sơ đồ câu chuyện tấn công xuyên suốt: Pillar 1 (Image) lộ secret và CVE giúp chiếm chỗ đứng bằng RCE; từ trong container, kẻ tấn công thoát ra quyền root trên host bằng một trong ba đường thuộc Pillar 2 (quyền quá mức) và Pillar 3 (docker.sock hoặc cổng 2375), rồi chiếm Docker daemon." xmlns="http://www.w3.org/2000/svg" style="max-width:100%;height:auto;font-family:inherit">
  <defs>
    <marker id="s_ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="currentColor"/></marker>
    <marker id="s_aha" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="#d97706"/></marker>
  </defs>
  <!-- pillars -->
  <rect x="16" y="20" width="264" height="58" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="148" y="44" text-anchor="middle" font-size="12" font-weight="600">Pillar 1 · IMAGE</text>
  <text x="148" y="63" text-anchor="middle" font-size="10.5" opacity="0.75">lộ secret + gói dính CVE</text>
  <rect x="312" y="20" width="256" height="58" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="440" y="44" text-anchor="middle" font-size="12" font-weight="600">Pillar 2 · PRIVILEGES</text>
  <text x="440" y="63" text-anchor="middle" font-size="10.5" opacity="0.75">container quá nhiều quyền</text>
  <rect x="600" y="20" width="284" height="58" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="742" y="44" text-anchor="middle" font-size="12" font-weight="600">Pillar 3 · SOCKETS/API</text>
  <text x="742" y="63" text-anchor="middle" font-size="10.5" opacity="0.75">docker.sock bị mount / cổng 2375 mở</text>
  <!-- pillar -> spine arrows -->
  <path d="M148 78 L109 184" fill="none" stroke="currentColor" stroke-width="1.4" marker-end="url(#s_ah)"/>
  <path d="M440 78 L545 184" fill="none" stroke="#d97706" stroke-width="1.6" marker-end="url(#s_aha)"/>
  <path d="M742 78 L590 184" fill="none" stroke="#d97706" stroke-width="1.6" marker-end="url(#s_aha)"/>
  <text x="567" y="150" text-anchor="middle" font-size="10" fill="#d97706">1 trong 3 đường</text>
  <!-- spine -->
  <rect x="16" y="186" width="186" height="58" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="109" y="210" text-anchor="middle" font-size="11.5">Chỗ đứng (RCE)</text>
  <text x="109" y="228" text-anchor="middle" font-size="10" opacity="0.72">quyền trong container</text>
  <rect x="226" y="186" width="214" height="58" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="333" y="210" text-anchor="middle" font-size="11.5">Chạy code + recon</text>
  <text x="333" y="228" text-anchor="middle" font-size="10" opacity="0.72">bên trong container</text>
  <rect x="464" y="186" width="206" height="58" rx="8" fill="none" stroke="#d97706" stroke-width="1.9"/>
  <text x="567" y="210" text-anchor="middle" font-size="11.5" fill="#d97706">THOÁT ra root trên host</text>
  <text x="567" y="228" text-anchor="middle" font-size="10" fill="#d97706" opacity="0.9">vượt vách ngăn container</text>
  <rect x="694" y="186" width="190" height="58" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="789" y="210" text-anchor="middle" font-size="11.5">Chiếm Docker daemon</text>
  <text x="789" y="228" text-anchor="middle" font-size="10" opacity="0.72">toàn quyền máy chủ</text>
  <!-- spine arrows -->
  <path d="M202 215 L226 215" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#s_ah)"/>
  <path d="M440 215 L464 215" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#s_ah)"/>
  <path d="M670 215 L694 215" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#s_ah)"/>
</svg>
<figcaption><strong>Một câu chuyện xuyên suốt, không phải ba bài rời:</strong> Pillar 1 cho kẻ tấn công chỗ đứng (RCE trong container); rồi bằng <em>một trong ba đường</em> của Pillar 2 và Pillar 3, hắn vượt vách ngăn ra <code>root</code> trên host và chiếm Docker daemon. Chuỗi chính nhóm trình diễn đi thẳng từ lỗi web tới quyền host.</figcaption>
</figure>

Bạn có thể hình dung diễn biến của tình huống này như sau. Đầu tiên, ở **Pillar 1 (Image)**, kẻ tấn công kiểm tra image đã được build và phát hiện secret bị bỏ quên trong các lớp (layer) cùng nhiều gói phần mềm có lỗ hổng đã được gán mã CVE. Khi khai thác được một lỗi RCE trên ứng dụng web để có được quyền truy cập ban đầu, kẻ tấn công bắt đầu chạy được lệnh và thu thập thông tin (recon) ngay bên trong container.

Từ bên trong "căn phòng" có vách ngăn đó, làm thế nào kẻ tấn công có thể thoát ra và giành quyền `root` trên máy chủ thật? Lúc này có hai ngả rẽ lớn: hoặc lợi dụng việc container được cấp quá nhiều quyền ở **Pillar 2 (Privileges)**, hoặc truy cập `docker.sock` bị mount nhầm hay cổng Docker API `2375` đang mở cho các kết nối từ mạng ở **Pillar 3 (Sockets/API)** để ra lệnh trực tiếp cho Docker daemon.

Trong bài báo cáo, **chuỗi tấn công chính (primary chain)** mà nhóm mình chọn trình diễn là kịch bản nguy hiểm và thực tế nhất: *chiếm toàn quyền kiểm soát máy chủ (host) chỉ từ một lỗ hổng RCE trong ứng dụng web*, vì cấu hình vô tình cho phép container chạy ứng dụng web truy cập Docker API đang mở. Hai con đường thoát còn lại (container chạy với `--privileged` và container bị mount `docker.sock`) sẽ được trình bày thành **hai kịch bản độc lập**, mỗi kịch bản đều nêu rõ giả định ban đầu (chẳng hạn: *"giả sử admin tiện tay chạy container này kèm cờ `--privileged`"*).

Công việc của một pentester còn bao gồm cả việc kiểm chứng hiệu quả của các biện pháp bảo vệ. Ngay sau khi tấn công thành công, nhóm mình sẽ **gia cố (harden)** toàn bộ hệ thống rồi **chạy lại đúng những kịch bản tấn công vừa thử** để xác định biện pháp nào đã chặn được từng đòn tấn công (theo đúng quy trình: tấn công → harden → chạy lại). Kết quả so sánh trước và sau khi gia cố hệ thống chính là điểm nhấn thuyết phục nhất của bài báo cáo.

---

## 4. Phân công trong nhóm — 5 mảng, mỗi bạn phụ trách một phần

Nhóm mình chia đều đề tài thành 5 phần để không ai bị quá tải. Mỗi bạn sẽ **chịu trách nhiệm chính** về một mảng (workstream) trong bảng dưới đây:

| # | Workstream | File hướng dẫn | Câu hỏi chính bạn cần tự tin trả lời khi thuyết trình |
|---|------------|----------------|--------------------------------------------------|
| 1 | **Images** | `workstream-1-images.md` | "Vì sao một image vừa build xong có thể làm lộ secret và chứa hàng nghìn lỗ hổng đã có mã CVE? Khi quét cùng một image, các trình quét lỗ hổng (scanner) có cho kết quả giống nhau không?" |
| 2 | **Container Privileges** | `workstream-2-privileges.md` | "Những quyền hoặc cờ nào có thể giúp một tiến trình trong container giành quyền `root` trên máy chủ? Biện pháp gia cố (hardening) nào ngăn được việc đó?" |
| 3 | **Sockets & Docker API** | `workstream-3-sockets-api.md` | "Vì sao việc mount `docker.sock` vào container hoặc mở cổng TCP `2375` lại nguy hiểm chẳng khác nào trao thẳng quyền `root` trên host?" |
| 4 | **Detection & Hardening** | `workstream-4-detection-hardening.md` | "Khi dùng `Falco`, mình có thể *phát hiện* đòn tấn công ngay lúc nó diễn ra không? Những số liệu nào cho thấy việc gia cố hệ thống đã thu hẹp bề mặt tấn công (attack surface) đến mức nào?" |
| 5 | **Lab, Performance & Integration** | `workstream-5-lab-and-report.md` | "Nhóm khác có dựng lại được lab không? Khi gia cố web, tốc độ phản hồi, CPU và RAM thay đổi thế nào ở thí nghiệm 6D?" |

Trước hết, bạn hãy dành thời gian tìm hiểu thật kỹ phần việc mình phụ trách. Khi đã nắm chắc rồi, hãy dành chút thời gian đọc lướt cả 4 bài hướng dẫn còn lại của các bạn trong nhóm. Khi bảo vệ đồ án, hiểu phần việc của nhau sẽ giúp cả nhóm chuyển tiếp giữa các phần trình bày một cách tự nhiên và cùng nhau trả lời câu hỏi phản biện.

---

## 5. Dựng phòng lab an toàn (mỗi bạn thực hiện một lần trước khi bắt đầu)

Trước khi thử bất kỳ kịch bản tấn công nào, bạn cần có một môi trường riêng, an toàn để thoải mái thử nghiệm mà không sợ làm hỏng máy cá nhân hay vi phạm quy định an toàn thông tin. Phòng lab của nhóm mình là **một máy ảo Linux có thể xóa và dựng lại** chạy Docker Engine thật. Mọi thao tác khai thác **chỉ diễn ra bên trong máy ảo này** — tuyệt đối không đụng chạm tới máy thật bên ngoài, tài khoản cloud hay mạng của trường.

> **Trong repo của nhóm đã có sẵn những gì?** Trong thư mục `Final_pentest` mà bạn đang mở, nhóm đã chuẩn bị sẵn các thành phần cần thiết để dựng và chạy lab: `lab/` (chứa Dockerfile, Docker Compose và script cài đặt môi trường), `attacks/` (chứa code PoC tấn công), `defense/` (chứa cấu hình phòng thủ và kịch bản thí nghiệm), cùng `scripts/` (chứa script chạy tự động cả chuỗi). Bạn **không cần tự viết lại mã nguồn từ đầu** — việc của bạn là kéo repo về, chạy thử, đọc hiểu từng dòng và nắm rõ cơ chế bên trong.

Tùy điều kiện máy tính hiện tại, bạn chọn một trong hai cách sau để bắt đầu:

**Cách A — Dùng máy ảo (VM) đã được thiết lập sẵn (nhanh gọn nhất).** Nếu trong nhóm đã có sẵn file máy ảo VMware đi kèm repo, bạn chỉ việc mở máy ảo lên và kết nối qua SSH để kiểm tra xem hệ thống đã sẵn sàng chưa:
```bash
# từ máy thật, SSH vào VM lab (tài khoản dùng-rồi-bỏ: lab / lab)
ssh lab@<ip-cua-vm>          # lấy <ip-cua-vm> bằng: vmrun getGuestIPAddress <file.vmx>
cd ~/Final_pentest
./lab/provision/setup.sh --status   # phải thấy mọi tool + 2 image đều OK
```

**Cách B — Tự dựng môi trường từ mã nguồn (khuyến khích cả nhóm, bắt buộc với bạn phụ trách Workstream 5).** Vì cả 5 thành viên đều thực hành ở nhà trên máy riêng, cách thuận tiện nhất là chia sẻ mã nguồn một lần qua repo riêng của nhóm trên GitHub, rồi mỗi bạn tự dựng một VM Ubuntu 22.04/24.04 sạch trên máy mình. Khi đã có VM Ubuntu mới, bạn chỉ cần chạy đúng 3 bước:
```bash
# Bước 1: lấy repo về (URL repo nhóm trên GitHub)
git clone https://github.com/wtd-vg/docker-security-lab.git Final_pentest && cd Final_pentest
# Bước 2: chạy script provisioning (cài Docker, scanner, Falco; build 2 image)
./lab/provision/setup.sh
# Bước 3: đăng xuất/đăng nhập lại 1 lần (để nhóm 'docker' có hiệu lực), rồi kiểm tra:
./lab/provision/setup.sh --status   # xác nhận READY trước khi tấn công bất cứ thứ gì
```
Script `setup.sh` có tính chất *idempotent*, nghĩa là bạn có thể chạy lại cùng một lệnh nhiều lần mà không làm xáo trộn những phần đã thiết lập xong. Nếu mạng chập chờn khiến quá trình cài đặt bị ngắt giữa chừng, bạn cứ yên tâm chạy lại nhé.

> **Bạn chưa cài máy ảo Linux bao giờ?** Đừng lo, cứ mở bảng hướng dẫn chi tiết ở file `README.md` ngay thư mục gốc của repo để chọn cách hợp với laptop của bạn nhất. Trên cả Windows, macOS lẫn Linux, cách đơn giản nhất là dùng **Multipass** (chỉ tốn một dòng lệnh: `multipass launch 24.04 --disk 25G --memory 4G`), hoặc bạn có thể dùng **VMware/VirtualBox** quen thuộc, hay thuê máy ảo **cloud free-tier**.
>
> ⚠️ **Lưu ý cực kỳ quan trọng:** Các bài thoát container (escape) và giám sát bằng `Falco` đều can thiệp trực tiếp vào **Linux kernel thật**. Vì vậy bạn **đừng chạy các bài này trên Docker Desktop** của Windows hay Mac nhé — Docker Desktop sử dụng một máy ảo chạy ngầm có cấu hình kernel khác với máy ảo của nhóm, nên kết quả có thể lệch so với phần đáp án tham khảo. Mọi chi tiết về môi trường đã được ghi rõ trong `lab/provision/vm/README.md`.

**Việc cần làm trước khi bắt đầu thử nghiệm:** Ngay khi lệnh `--status` hiển thị trạng thái READY màu xanh, bạn hãy dành 10 giây để lưu lại trạng thái hiện tại của máy ảo (snapshot) và đặt tên là `lab-ready`. Nhiều thí nghiệm leo quyền sẽ ghi đè hoặc làm thay đổi cấu hình bên trong VM. Nếu có gì trục trặc, bạn chỉ cần một cú nhấp chuột để khôi phục máy ảo về trạng thái ban đầu từ snapshot đã lưu:
```powershell
# trên máy Windows (VMware):
scripts\snapshot.ps1 -Vmx <đường-dẫn.vmx> -Name lab-ready
```

---

## 6. Xem trước toàn bộ chuỗi tấn công trong 1 phút

Trước khi đi sâu vào từng phần, bạn hãy thử chạy toàn bộ kịch bản một lần cho dễ hình dung (chỉ mất khoảng `~1 phút`). Lần chạy thử này giúp bạn hình dung rõ mục tiêu chung của cả nhóm. Script cũng tự động lưu bằng chứng kèm mốc thời gian để bạn có thể mở lại và xem kỹ từng bước sau đó:
```bash
cd ~/Final_pentest
./scripts/run-chain.sh vulnerable     # đòn tấn công
./scripts/run-chain.sh hardened       # y hệt mấy đòn đó nhưng trên stack đã harden
ls evidence/                          # mỗi lần chạy lưu ở đây, kèm 1 file SUMMARY.md
```

Chạy xong, bạn hãy mở hai file `SUMMARY.md` trong hai thư mục con của `evidence/` và đặt cạnh nhau để so sánh. Một bên cho thấy hệ thống có cấu hình thiếu an toàn bị khai thác qua từng bước. Bên còn lại cho thấy sau khi gia cố, hệ thống đã chặn được những đòn tấn công nào. Phần so sánh này là **nội dung chính** của báo cáo đấy! Lúc này bạn chưa cần hiểu *làm thế nào* từng đòn lại chạy được đâu. Ở các bài hướng dẫn tiếp theo, bạn sẽ có dịp tự mình tìm hiểu cơ chế của từng đòn tấn công.

---

## 7. Nguyên tắc làm pentest có trách nhiệm (đọc kỹ và áp dụng suốt dự án)

Làm bảo mật giỏi trước hết phải làm đúng quy định và trung thực khi ghi nhận kết quả thực nghiệm. Cả nhóm mình cùng tuân thủ 4 nguyên tắc sau:

- **Tuân thủ phạm vi thử nghiệm (Scope):** Mọi mũi tấn công chỉ được nhắm vào duy nhất máy ảo lab của bạn. Tuyệt đối không quét dò (scan) hay thử nghiệm lên bất kỳ đâu khác — không mạng trường, không tài khoản cloud bên ngoài, và cũng không thử trên laptop của các bạn khác trong nhóm. Các số liệu phản ánh tình hình trên toàn thế giới trong bài báo cáo (chẳng hạn *"trên Internet hiện có bao nhiêu Docker API đang mở mà không có biện pháp bảo vệ"*) đều được trích dẫn từ **thống kê công khai** (báo cáo của Shodan/Censys) theo hướng **thu thập thụ động** — nhóm mình hoàn toàn không tự đi scan ngoài Internet.
- **Mọi mật khẩu và khóa bí mật trong lab đều là dữ liệu giả lập:** Tài khoản `lab/lab`, các khóa AWS hay cặp khóa SSH nằm trong image — tất cả đều là dữ liệu mẫu chỉ dùng trong lab, được nhóm chủ động đặt ở đó để bạn tập tìm kiếm. Tất nhiên, đừng bao giờ mang những chuỗi mật khẩu mẫu này đi đặt cho tài khoản thật của bạn nhé.
- **Ghi lại trung thực những gì bạn quan sát được:** Khi mới làm lab, có thể bạn sẽ lo lắng và tự hỏi *"Chết rồi, sao đòn escape cũ này chạy trên kernel máy mình lại bị báo lỗi từ chối, có phải mình làm hỏng bài không?"* Bạn cứ bình tĩnh nhé. Trong nghiên cứu bảo mật, nếu một kỹ thuật tấn công cũ bị cơ chế mặc định trên kernel mới chặn lại, thì **chính việc nó bị chặn là một phát hiện (finding) có giá trị**, chứ không phải thất bại. Hãy ghi nhận trung thực vào báo cáo, kèm ảnh chụp màn hình hoặc nhật ký (log) làm bằng chứng. Tuyệt đối không chỉnh sửa số liệu cho đẹp hay tự thêm kết quả mà bạn chưa từng thấy trên terminal.
- **Mọi con số đưa vào báo cáo đều phải tái lập được:** Con số nào không ai trong nhóm chạy lại ra được thì dứt khoát không đưa vào báo cáo. Phần `"Đáp án tham khảo"` ở cuối mỗi bài đều trích từ một lần chạy thật trên môi trường chuẩn. Nếu kết quả của bạn trùng khớp, bạn đã tái lập được phép đo. Nếu có chênh lệch, đây là cơ hội để bạn tìm hiểu xem điểm khác biệt nào giữa hai môi trường đã dẫn đến kết quả đó.

---

## 8. Từ điển bỏ túi (đọc lướt để không vấp thuật ngữ)

Tài liệu bảo mật container hay nhắc đi nhắc lại vài thuật ngữ tiếng Anh ở tầng hệ thống. Bạn đừng cố học thuộc lòng ngay — cứ đọc qua những ví dụ và hình ảnh so sánh dưới đây để nắm ý chính trước. Khi thực hành, nếu quên thuật ngữ nào, bạn cứ quay lại đây để tra cứu:

- **Namespace** — Tính năng của Linux kernel tạo cho mỗi tiến trình một "góc nhìn riêng biệt" về tài nguyên hệ thống (danh sách tiến trình PID, cây thư mục mount, card mạng, danh sách user...). Giống như đeo tấm che mắt cho ngựa đua để nó tưởng cả đường đua chỉ có mỗi mình nó vậy — đây là cơ chế chính tạo cảm giác container tách biệt khỏi máy thật.
- **cgroup (v1/v2)** — Ngoài việc theo dõi và giới hạn tài nguyên (chẳng hạn container được dùng tối đa bao nhiêu CPU, bao nhiêu RAM), `cgroup` còn có một vai trò rất quan trọng trong bài lab của nhóm mình. Đó là kiểm soát **quyền truy cập thiết bị phần cứng (device)** như ổ đĩa thật. Đặc biệt lưu ý là Ubuntu 24.04 hiện đã chuyển sang dùng **cgroup v2** — sự thay đổi kiến trúc này sẽ trực tiếp quyết định đòn escape kinh điển nào còn hoạt động được và kỹ thuật nào không còn áp dụng được.
- **Capability** — Bình thường quyền `root` trên Linux giống như một chiếc chìa khóa vạn năng mở được mọi cánh cửa trong tòa nhà. Để an toàn hơn, kernel chia quyền quản trị đó thành hàng chục chiếc chìa khóa lẻ gọi là *capability* (ví dụ chìa `CAP_SYS_ADMIN` chuyên mở các thao tác quản trị hệ thống như `mount`). Mặc định Docker đã rút bớt khá nhiều chìa nguy hiểm khỏi tay container. Rủi ro thường xuất hiện khi người vận hành vô tình cấp lại một quyền mà ứng dụng không cần đến.
- **seccomp** — Bộ lọc kiểm soát các lời gọi hệ thống (syscall) mà tiến trình gửi đến kernel. Theo mặc định, Docker áp dụng một bộ quy tắc chặn khoảng `~44` syscall nhạy cảm, không cho tiến trình bên trong container tùy tiện gọi những hàm nguy hiểm xuống nhân hệ điều hành.
- **AppArmor / LSM** — Lớp kiểm soát truy cập bắt buộc (Mandatory Access Control) của Linux. Theo mặc định, Docker áp dụng cấu hình (profile) `docker-default` để tăng thêm một lớp bảo vệ. Cấu hình này quy định rõ tiến trình trong container không được phép đọc/ghi đè vào những đường dẫn hệ thống nhạy cảm nào.
- **`docker.sock`** — Cổng giao tiếp nội bộ (Unix socket) nối thẳng tới tiến trình Docker daemon trên máy chủ. Bạn cứ hình dung Docker daemon là người quản gia nắm quyền `root` tối cao trên máy thật: bất kỳ ai chạm tay được vào `docker.sock` là gửi được mệnh lệnh cho người quản gia đó — đồng nghĩa với việc nghiễm nhiên nắm quyền `root` trên host.
- **Docker API trên TCP 2375** — Vẫn chính là cánh cửa ra lệnh cho người quản gia ở trên, nhưng thay vì cất kỹ trong file socket nội bộ thì lại bị mở toang ra mạng qua cổng `2375` mà **không hề bật mã hóa TLS hay xác thực mật khẩu**. Trong cấu hình này, bất kỳ ai có thể kết nối tới cổng đó qua mạng cũng có thể nắm quyền kiểm soát máy chủ.
- **distroless** — Cách đóng gói base image theo hướng tối giản: bên trong **không có shell (`sh` hay `bash`), không có cả trình quản lý gói (`apt`, `apk`)**, chỉ giữ lại đúng ứng dụng và thư viện runtime tối thiểu để chạy. Cách này mang lại hai lợi ích. Thứ nhất, bạn loại bỏ được hàng trăm gói phần mềm không cần thiết có thể chứa lỗ hổng đã có mã CVE. Thứ hai, ngay cả khi khai thác được lỗi RCE trên ứng dụng web, kẻ tấn công cũng khó thực hiện các bước tiếp theo vì thiếu shell và các công cụ quen thuộc.

---

## 9. Hộp đồ nghề bạn sẽ gặp trong lab

Trong các bài thực hành, bạn sẽ được làm quen với những công cụ bảo mật container đang được sử dụng tại các doanh nghiệp. Tin vui là `setup.sh` đã cài sẵn toàn bộ cho bạn rồi:

- **Nhóm công cụ phân tích cấu trúc image, trích xuất danh mục phần mềm (SBOM) & quét lỗ hổng:** **Trivy**, **Grype**, **Syft**, **dive**, và **Docker Scout**.
- **Nhóm công cụ giám sát và phát hiện hành vi bất thường lúc container đang chạy (runtime detection):** **Falco**.
- **Nhóm chấm điểm cấu hình an toàn theo chuẩn khuyến nghị:** **docker-bench-security**.

Bạn chưa cần tra cách dùng từng công cụ ngay lúc này đâu. Mỗi bài sẽ giải thích vì sao nhóm chọn công cụ đó và hướng dẫn bạn cách đọc kết quả.

---

**Bước tiếp theo dành cho bạn:** Khi đã sẵn sàng, bạn hãy mở tệp hướng dẫn tương ứng với phần việc mình phụ trách trong bảng phân công ở trên nhé! Còn nếu bạn muốn tự mình khám phá nhiều mảng để hiểu trọn bức tranh, hãy đi lần lượt theo đúng thứ tự câu chuyện từ **Pillar 1 → Pillar 2 → Pillar 3** vì mỗi phần sau đều dựa trên những kiến thức bạn đã làm quen và thực hành ở phần trước. Cứ bình tĩnh làm từng bước một — chắc chắn bạn làm được!
