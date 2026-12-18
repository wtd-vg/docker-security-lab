# Docker Security — Bộ tài liệu học & thực hành cho nhóm

**Môn:** Penetration Testing · **Đề tài:** Docker Security Testing — Images, Container Privileges & Exposed Sockets
**Dành cho:** 5 thành viên trong nhóm · **Mục tiêu:** Mỗi bạn *hiểu bản chất* và *tự tay làm chủ* một mảng, để rồi cả nhóm cùng tự tin viết report và đứng lớp thuyết trình.

Chào mừng bạn đến với phòng lab Docker Security của nhóm mình! Nếu đây là lần đầu bạn đụng vào bảo mật container hay những khái niệm nghe hơi "hầm hố" của Linux kernel thì cứ yên tâm nhé — bộ tài liệu này được viết ra để dẫn bạn đi từng bước một, từ chỗ chưa biết gì đến lúc tự tay khai thác và phòng thủ được.

> Lưu ý nhỏ trước khi bắt đầu: đây **không phải** bản report để nộp cho giảng viên. Đây là **cẩm nang tự học kèm phòng lab thực hành** của riêng nhóm. Cách học hiệu quả nhất rất đơn giản: bạn đọc phần giải thích khái niệm → **tự tay gõ và quan sát từng bước** trên máy ảo lab → tự trả lời các câu hỏi gợi mở bằng lời của chính bạn → *xong xuôi hết* mới mở phần `"Đáp án tham khảo"` ở cuối mỗi bài để đối chiếu. Từ những gì tự tay làm và hiểu ở đây, cả nhóm sẽ cùng viết bài report và làm slide thuyết trình (bằng **tiếng Anh**).

---

## 1. Cách học với bộ tài liệu này để không bị "ngợp"

Khi mới làm quen với một lab bảo mật, cái bẫy dễ mắc nhất là cứ thế copy-paste lệnh từ trên xuống dưới, thấy chữ chạy xanh màn hình là tưởng mình đã xong — đến lúc thầy cô hỏi *"Ủa em ơi, tại sao gõ cờ đó lại thoát được ra máy thật?"* thì đứng hình.

Để bạn không bao giờ rơi vào cảnh đó, cả 5 bài hướng dẫn (guide) trong bộ này đều đi theo cùng một mạch dẫn dắt rất tự nhiên:

Trước hết, phần **A. Kiến thức cần nắm** sẽ giúp bạn xây dựng bức tranh nền tảng. Mục tiêu không phải thuộc lòng định nghĩa, mà là hiểu đủ rõ để đứng trước lớp kể lại cho các bạn khác nghe bằng ngôn ngữ đời thường.

Tiếp theo là phần trọng tâm — **B. Thực hành từng bước**. Thay vì quăng cho bạn một đống lệnh khô khan, mỗi bước quan trọng sẽ dẫn bạn đi qua đúng thói quen tư duy của một pentester thực thụ:
- **Khoan gõ lệnh vội — hãy đoán trước:** Dừng lại vài giây, thử đoán xem sắp có chuyện gì xảy ra (thậm chí ghi nhanh một dòng ra giấy). Đừng sợ đoán sai! Khoảnh khắc bạn nghĩ một đằng mà màn hình trả về một nẻo, rồi bạn vỡ lẽ ra lý do — chính lúc đó kiến thức mới ghim sâu vào đầu. Chép lệnh chạy suông thì trôi tuột ngay.
- **Chạy thật và quan sát:** Gõ lệnh vào lab và nhìn kỹ từng dòng kết quả trả về.
- **Mổ xẻ cơ chế bên dưới:** Tìm hiểu xem ở tầng Linux kernel và Docker, chuyện gì vừa thực sự diễn ra. Đây chính là phần "chiều sâu" giúp bài thuyết trình của nhóm mình ăn điểm.
- **Mở code ra đọc tận mắt:** Bạn sẽ mở đúng file PoC trong repo để xem dòng lệnh nào đang làm nhiệm vụ gì — không có hộp đen hay "phép thuật" nào ở đây cả.
- **Thử đổi một biến số:** Sửa đúng một cờ (flag) hoặc một tham số, đoán xem kết quả sẽ xoay chuyển thế nào rồi chạy lại để kiểm chứng.
- **Tự kiểm tra bằng cách kể lại:** Thử quay sang giải thích cho một bạn cùng nhóm nghe trong khoảng 3 câu ngắn gọn. Nếu đang nói mà thấy ấp úng, không sao cả — đó chỉ là tín hiệu nhắc bạn đọc lướt lại phần giải thích cơ chế thêm một lượt cho thật trơn tru thôi.

Đi dọc bài lab, bạn cũng sẽ bắt gặp mục **⚠️ Bẫy thường gặp** chỉ ra trước những chỗ dễ hiểu lầm hoặc lỗi môi trường hay xảy ra để bạn không kết luận nhầm. Sau đó, phần **C. Câu hỏi suy ngẫm** là nơi bạn tự đúc kết lại bằng lời của mình — bật mí là trả lời xong mấy câu này, bạn gần như đã có sẵn dàn ý và chất liệu để viết thẳng vào report rồi đấy.

Để bạn tự thử sức xem mình đã "thấm" thật chưa, mỗi bài đều có mục **🎯 Thử thách** gồm 1–2 bài tập nhỏ **không có lời giải sẵn** (chỉ có gợi ý dẫn đường). Giải được nó là cảm giác *"ok, mình làm chủ được mảng này rồi"* rõ ràng nhất.

Khi đã đi qua trọn vẹn phần thực hành và câu hỏi suy ngẫm, bạn mới mở mục **D. Đáp án tham khảo** ở cuối bài để so với kết quả chuẩn từ một lần chạy thật. Và nhớ kỹ điều này nhé: nếu màn hình của bạn ra kết quả hơi khác so với đáp án, **đừng hoảng — sự khác biệt đó nhiều khi chính là một phát hiện (finding) thú vị!** Hãy bình tĩnh ghi lại *vì sao* nó khác (do phiên bản công cụ mới hơn, khác phiên bản kernel, cơ chế cgroup, hay đơn giản là gõ nhầm cờ) trước khi bước tiếp.

Cuối cùng, mỗi guide khép lại bằng phần **E. Nâng cao** (dành cho bạn nào muốn đào sâu kiếm điểm cộng) và **F. Bàn giao** (danh sách những bằng chứng, số liệu cần gửi sang cho bạn phụ trách `workstream-5-lab-and-report.md` để ráp thành bài hoàn chỉnh). Cứ thong thả làm tuần tự từ trên xuống dưới là ổn.

---

## 2. Một hình dung cốt lõi xuyên suốt cả đề tài

Trước khi bước vào hàng chục câu lệnh và công cụ khác nhau, bạn chỉ cần giữ trong đầu đúng **một hình ảnh duy nhất** này là mọi thứ phía sau sẽ tự khắc sáng tỏ.

Nhiều người mới học hay tưởng tượng container giống như một "máy ảo thu nhỏ" — tức là một căn nhà xây riêng biệt, có móng riêng, tường gạch riêng. Thực tế không phải vậy!

> Container thực chất **chỉ là một tiến trình (process) bình thường** đang chạy ngay trên nhân (kernel) của máy chủ thật, nhưng được quây lại bằng những "tấm vách ngăn" và "nội quy" do kernel dựng lên (`namespaces`, `cgroups`, `capabilities`, `seccomp`, `LSM`).

Hãy tưởng tượng tiến trình đó đang đứng trong một căn phòng dựng bằng vách thạch cao giữa một nhà kho lớn. Tấm vách che không cho nó nhìn thấy các phòng bên cạnh, còn bác bảo vệ ở cửa giữ danh sách những dụng cụ nó không được phép sờ vào. **"Thoát container" (container escape)** đơn giản là tìm được khe hở trên vách ngăn, hoặc đánh lừa để kernel đối xử với tiến trình của bạn **như thể hàng rào đó chưa từng tồn tại**. Mọi đòn tấn công bạn sắp thực hiện trong lab này suy cho cùng đều chỉ là một cách cụ thể làm cho hàng rào ấy bị hở.

---

## 3. Ba mảnh ghép nối thành một câu chuyện tấn công liền mạch

Vậy ngoài đời thực, hàng rào container thường bị hở ở những đâu? Thay vì trình diễn 3 màn demo rời rạc chẳng liên quan gì tới nhau, nhóm mình cố tình thiết kế bài lab thành **một câu chuyện tấn công xuyên suốt** đi qua 3 trụ cột (3 pillar) — tương ứng với 3 mắt xích mà lập trình viên và quản trị viên hay sơ suất nhất:

```
  [Pillar 1: IMAGE]            [Pillar 2: PRIVILEGES]        [Pillar 3: SOCKETS/API]
  soi image đã build          lạm dụng container được        lạm dụng docker.sock bị mount
  → lộ secret + tìm           cấp quá nhiều quyền            hoặc cổng TCP 2375 mở
  package dính CVE                                           để điều khiển daemon
        │                           │                              │
        ▼                           ▼                              ▼
   có chỗ đứng (RCE) ──► chạy code trong container ──► THOÁT ra root trên host ──► chiếm daemon
                              (recon bên trong)         (1 trong 3 đường)
```

Câu chuyện diễn ra rất đời thường như sau: ban đầu, ở **Pillar 1 (Image)**, kẻ tấn công soi xét image đã build và phát hiện secret bị bỏ quên trong các lớp (layer) cùng hàng đống gói phần mềm dính lỗ hổng CVE. Khi khai thác được một lỗi RCE trên ứng dụng web để giành chỗ đứng đầu tiên, kẻ tấn công bắt đầu chạy được lệnh và thám thính (recon) ngay bên trong container.

Từ bên trong cái "phòng vách ngăn" đó, làm sao leo ra ngoài chiếm quyền `root` trên máy chủ thật? Lúc này có hai ngả rẽ lớn: hoặc lợi dụng việc container được cấp quá nhiều quyền ở **Pillar 2 (Privileges)**, hoặc chạm tay vào `docker.sock` bị mount nhầm hay cổng Docker API `2375` đang phơi ra mạng ở **Pillar 3 (Sockets/API)** để ra lệnh trực tiếp cho Docker daemon.

Trong bài báo cáo, **chuỗi tấn công chính (primary chain)** mà nhóm mình chọn trình diễn là kịch bản nguy hiểm và thực tế nhất: *chiếm trọn máy chủ host xuất phát chỉ từ một lỗ hổng RCE của web app*, bởi vì container chạy web app đó vô tình chạm tới được Docker API đang mở. Hai con đường thoát còn lại (container chạy với `--privileged` và container bị mount `docker.sock`) sẽ được trình bày thành **hai kịch bản độc lập**, mỗi kịch bản đều nêu rõ giả định ban đầu (chẳng hạn: *"giả sử admin tiện tay chạy container này kèm cờ `--privileged`"*).

Nhưng làm pentest không chỉ có đập phá! Ngay sau khi tấn công thành công, nhóm mình sẽ **gia cố (harden)** toàn bộ hệ thống rồi **bắn lại đúng y hệt những đòn tấn công vừa rồi** để đo đếm xem cái gì đã bị chặn đứng (theo đúng quy trình: tấn công → harden → chạy lại). Sự đối lập trước và sau khi harden chính là điểm nhấn thuyết phục nhất của bài báo cáo.

---

## 4. Phân công trong nhóm — 5 mảng, mỗi người làm chủ một phần

Một đề tài lớn thế này chia cho 5 người thì vừa đẹp, không ai bị quá tải. Mỗi thành viên sẽ nhận **trách nhiệm chính** một workstream dưới đây:

| # | Workstream | File hướng dẫn | Câu hỏi lớn bạn cần tự tin trả lời trên sân khấu |
|---|------------|----------------|--------------------------------------------------|
| 1 | **Images** | `workstream-1-images.md` | "Vì sao image build ra lại làm lộ secret và dính hàng nghìn CVE — và liệu các công cụ quét lỗ hổng (scanner) có đồng thuận với nhau không?" |
| 2 | **Container Privileges** | `workstream-2-privileges.md` | "Những quyền hay cờ nào thực sự biến container thành `root` trên máy chủ — và biện pháp hardening nào mới thực sự chặn đứng được chúng?" |
| 3 | **Sockets & Docker API** | `workstream-3-sockets-api.md` | "Vì sao việc mount `docker.sock` vào container hoặc mở cổng TCP `2375` lại nguy hiểm chẳng khác nào trao thẳng quyền `root` trên host?" |
| 4 | **Detection & Hardening** | `workstream-4-detection-hardening.md` | "Dùng `Falco` có *nhìn thấy* được đòn tấn công theo thời gian thực không, và việc hardening cắt giảm được bề mặt tấn công (attack surface) ra sao qua những con số cụ thể?" |
| 5 | **Lab & Integration** | `workstream-5-lab-and-report.md` | "Bất kỳ ai lấy code về cũng tự dựng lại được y nguyên phòng lab chứ, và làm sao kết nối kết quả của 4 mảng kia thành 1 bài report + 1 bài thuyết trình mạch lạc?" |

Lời khuyên chân thành: trước tiên bạn hãy tập trung đào thật sâu mảng của riêng mình. Khi đã nắm chắc rồi, hãy dành chút thời gian đọc lướt cả 4 guide còn lại của đồng đội. Lúc cả nhóm cùng đứng trên bục bảo vệ đồ án, hiểu câu chuyện của nhau sẽ giúp tụi mình tung hứng và đỡ câu hỏi phản biện cực kỳ mượt.

---

## 5. Dựng phòng lab an toàn (ai cũng làm một lần đầu tiên)

Trước khi tung bất kỳ đòn tấn công nào, bạn cần một sân chơi an toàn để thoải mái thử nghiệm mà không sợ làm hỏng máy cá nhân hay vi phạm quy định an toàn thông tin. Phòng lab của nhóm mình là **một máy ảo Linux dùng-rồi-bỏ** chạy Docker Engine thật. Mọi thao tác khai thác **chỉ diễn ra bên trong máy ảo này** — tuyệt đối không đụng chạm tới máy thật bên ngoài, tài khoản cloud hay mạng của trường.

> **Khoan, trong repo đã có sẵn những gì rồi?** Chính thư mục `Final_pentest` bạn đang mở đã chuẩn bị sẵn toàn bộ "khung xương" cho bạn: `lab/` (chứa Dockerfile, Docker Compose và script cài đặt môi trường), `attacks/` (chứa code PoC tấn công), `defense/` (chứa cấu hình phòng thủ và kịch bản thí nghiệm), cùng `scripts/` (chứa script chạy tự động cả chuỗi). Bạn **không cần ngồi code lại từ đầu** — việc của bạn là kéo repo về, chạy thử, đọc hiểu từng dòng và nắm rõ cơ chế bên trong.

Tùy điều kiện máy tính hiện tại, bạn chọn một trong hai cách sau để bắt đầu:

**Cách A — Dùng máy ảo VM đã dựng sẵn (nhanh gọn nhất).** Nếu trong nhóm đã có sẵn file máy ảo VMware đi kèm repo, bạn chỉ việc mở máy ảo lên và SSH vào kiểm tra sức khỏe hệ thống:
```bash
# từ máy thật, SSH vào VM lab (tài khoản dùng-rồi-bỏ: lab / lab)
ssh lab@<ip-cua-vm>          # lấy <ip-cua-vm> bằng: vmrun getGuestIPAddress <file.vmx>
cd ~/Final_pentest
./lab/provision/setup.sh --status   # phải thấy mọi tool + 2 image đều OK
```

**Cách B — Tự dựng mới hoàn toàn từ code (rất khuyên dùng, và bắt buộc với bạn làm Workstream 5).** Vì 5 thành viên mỗi người ngồi một máy ở nhà riêng, cách làm việc chuẩn nhất là: chia sẻ code một lần qua GitHub private của nhóm, rồi mỗi bạn tự dựng một VM Ubuntu 22.04/24.04 sạch trên máy mình. Khi đã có VM Ubuntu mới, bạn chỉ cần chạy đúng 3 bước:
```bash
# Bước 1: lấy repo về (URL repo nhóm trên GitHub)
git clone https://github.com/wtd-vg/docker-security-lab.git Final_pentest && cd Final_pentest
# Bước 2: chạy script provisioning (cài Docker, scanner, Falco; build 2 image)
./lab/provision/setup.sh
# Bước 3: đăng xuất/đăng nhập lại 1 lần (để nhóm 'docker' có hiệu lực), rồi kiểm tra:
./lab/provision/setup.sh --status   # xác nhận READY trước khi tấn công bất cứ thứ gì
```
Script `setup.sh` được viết theo kiểu *idempotent* — nghĩa là lỡ mạng chập chờn làm đứt giữa chừng thì bạn cứ chạy lại lệnh đó bao nhiêu lần cũng an toàn, không sợ lỗi chồng chéo.

> **Bạn chưa cài máy ảo Linux bao giờ?** Đừng lo, cứ mở bảng hướng dẫn chi tiết ở file `README.md` ngay thư mục gốc của repo để chọn cách hợp với laptop của bạn nhất. Nhẹ nhàng nhất trên cả Windows, macOS lẫn Linux là dùng **Multipass** (chỉ tốn một dòng lệnh: `multipass launch 24.04 --disk 25G --memory 4G`), hoặc bạn có thể dùng **VMware/VirtualBox** quen thuộc, hay thuê máy ảo **cloud free-tier**.
>
> ⚠️ **Lưu ý cực kỳ quan trọng:** Các bài thoát container (escape) và giám sát bằng `Falco` đều can thiệp trực tiếp vào **Linux kernel thật**. Vì vậy bạn **đừng chạy mấy phần đó trên Docker Desktop** của Windows hay Mac nhé — Docker Desktop bọc một lớp máy ảo ẩn bên dưới với cấu hình kernel khác hẳn, chạy sẽ lệch kết quả so với đáp án chuẩn đấy. Mọi chi tiết về môi trường đã được ghi rõ trong `lab/provision/vm/README.md`.

**Quy tắc vàng trước khi bắt đầu "quậy":** Ngay khi lệnh `--status` báo READY xanh mướt, bạn hãy bỏ ra 10 giây chụp lại một bản snapshot đặt tên là `lab-ready`. Nhiều thí nghiệm leo quyền sẽ ghi đè hoặc phá cấu hình bên trong VM; có sẵn snapshot thì lỡ tay làm hỏng đâu, bạn chỉ mất một cú click để quay về trạng thái tinh tươm ban đầu:
```powershell
# trên máy Windows (VMware):
scripts\snapshot.ps1 -Vmx <đường-dẫn.vmx> -Name lab-ready
```

---

## 6. Xem trước "trailer" toàn bộ chuỗi tấn công trong 1 phút

Trước khi lặn sâu vào từng mảnh ghép riêng lẻ, hãy thử xem toàn bộ câu chuyện chạy từ đầu đến cuối một lần cho dễ hình dung (chỉ mất khoảng `~1 phút`). Cái hay của việc xem trước "trailer" này là bạn sẽ thấy ngay đích đến của cả nhóm, đồng thời script cũng tự động lưu lại bộ bằng chứng có gắn mốc thời gian để lát nữa bạn mở ra đọc dần:
```bash
cd ~/Final_pentest
./scripts/run-chain.sh vulnerable     # đòn tấn công
./scripts/run-chain.sh hardened       # y hệt mấy đòn đó nhưng trên stack đã harden
ls evidence/                          # mỗi lần chạy lưu ở đây, kèm 1 file SUMMARY.md
```

Chạy xong, bạn thử mở hai file `SUMMARY.md` nằm trong hai thư mục con của `evidence/` đặt cạnh nhau xem. Một bên là hệ thống lỏng lẻo bị xuyên thủng từng bước, một bên là hệ thống đã gia cố chặn đứng các mũi tấn công — chính sự tương phản trực quan đó là **xương sống** của bài report đấy! Lúc này bạn chưa cần hiểu *làm thế nào* từng đòn lại chạy được đâu; giải mã từng bí mật đó chính là phần thú vị đang chờ bạn ở các bài guide tiếp theo.

---

## 7. Nguyên tắc làm pentest tử tế (đọc một lần, giữ suốt dự án)

Làm bảo mật giỏi trước hết phải làm đúng luật và trung thực với khoa học. Cả nhóm mình thống nhất 4 nguyên tắc bất di bất dịch sau:

- **Giữ chặt phạm vi thử nghiệm (Scope):** Mọi mũi tấn công chỉ được nhắm vào duy nhất máy ảo lab của bạn. Tuyệt đối không quét dò (scan) hay thử nghiệm lên bất kỳ đâu khác — không mạng trường, không tài khoản cloud bên ngoài, và cũng không trêu laptop của nhau. Những con số bức tranh toàn cầu trong bài báo cáo (chẳng hạn *"trên Internet hiện có bao nhiêu Docker API đang mở hớ hênh"*) đều được trích dẫn từ **thống kê công khai** (báo cáo của Shodan/Censys) theo hướng **thu thập thụ động** — nhóm mình hoàn toàn không tự đi scan ngoài Internet.
- **Mọi mật khẩu và khóa bí mật trong lab đều là đồ giả:** Tài khoản `lab/lab`, các khóa AWS hay cặp SSH key nằm khuất trong image — tất cả đều là dữ liệu giả dùng-rồi-bỏ, được cố tình cài cắm vào đó để bạn tập tìm kiếm. Tất nhiên, đừng bao giờ mang những chuỗi mật khẩu mẫu này đi đặt cho tài khoản thật của bạn nhé.
- **Trung thực tuyệt đối với kết quả thực tế:** Nhiều bạn mới làm lab hay sợ: *"Chết rồi, sao đòn escape cũ này chạy trên kernel máy mình lại bị báo lỗi từ chối, có phải mình làm hỏng bài không?"*. Ngược lại hoàn toàn! Trong nghiên cứu bảo mật, nếu một kỹ thuật tấn công cũ bị cơ chế mặc định trên kernel mới chặn lại, thì **chính việc nó bị chặn là một phát hiện (finding) đắt giá**, chứ không phải thất bại. Hãy ghi nhận trung thực vào report kèm ảnh/log bằng chứng; tuyệt đối không gọt giũa hay bịa ra kết quả mà mắt mình chưa từng thấy trên terminal.
- **Mọi con số đưa vào report đều phải tái lập được:** Con số nào không ai trong nhóm chạy lại ra được thì dứt khoát không đưa vào báo cáo. Phần `"Đáp án tham khảo"` ở cuối mỗi bài đều trích từ một lần chạy thật trên môi trường chuẩn; kết quả của bạn hoặc sẽ khớp với nó, hoặc sẽ là cơ hội rất tốt để bạn truy tìm xem sự khác biệt môi trường nào đã tạo ra con số mới.

---

## 8. Từ điển bỏ túi (đọc lướt để không vấp thuật ngữ)

Tài liệu bảo mật container hay nhắc đi nhắc lại vài thuật ngữ tiếng Anh ở tầng hệ thống. Bạn đừng cố học thuộc lòng ngay — cứ đọc qua những hình ảnh ví von dưới đây để nắm cái hồn trước, lúc nào vào bài gặp lại mà quên thì quay về trang này tra cứu:

- **Namespace** — Tính năng của Linux kernel tạo cho mỗi tiến trình một "góc nhìn riêng biệt" về tài nguyên hệ thống (danh sách tiến trình PID, cây thư mục mount, card mạng, danh sách user...). Giống như đeo tấm che mắt cho ngựa đua để nó tưởng cả đường đua chỉ có mỗi mình nó vậy — đây là cơ chế chính tạo cảm giác container tách biệt khỏi máy thật.
- **cgroup (v1/v2)** — Không chỉ lo chuyện cân đong, giới hạn tài nguyên (ép container chỉ được xài bao nhiêu CPU, bao nhiêu RAM), `cgroup` còn giữ một vai trò sống còn với bài lab của mình: làm "chốt gác" kiểm soát **quyền truy cập thiết bị phần cứng (device)** như ổ đĩa thật. Đặc biệt lưu ý là Ubuntu 24.04 hiện đã chuyển sang dùng **cgroup v2** — sự thay đổi kiến trúc này sẽ trực tiếp quyết định đòn escape kinh điển nào còn hoạt động được và đòn nào đã hết thời.
- **Capability** — Bình thường quyền `root` trên Linux giống như một chiếc chìa khóa vạn năng mở được mọi cánh cửa trong tòa nhà. Để an toàn hơn, kernel bẻ nhỏ quyền lực tối cao đó thành hàng chục chiếc chìa khóa lẻ gọi là *capability* (ví dụ chìa `CAP_SYS_ADMIN` chuyên mở các thao tác quản trị hệ thống như `mount`). Mặc định Docker đã rút bớt khá nhiều chìa nguy hiểm khỏi tay container; lỗ hổng thường xuất hiện khi người vận hành lỡ tay trao trả lại một chiếc chìa quá quyền lực.
- **seccomp** — Tấm lưới lọc đứng ngay ở cửa ngõ lời gọi hệ thống (syscall) giữa tiến trình và kernel. Mặc định Docker áp sẵn một bản nội quy chặn khoảng `~44` syscall nhạy cảm, không cho tiến trình bên trong container tùy tiện gọi những hàm nguy hiểm xuống nhân hệ điều hành.
- **AppArmor / LSM** — Lớp kiểm soát truy cập bắt buộc (Mandatory Access Control) của Linux. Docker gắn mặc định profile `docker-default` để khóa chặt thêm một vòng nữa: quy định rõ tiến trình trong container không được phép đọc/ghi đè vào những đường dẫn hệ thống nhạy cảm nào.
- **`docker.sock`** — Cổng giao tiếp nội bộ (Unix socket) nối thẳng tới tiến trình Docker daemon trên máy chủ. Bạn cứ hình dung Docker daemon là người quản gia nắm quyền `root` tối cao trên máy thật: bất kỳ ai chạm tay được vào `docker.sock` là gửi được mệnh lệnh cho người quản gia đó — đồng nghĩa với việc nghiễm nhiên nắm quyền `root` trên host.
- **Docker API trên TCP 2375** — Vẫn chính là cánh cửa ra lệnh cho người quản gia ở trên, nhưng thay vì cất kỹ trong file socket nội bộ thì lại bị mở toang ra mạng qua cổng `2375` mà **không hề bật mã hóa TLS hay xác thực mật khẩu**. Hễ ai kết nối mạng chạm tới được cổng này là coi như dâng cả máy chủ cho họ.
- **distroless** — Trường phái đóng gói base image "tối giản tận xương tủy": bên trong **không có shell (`sh` hay `bash`), không có cả trình quản lý gói (`apt`, `apk`)**, chỉ giữ lại đúng ứng dụng và thư viện runtime tối thiểu để chạy. Cách này đạt một mũi tên trúng hai đích: vừa cắt phăng hàng trăm gói phần mềm thừa thãi vốn là ổ chứa CVE, vừa khiến kẻ tấn công dù có chiếm được lỗi RCE trên web cũng "bó tay" vì vào tới nơi chẳng có lấy một cái shell hay công cụ nào để xoay xở tiếp.

---

## 9. Hộp đồ nghề bạn sẽ gặp trong lab

Bạn sẽ được chạm tay vào những công cụ bảo mật container đang được giới chuyên môn dùng thực tế ngoài doanh nghiệp — và tin vui là `setup.sh` đã cài sẵn toàn bộ cho bạn rồi:

- **Nhóm soi cấu trúc image, trích xuất danh mục phần mềm (SBOM) & quét lỗ hổng:** **Trivy**, **Grype**, **Syft**, **dive**, và **Docker Scout**.
- **Nhóm giám sát và bắt quả tang hành vi bất thường lúc container đang chạy (runtime detection):** **Falco**.
- **Nhóm chấm điểm cấu hình an toàn theo chuẩn khuyến nghị:** **docker-bench-security**.

Bạn chưa cần tra cách dùng chúng ngay lúc này đâu; tới đúng bài cần công cụ nào, guide đó sẽ chỉ rõ vì sao ta chọn nó và cách đọc kết quả sao cho chuẩn.

---

**Bước tiếp theo dành cho bạn:** Giờ thì hít một hơi thật sâu và mở ngay file guide ứng với mảng của bạn ra nhé! Còn nếu bạn muốn tự mình khám phá nhiều mảng để hiểu trọn bức tranh, hãy đi lần lượt theo đúng thứ tự câu chuyện từ **Pillar 1 → Pillar 2 → Pillar 3** vì kiến thức phần trước sẽ làm bàn đạp rất êm cho phần sau. Cứ bình tĩnh làm từng bước một — chắc chắn bạn làm được!
