# Workstream 4 — Detection & Hardening

> **Câu hỏi của bạn trên sân khấu:** *"Mình có thật sự *thấy* được đòn tấn công không, và hardening có cắt được attack surface một cách đo đếm được không — cùng một đòn, trước vs sau?"*

Chủ mảng: ____________  ·  Công cụ: **Falco** (phát hiện runtime), **docker-bench-security** (CIS), stack **hardened**  ·  Bạn sở hữu: **6C (Falco coverage)** + **chạy-lại before/after**

Nếu ở ba mảng trước, cả nhóm đã đóng vai kẻ tấn công đi cậy từng cánh cửa của Docker, thì ở Workstream 4, bạn chính là người bước ra sân khấu trong vai người giữ thành (Blue Team). Sau khi khán giả vừa xem liên tiếp mấy màn chọc thủng container lấy quyền root máy thật, ai ngồi dưới cũng sẽ tự hỏi đúng câu hỏi sân khấu của bạn ở trên. Nhiệm vụ của bạn không phải là nói lý thuyết suông kiểu *"hãy cấu hình bảo mật cho tốt"*, mà là chứng minh bằng con số và thực nghiệm: chuông báo động có thật sự reo đúng lúc không, và tấm khiên phòng thủ có thật sự bẻ gãy được mũi giáo vừa dùng không.

Một lời khuyên nhỏ trước khi bắt đầu: đừng vội copy-paste lệnh cho xong để lấy kết quả. Ở mỗi bước thực hành bên dưới, bạn hãy đi chậm lại như đang tự khám phá — dừng vài giây đoán thử điều gì sắp xảy ra, chạy lệnh xem thực tế ra sao, lật nắp máy tìm hiểu *tại sao* nó hoạt động như vậy, mở file luật hoặc cấu hình ra đọc tận mắt, thử tháo bớt một mắt xích để xem chuyện gì đổi khác, rồi tập giải thích lại bằng lời của chính bạn. Nhớ để dành mục **D. Đáp án tham khảo** mở sau cùng nhé, tự mình thấy kết quả trước sẽ thú vị hơn rất nhiều!

---

## A. Bức tranh lớn — hiểu cái "tại sao" trước khi gõ lệnh

Hãy hình dung chuyện bảo vệ một ngôi nhà. Bạn luôn cần hai nửa phối hợp với nhau: **Ngăn chặn** (*Prevention / Hardening*) là lắp ổ khóa xịn, cất chìa khóa dự phòng dưới thảm, xây bít những lối đi phụ không cần thiết — tương ứng với việc dùng image tối giản, gỡ bớt `capabilities`, không gắn `socket` bừa bãi và cô lập mạng. Còn **Phát hiện** (*Detection*) là hệ thống cảm biến chuyển động và camera hành lang — lỡ kẻ gian vẫn lách qua được cửa trước thì chuông báo động lập tức hú vang. Một báo cáo pentest xuất sắc luôn trình bày trọn vẹn cả hai nửa này, và hay nhất là chỉ ra được rằng hệ thống phát hiện vẫn cứu nguy kịp thời ngay cả khi lớp ngăn chặn chưa hoàn hảo.

Vậy làm sao để lắp "camera" nhìn thấu vào bên trong hàng chục container mà không cần cài phần mềm gián điệp vào từng cái? Bí mật nằm ở kiến trúc cốt lõi của Docker: mọi container đều dùng chung nhân Linux (**kernel**) của máy chủ. Mỗi khi một chương trình trong container muốn chạy file thực thi, mở tài liệu hay tạo kết nối mạng, nó buộc phải đi qua "cửa hải quan" của kernel bằng các lời gọi hệ thống (**syscall**). **Falco** đứng canh ngay cửa hải quan đó (thông qua probe **eBPF** hiện đại), lắng nghe dòng chảy `syscall` theo thời gian thực rồi đối chiếu với bộ **luật (rules)**.

Khi mở một luật của Falco ra, bạn sẽ thấy ba phần rất dễ đọc: `condition` (điều kiện khi nào thì hú còi), `output` (ghi thông tin gì ra dòng cảnh báo), và `priority` (mức độ khẩn cấp). Để người viết không phải định nghĩa lại từ đầu những khái niệm cơ bản, các luật của chúng ta tái sử dụng nhiều **macro** dựng sẵn (như `spawned_process`, `container`, `open_read`) nằm trong `ruleset` chuẩn của Falco. Cũng vì đứng trên vai bộ khung này nên file luật riêng của nhóm chỉ nạp thành công *khi đi kèm* `ruleset` nền.

Mục tiêu của chúng ta là ánh xạ hệ thống báo động khớp vào từng mắt xích của chuỗi tấn công: mỗi bước kẻ tấn công đi trong container phải làm nổ ít nhất một (`≥1`) luật — từ lúc shell bất ngờ mọc lên trong container (RCE), công cụ dò thám (recon) khởi chạy, file nhạy cảm của máy thật bị mở đọc, `docker.sock` bị chạm vào, một container gắn ổ đĩa host được dựng lên, cho tới kết nối vươn ra cổng Docker API.

Nhưng điểm đắt giá nhất của mảng này nằm ở chỗ: **hệ thống phát hiện hoàn toàn có thể bị qua mặt — và chính pha "né" đó lại là một finding cực hay!** Hãy nhớ lại đòn thoát container bằng `debugfs` ở mảng trước. Thay vì đi đường chính ngạch mở file trên hệ thống tệp, `debugfs` thò tay đọc thẳng dữ liệu từ ổ đĩa thô (**block device**) của máy chủ — giống như kẻ trộm không mở phong bì mang tên `HOST_PROOF.txt`, mà tháo luôn mặt đĩa cứng ra soi từng rãnh từ tính. Ở tầng `syscall`, kernel **chưa bao giờ** thấy lệnh mở nào mang tên `HOST_PROOF.txt` cả! Bởi vậy, mọi luật chỉ chăm chăm canh *tên file* đều trượt sạch. Cách vá đúng chất kỹ sư phòng thủ (*detection engineering*) là đổi tư duy sang canh **hành động**: một container bình thường không có lý do gì được phép mở thiết bị đĩa thô cả. Trình bày được mạch truyện *"phát hiện lỗ hổng mù → giải thích cơ chế lách → viết luật vá"* luôn được hội đồng chấm điểm rất cao.

Sau khi đã thấy rõ đòn đánh qua mắt thần Falco, chúng ta sẽ dựng bức tường **Hardening** cụ thể bằng stack `hardened`, kết hợp đủ ba trụ cột từ các mảng trước:
- **Pillar 1 (Image):** dùng image `distroless` kết hợp chạy bằng user `non-root`.
- **Pillar 2 (Quyền hạn & Runtime):** thu hồi sạch quyền với `cap_drop: ALL`, bật `no-new-privileges`, ép hệ thống tệp gốc thành chỉ-đọc (`read_only`), chạy user `non-root`, và giữ lớp lọc `seccomp`/AppArmor.
- **Pillar 3 (Socket & Mạng):** tuyệt đối **không gắn socket thô** — thay bằng một **proxy lọc socket** đặt nằm riêng trên mạng `internal`. Bên cạnh đó, tầng daemon cũng có cấu hình cứng hóa trong `provision/daemon-hardened.json` (`userns-remap`, tắt `icc`, bật `live-restore`).

Để đo đạc độ cứng cáp ấy một cách khách quan, ta có hai thước đo bổ trợ nhau. Thứ nhất là **CIS Docker Benchmark** (chạy qua công cụ `docker-bench-security`), đóng vai trò như bảng kiểm tra sức khỏe tiêu chuẩn ngành cho cấu hình daemon, host, image và runtime. Điểm số trước/sau từ checklist này rất có uy tín, nhưng giấy khám sức khỏe tốt chưa chắc đồng nghĩa với việc đỡ được đòn thật. Vì thế, **thiết kế thí nghiệm cốt lõi (quyết định 7A)** của chúng ta là đem bắn **y hệt** chuỗi tấn công cũ vào thẳng stack `hardened`: giữ nguyên đầu vào, chỉ đổi cấu hình phòng thủ, rồi ghi nhận chính xác bước nào giờ đã gãy và *tại sao* nó gãy.

Trước khi bắt tay vào gõ lệnh, bạn có thể đảo mắt qua mấy file nguyên liệu chính trong repo để quen mặt chữ: `defense/detection/falco-rules.yaml` (cùng file README cạnh nó), `defense/hardening/README.md`, `lab/compose/hardened.yml`, và `lab/provision/daemon-hardened.json`.

---

## B. Làm từng bước (chạy trên VM lab)

### Bước 1 — Xác nhận Falco chạy và nạp luật của mình (làm nóng)

Trước khi diễn tập báo cháy, việc đầu tiên luôn là kiểm tra xem chuông báo cháy đã cắm điện và đã nạp đúng bộ luật của nhóm mình chưa. Không gì mất thời gian bằng việc ngồi tìm hiểu tại sao tấn công mãi không thấy alert, hóa ra chỉ vì Falco chưa đọc file luật! Bạn hãy khởi động lại dịch vụ Falco và kiểm tra nhanh dòng nhật ký nạp luật:

```bash
sudo systemctl restart falco-modern-bpf
sudo journalctl -u falco-modern-bpf -n 20 --no-pager | grep -i 'rules.d\|validation'
```

Nhìn vào kết quả trả về trên màn hình, bạn chỉ cần thấy dòng `/etc/falco/rules.d/dsl-lab-rules.yaml | schema validation: ok` là yên tâm — cảm biến eBPF đã thức giấc và bộ luật custom của nhóm đã vượt qua bước kiểm tra cú pháp gọn gàng. Màn khởi động thế là xong, giờ mình vào phần chính nhé!

### Bước 2 — Thí nghiệm 6C: Bật Falco theo dõi chuỗi tấn công và giải mã tiếng chuông

Khoan chạy lệnh tấn công ngay nhé. Bạn hãy lấy một mẩu giấy nháp (hoặc mở khung ghi chú), nhớ lại 6 bước diễn ra bên trong container của chuỗi tấn công hoàn chỉnh. Với **từng bước một**, hãy thử đoán trước xem Falco sẽ tóm gọn nó nhờ dấu hiệu gì: có shell lạ mọc lên? công cụ hệ thống bị gọi? ai đó mở `docker.sock`? hay file nhạy cảm trên máy chủ bị đọc? Cứ viết nhanh dự đoán của bạn ra trước — lát nữa đối chiếu với log thật bạn sẽ nhớ sâu hơn gấp bội.

Giờ thì bấm giờ (`START`), thả toàn bộ chuỗi tấn công vào bản `vulnerable`, chờ vài giây cho Falco ghi hết sự kiện xuống nhật ký, rồi thống kê xem những luật custom nào của nhóm (`DSL ...`) đã nổ:

```bash
cd ~/Final_pentest
START=$(date "+%Y-%m-%d %H:%M:%S")
./scripts/run-chain.sh vulnerable >/tmp/chain.out 2>&1
sleep 5
sudo journalctl -u falco-modern-bpf --since "$START" -o cat --no-pager > /tmp/falco.log
grep -oE 'DSL [A-Za-z/ -]+' /tmp/falco.log | sort | uniq -c | sort -rn   # đếm theo luật custom
grep -c 'raw disk device opened' /tmp/falco.log                          # luật raw-disk có bắt debugfs?
```

Bạn hãy nhìn bảng đếm số lần xuất hiện của từng luật vừa hiện ra và so với tờ giấy dự đoán ban đầu. Có bước nào lên tiếng đúng như bạn nghĩ không, và có bước nào bạn tưởng sẽ bị luật này bắt nhưng thực tế lại rơi vào luật khác (hoặc im bặt) không?

Tại sao bảng kết quả lại phân bổ như vậy? Bí quyết nằm ở chỗ Falco không hề hiểu khái niệm con người kiểu *"tệp tin `HOST_PROOF.txt` vừa bị đánh cắp"*. Thứ duy nhất Falco nhìn thấy dưới đáy hệ thống là **syscall thật** đi qua nhân Linux:
- Khi kẻ tấn công gọi shell hoặc công cụ dò thám, kernel xử lý syscall `execve` (khởi tạo tiến trình mới) → khớp ngay vào luật canh shell hoặc công cụ đáng ngờ.
- Khi tiến trình nói chuyện với Docker daemon qua socket, kernel thấy `connect` hướng tới file socket → nổ luật canh `docker.sock`.
- Khi bước thoát container mở trực tiếp đường dẫn nhạy cảm được gắn từ máy chủ, kernel thấy lệnh `open` vào đường dẫn đó → nổ luật `sensitive-file`.
- Còn khi `debugfs` thò thẳng xuống phân vùng ổ cứng, kernel bắt gặp lệnh `open` nhắm vào một block device dạng `/dev/sd*` → nổ luật `raw-disk`.

Nói ngắn gọn: mỗi dòng cảnh báo bạn thấy là kết quả của một luật khớp trúng một *mẫu syscall*, chứ không phải phép màu đoán tên một file cụ thể.

Để thấy tận mắt cơ chế này được viết thành câu chữ ra sao, bạn hãy mở file `defense/detection/falco-rules.yaml` lên đọc thử. Đừng ngại cú pháp YAML, nó gần như tiếng Anh đời thường thôi! Hãy lướt qua từng luật xem dòng `condition` của nó đang rình bắt hành vi gì, rồi dừng lại thật kỹ ở luật **`DSL Raw Disk Device Opened In Container`**. Bạn có để ý tại sao luật này lại soi *tên thiết bị ổ đĩa* (`/dev/sd*|/dev/nvme*|…`) thay vì đi tìm tên file bị đánh cắp không? Đó chính là bản vá nhóm thiết kế riêng để trị đòn tàng hình của `debugfs` đấy.

Giờ đến phần thú vị nhất của thí nghiệm này — tự tay tái hiện màn **"né → vá"** để lấy chất liệu kể chuyện trên sân khấu! Bạn hãy tạm thời **tắt** luật raw-disk đi bằng cách thêm dấu `#` (comment) khóa luật đó lại trong file ở thư mục `rules.d` (`/etc/falco/rules.d/dsl-lab-rules.yaml`), chạy `sudo systemctl restart falco-modern-bpf`, rồi kích hoạt lại riêng bước thoát bằng `debugfs`. Trước khi mở log, thử đoán xem: khi không còn luật raw-disk nữa, liệu luật `Sensitive Host File Read` của mình có đứng ra bắt thay được không?

Mở log ra xem, bạn sẽ thấy nó im phăng phắc! Luật đọc file nhạy cảm hoàn toàn mù trước đòn này, bởi `debugfs` đâu có gọi syscall *mở file* — nó *mở thiết bị ổ đĩa* rồi tự đọc cấu trúc dữ liệu thô bên trong. Bây giờ bạn hãy mở comment bật lại luật raw-disk, khởi động lại Falco và chạy lại một lần nữa: tiếng còi báo động lập tức vang lên! Chỉ với vài phút thử nghiệm đó, bạn vừa tự tay đi trọn vòng đời của một bài toán detection engineering thực thụ.

Trước khi chuyển sang bước tiếp theo, bạn hãy tự kiểm tra nhanh xem mình đã nắm chắc ba ý cốt lõi này để giải thích cho đồng đội chưa nhé: *Falco thực chất khớp cảnh báo dựa trên cái gì chứ không phải tên file? Tại sao đòn `debugfs` lại lọt qua mặt luật canh tên file? Và dòng `condition` nào đã khóa chặt lối đi vòng đó?*

### Bước 3 — Chạy-lại before/after: Đem mũi giáo cũ đâm thử vào tấm khiên hardened

Báo động kêu chuẩn rồi, nghĩa là kẻ trộm bước vào nhà là ta *thấy* ngay. Nhưng làm bảo mật thì không ai muốn chỉ ngồi nhìn camera xem trộm khuân đồ cả — ta muốn cánh cửa phải chặn đứng chúng ngay từ đầu! Đây chính là phần "đinh" thứ hai mà bạn làm chủ: bắn lại đúng chuỗi tấn công vừa rồi vào thẳng hệ thống `hardened` để đo xem mặt trận thay đổi ra sao.

Trước khi gõ lệnh, có một chi tiết cực hay dành cho bạn suy đoán: ứng dụng web bên trong bản `hardened` thực chất vẫn giữ **nguyên xi** lỗ hổng `command-injection` trong mã nguồn y hệt bản lỗi (chúng ta chưa hề sửa một dòng code nào của app!). Theo bạn, bước RCE (thực thi lệnh từ xa) chuyến này có còn chạy được nữa không? Nếu không, chính xác thuộc tính nào của container image đã làm tê liệt nó dù lỗ hổng phần mềm vẫn nằm nguyên ở đó?

Hãy chạy chuỗi kiểm thử trên bản `hardened` rồi đặt hai bản tóm tắt kết quả nằm cạnh nhau để kiểm chứng suy đoán của bạn:

```bash
./scripts/run-chain.sh hardened
cat evidence/run-hardened-*/SUMMARY.md
cat evidence/run-vulnerable-*/SUMMARY.md   # so cạnh nhau
```

Khi đặt hai file `SUMMARY.md` sát nhau, bạn sẽ thấy bức tranh đảo chiều hoàn toàn: ở bản `hardened`, từng bước tấn công đều dừng lại với kết luận thất bại kèm theo **lý do kỹ thuật** rất rõ ràng (chẳng hạn `"distroless: no /bin/sh"`, `"network isolation"`, hay `"POST=0 → 403"`).

Tại sao chưa vá code mà kẻ tấn công lại bó tay toàn tập? Hãy hình dung thân một con tàu lớn được chia thành nhiều khoang kín nước độc lập: dù vỏ tàu bên ngoài có bị thủng một lỗ, nước cũng không thể tràn sang nhấn chìm cả con tàu. Hardening không vá lỗi logic của ứng dụng, nhưng nó **thu nhỏ bán kính sát thương** (*blast radius*) theo ba lớp phòng thủ nối tiếp nhau:
1. **Lớp Image (`distroless`):** Lỗi `command-injection` vẫn xảy ra trong ứng dụng, nhưng khi đoạn mã lỗi cố gọi `/bin/sh` để chạy lệnh của hacker thì... bên trong image `distroless` **làm gì có `/bin/sh`** nào tồn tại! Giống như kẻ trộm thò tay qua khe cửa để gạt chốt nhưng bên trong cánh cửa trơn nhẵn không có chốt — đòn RCE lập tức bị vô hiệu hóa.
2. **Lớp Quyền hạn & Runtime:** Giả sử bằng cách thần kỳ nào đó kẻ tấn công không cần shell mà vẫn ép tiến trình chạy được mã độc trực tiếp trong bộ nhớ. Lúc ấy hắn cũng rơi vào một căn phòng trống trơn: không có bất kỳ capability nào (`cap=0`), chỉ là người dùng thường (`uid≠0`), và hệ thống tệp gốc bị khóa cứng chỉ-đọc (`rootfs ro`) — mọi nỗ lực leo thang đặc quyền trên máy chủ đều đụng tường.
3. **Lớp Socket & Mạng:** Giả sử hắn vẫn cố vươn tay tìm đường gọi Docker API để nhảy ra ngoài (pivot). Không hề có file `docker.sock` nào được gắn vào trong, còn chiếc socket proxy thì vừa bị **cô lập ở mạng riêng**, vừa đặt bộ lọc **allow-list** chặn mọi thao tác tạo mới — đường tẩu thoát cuối cùng cũng bị cắt đứt.

Ba lớp khiên này đứng hoàn toàn độc lập với nhau; lỡ một lớp bị xuyên thủng thì kẻ tấn công vẫn mắc kẹt trước hai lớp còn lại.

Để hiểu rõ những tấm khiên ấy được khai báo ngắn gọn thế nào trong thực tế, bạn hãy mở file `lab/compose/hardened.yml` và tự chỉ tay vào từng dòng cấu hình tạo nên ba lớp phòng thủ vừa nêu. Sau đó, hãy mở tiếp `scripts/run-chain.sh` tìm đọc nhánh `hardened`: để ý cách kịch bản *chứng minh* rạch ròi cả hai vế — vừa chứng minh "từ mạng của app không thể nào chạm tới proxy", vừa chứng minh "kể cả chạm tới mà gửi lệnh `POST` tạo container cũng bị chặn bằng mã lỗi `403`" thông qua cặp dấu hiệu `PROXY_REACHABLE` và `PROXY_ISOLATED`.

Nếu muốn cảm nhận rõ sức mạnh của phòng thủ nhiều lớp, bạn hãy thử làm một phép thử nhỏ: mở `lab/compose/hardened.yml`, tạm thời gỡ bỏ **đúng một** lớp duy nhất (ví dụ đổi image của web quay về `vuln-web` để trả lại `/bin/sh` cho hacker, nhưng vẫn giữ nguyên `cap_drop` và user `non-root`). Hãy đoán xem bước tấn công nào sẽ "sống lại" và nó sẽ gục ngã ở bước kế tiếp nào, rồi chạy thử để kiểm chứng! (Thử xong nhớ trả lại cấu hình `hardened.yml` như cũ nhé). Chính trải nghiệm nhỏ này sẽ giúp bạn tự tin trả lời hội đồng khi bị hỏi xoáy: *"Nếu ngay bước đầu distroless đã chặn mất RCE rồi, làm sao nhóm biết mấy lớp phía sau thật sự có tác dụng?"*

Cuối bước này, hãy thử nhẩm lại ba câu hỏi tự kiểm: *Vì sao cùng một lỗ hổng code mà đòn RCE lại chết đứng? Ba lớp phòng thủ độc lập ở đây là gì? Và nếu kẻ tấn công phá được một lớp thì đã đủ sức chiếm quyền máy chủ chưa?*

### Bước 4 — Chấm điểm daemon bằng CIS docker-bench (nhẹ nhàng khép lại phần lab)

Sau khi đã chứng minh thực lực phòng thủ bằng chính đòn đánh thật, chúng ta sẽ chạy thêm công cụ kiểm toán cấu hình theo chuẩn CIS để có một bảng điểm khách quan, đúng chuẩn ngôn ngữ của giới bảo mật doanh nghiệp. Trước khi bấm Enter, bạn hãy thử đoán nhanh trong đầu 2 mục cảnh báo `WARN` mà bạn nghĩ một máy ảo lab thông thường dễ bị nhắc nhở nhất:

```bash
sudo bash defense/hardening/docker-bench/docker-bench-security.sh 2>/dev/null | tee /tmp/bench.txt | grep -E '^\[(WARN|PASS|INFO)\]' | head -40
```

Lướt qua 40 dòng kết quả đầu tiên với các nhãn `[PASS]`, `[WARN]` và `[INFO]`, bạn hãy để ý xem những hạng mục nào đã chuyển sang xanh (`PASS`) nhờ cấu hình của stack `hardened`, và những mục `WARN` nào ở tầng hệ điều hành / Docker daemon vẫn còn bỏ ngỏ mà ngoài đời thực bạn hoàn toàn có thể tinh chỉnh tiếp được.

---

## ⚠️ Bẫy thường gặp

Trong lúc làm lab cũng như khi đứng thuyết trình trước hội đồng, rất nhiều bạn hay vấp phải 6 nhầm lẫn kinh điển dưới đây — bạn lưu ý trước để tránh mất điểm đáng tiếc nhé:

- **Đánh đồng chuyện "Falco thấy" với "Falco chặn":** Ở chế độ mặc định, Falco giống như chiếc chuông báo trộm chứ không phải cửa cuốn tự sập — nó chỉ *ghi nhận và báo động*, hoàn toàn không chặn lệnh hay giết tiến trình độc hại. Khi viết báo cáo hay trả lời câu hỏi, hãy dùng chuẩn từ **"phát hiện"**, đừng lỡ lời nói Falco "ngăn chặn" đòn tấn công.
- **Kiểm tra cú pháp (validate) lẻ một file luật rồi hoang mang vì lỗi `"undefined macro"`:** Nếu bạn chỉ đưa mỗi file luật riêng của nhóm cho Falco kiểm tra, nó sẽ báo lỗi không hiểu các macro nền như `container` hay `spawned_process`. Hãy luôn kẹp cả bộ luật gốc đi trước trong cùng một câu lệnh: `sudo falco --validate /etc/falco/falco_rules.yaml --validate /etc/falco/rules.d/dsl-lab-rules.yaml`.
- **Cố viết luật soi tên file để bắt container escape:** Như màn vượt rào của `debugfs` đã chỉ rõ, các kỹ thuật đọc thẳng thiết bị thô sẽ lách qua mọi luật canh tên file nhạy cảm. Tư duy viết luật bền vững là bắt **hành động bất thường** (như container tự ý mở thiết bị đĩa cứng), chứ không chỉ canh cái tên tệp tin.
- **Vội vàng khẳng định "coverage 100% đảm bảo tuyệt đối" chỉ dựa vào bảng đếm alert:** Số lượng cảnh báo thu được có thể xê dịch nhẹ giữa các lần chạy tùy nhịp độ xử lý của kernel và bộ đệm sự kiện. Cách diễn đạt trung thực, chuẩn mực nhất là: *"Mọi bước tấn công trong container đều kích hoạt ≥1 alert trong các lần chạy thực nghiệm của nhóm"*, đừng hứa hẹn kiểu "đảm bảo bắt 100%".
- **Ngộ nhận rằng dùng `distroless` là đã vá xong lỗ hổng ứng dụng:** Hoàn toàn không phải! Lỗ hổng `command-injection` vẫn nằm nguyên trong code của app; `distroless` chỉ cất hết `/bin/sh` và công cụ hệ thống đi khiến kẻ tấn công không có bàn đạp để khai thác lỗ hổng ấy thành shell mà thôi.
- **Xem bảng điểm `docker-bench` là bằng chứng phòng thủ duy nhất:** `docker-bench` thực chất là bài kiểm tra đối chiếu cấu hình (checklist), không phải phép thử tấn công thực chiến. Nó rất hữu ích làm thước đo tham chiếu, nhưng luôn phải đặt đi đôi với bằng chứng chạy-lại (`before/after`) chuỗi exploit thật.

---

## C. Câu hỏi suy ngẫm (trả lời bằng lời của mình)

Khi đã chạy xong toàn bộ thực nghiệm trên máy, bạn hãy gập terminal lại và thử tự trả lời 6 câu hỏi dưới đây bằng ngôn ngữ tự nhiên của chính mình — đây cũng chính là những câu hỏi mà giảng viên hay hỏi xoáy nhất trong buổi bảo vệ:

1. Đi dọc theo từng bước của chuỗi tấn công, những luật nào (do nhóm tự viết hay có sẵn của Falco) đã lên tiếng? Nhìn tổng thể bức tranh phát hiện, khúc nào lưới canh gác của nhóm đang rất dày và khúc nào còn mỏng?
2. Hãy kể lại thật gãy gọn cơ chế "tàng hình" của đòn `debugfs`: ở tầng `syscall`, Falco thực chất nhìn thấy những gì, vì sao một luật soi đường dẫn file lại bó tay, và chính xác dòng `condition` nào đã vá kín kẽ hở đó?
3. Giữa *phát hiện* và *ngăn chặn* đối với kịch bản thoát container qua `docker.sock`: giả sử bị buộc chỉ được chọn đầu tư vào một thứ duy nhất, bạn sẽ chọn bên nào và vì sao? Liệu câu trả lời của đội Ứng cứu sự cố (SOC/IR) có khác với góc nhìn của đội Kỹ sư nền tảng (Platform Team) không?
4. Ứng dụng web ở stack `hardened` vẫn mang trong mình **đúng** lỗi `command-injection` đó nhưng đòn RCE lại bị bẻ gãy hoàn toàn. Thuộc tính nào đã tạo nên khác biệt ấy, và điều này dạy chúng ta bài học gì giữa chuyện *"vá lỗi phần mềm"* với chuyện *"thu nhỏ bán kính sát thương"*?
5. Chiếc socket proxy ở bản `hardened` vừa (a) bị cách ly mạng khiến container ứng dụng không chạm tới được, lại vừa (b) từ chối mọi yêu cầu `POST`. Tại sao chúng ta lại phải khóa *cả hai* chốt này cùng lúc — mỗi chốt đang đỡ cho kịch bản rủi ro nào mà chốt kia không gánh thay được?
6. Một bên là bảng điểm chuẩn hóa của `docker-bench`, một bên là kết quả bắn lại chuỗi exploit thực tế (`before/after`). Theo bạn, bằng chứng nào có sức thuyết phục mạnh hơn, và vì sao đem trình bày *cả hai cạnh nhau* lại tạo ra hiệu ứng tốt nhất?

---

## 🎯 Thử thách tự-giải (không có lời giải sẵn — chỉ gợi ý)

Nếu bạn đã làm chủ hoàn toàn các bước trên và muốn có thêm điểm nhấn đột phá cho phần trình bày của riêng mình, hãy thử sức với hai bài toán mở dưới đây. Sẽ không có đáp án chép sẵn đâu — nhưng cảm giác tự mình giải được sẽ cực kỳ đã!

**Thử thách 1 — Tự đóng vai Red Team đánh vào bộ luật của chính mình.**
Bộ luật hiện tại bắt rất trọn vẹn kịch bản chuẩn trong lab, nhưng ngoài đời không có bộ luật nào là hoàn hảo. Bạn hãy thử thực hiện **một** kỹ thuật chiếm quyền máy chủ mà bộ luật hiện tại **KHÔNG** hề báo động (tự tìm ra một "điểm mù" — *blind spot*). Sau đó, hãy viết luật mới để vá điểm mù ấy và chứng minh Falco giờ đã tóm gọn nó.
- *Gợi ý:* Bạn có thể thử hướng dùng `nsenter` kết hợp `--pid=host` (như ở Thử thách WS3), hoặc kỹ thuật ghi đè vào `/proc/sys/kernel/core_pattern`, hoặc mở một dạng shell không gắn `tty`. Hãy quan sát xem những `syscall` sinh ra lúc đó có lọt qua kẽ hở của các luật hiện có không.
- *Tự kiểm:* Trước khi thêm luật — bước tấn công đó nổ đúng `0` alert; sau khi nạp luật mới — nổ `≥1` alert. Vậy là bạn đã có thêm cặp câu chuyện "né → vá" thứ hai do chính tay mình khám phá!

**Thử thách 2 — Biến tiếng chuông cảnh báo thành hành động đáp trả tự động.**
Thay vì chỉ để Falco ghi dòng chữ cảnh báo nằm yên trong file log, bạn hãy thử nối một alert nguy hiểm (chẳng hạn hành vi mở `docker.sock` từ trong container) tới một phản ứng tự động — như ghi ra file cảnh báo khẩn, bắn tín hiệu webhook, hoặc tự động dừng ngay container vi phạm — thông qua `falcosidekick` hoặc cơ chế output program.
- *Gợi ý:* Tìm hiểu cấu hình `program_output` của Falco hoặc dựng `falcosidekick`, rồi kiểm thử bằng cách chạy lại riêng bước khai thác socket.
- *Tự kiểm:* Đảm bảo hành động phản ứng kích hoạt gọn gàng đúng `1` lần khi alert nổ (tránh bẫy lặp vô hạn!). Đừng quên viết thêm 2 câu bàn luận sắc sảo về con dao hai lưỡi của tự động hóa: rủi ro *false positive* (báo động nhầm) ngoài đời thực có thể vô tình giết nhầm `workload` quan trọng đang phục vụ khách hàng ra sao.

---

## D. Đáp án tham khảo (mở sau khi đã làm B & C)

*Số liệu đo thực tế trên VM lab: Docker 29.10.2, Falco 0.45.x (modern-eBPF), cgroup v2.*

- **Thí nghiệm 6C — độ phủ (coverage) của bộ luật custom trong một lần chạy `vulnerable`** (số đếm có thể lệch nhẹ qua mỗi lần chạy):

  | Luật custom | Số lần | Bước nó phủ |
  |---|---:|---|
  | DSL Shell In Container | 9 | 02 RCE (shell mọc trong `dsl-web`) |
  | DSL Suspicious Tool In Container | 6 | 03a/03b công cụ recon & escape (`lsblk`, `debugfs`, …) |
  | DSL Docker Socket Opened In Container | 4 | 04b socket bị mount/mở (`dsl-socket`, `dsl-api`) |
  | DSL Sensitive Host File Read In Container | 3 | escape API/socket đọc `/host/root/HOST_PROOF.txt` |
  | **DSL Raw Disk Device Opened In Container** | 2 | 03b `debugfs` đọc `/dev/sda1` (đòn né đã vá) |
  | DSL Host-Mounting/Privileged Container Launched | 1 | khởi container bind-host |

  **Các luật built-in có sẵn của Falco cũng đồng thời xác nhận:** `"Debugfs launched in a privileged container"` (×2), `"Detected AWS credentials search activity"` (×1, bắt trúng lệnh `grep` lúc recon đi lùng chuỗi khóa `AKIA…`), và `"Shell … with an attached terminal"` (×1). **Kết luận gọn: mọi bước diễn ra bên trong container đều kích hoạt ≥1 luật custom của nhóm; riêng bước recon đứng từ phía host cũng được một luật built-in bắt gọn.**

  **Tóm tắt câu chuyện né → vá:** Trước khi bổ sung luật canh đĩa thô, đòn thoát bằng `debugfs` đã **né** thoát hoàn toàn khỏi luật `DSL Sensitive Host File Read` (vốn chỉ canh theo tên file), bởi vì `debugfs` mở trực tiếp thiết bị khối `/dev/sda1` chứ không gọi lệnh mở file thông thường. Sau khi nhóm viết thêm luật **`DSL Raw Disk Device Opened In Container`** (đặt điều kiện bắt hành vi container mở `/dev/sd*|/dev/nvme*|/dev/dm-*|/dev/mapper/*`) đồng thời bổ sung `debugfs` và `dd` vào danh mục công cụ đáng ngờ, đòn đánh này đã bị *chính bộ luật riêng của nhóm* bắt gọn **2 lần** — hoàn toàn chủ động chứ không còn phụ thuộc vào luật built-in nữa.

  **Hai lưu ý trung thực về bảng coverage (để khỏi nói quá trên sân khấu):**
  - Luật `DSL Host-Mounting/Privileged Container Launched` chỉ bắt khi ai đó khởi container bằng **client dòng lệnh** (`docker`/`runc`) có chuỗi `/:/host` hoặc `--privileged` ngay trong cmdline — nên con số "1" ở trên là của kịch bản dùng docker CLI (ví dụ qua `docker.sock`). Còn **chuỗi tấn công chính lại tạo container bind-host thẳng qua Docker API** (không hề gọi lệnh CLI), nên luật này *không* nổ cho chuỗi chính. May là bước đó vẫn bị luật `DSL Sensitive Host File Read` tóm gọn ngay khi container mới đọc `/host/root/HOST_PROOF.txt`. Vì vậy khi thuyết trình, đừng khẳng định luật host-mounting "bắt được mọi kiểu khởi container".
  - Có thêm một luật nữa *đúng là có nổ* nhưng nhóm để ngoài bảng: `DSL Outbound Docker API Connection` (mức NOTICE) sẽ kêu lên khi container web mở kết nối tới `api-exposed:2375` trong chuỗi chính. Do nó chỉ ở mức NOTICE nên nhóm thống kê riêng; khi chạy thật bạn sẽ thấy nó hiện trong log (số lần tùy mỗi lần chạy).

- **Chạy-lại before/after (cùng một chuỗi tấn công, đặt lên stack `hardened`):**

  | Bước | Vulnerable | Hardened |
  |---|---|---|
  | Image recon | lộ secret; ~1550 HIGH CVE (Trivy) | **không secret**; CVE ít hơn nhiều |
  | RCE app | `uid=0` (shell chạy) | **DENIED** — distroless không `/bin/sh`; `docker exec /bin/sh` cũng fail, nhưng `/healthz` vẫn trả lời (app sống, injection trơ) |
  | Enum quyền | `CapEff`=mọi caps, thấy `/dev/sda` host | **least privilege** — `CapEff=0000000000000000`, uid 1000, Seccomp bật, NoNewPrivs=1, root fs `ro`, **không thấy block device host** |
  | Escape socket/API | docker.sock + 2375 → root host | proxy **không chạm được từ mạng app** (internal `proxynet`) **và** `POST /containers/create` → **403** (allow-list `POST=0`) |

  **Cách đọc và bình luận bảng này:** Ứng dụng chạy trên bản `hardened` *vẫn còn nguyên lỗi trong code* (cùng lỗ hổng injection đó), nhưng phòng thủ vẫn chiến thắng thuyết phục nhờ **gỡ bỏ shell để kẻ tấn công không còn chỗ thực thi lệnh, gỡ bỏ đặc quyền để chặn đường leo thang, và gỡ bỏ socket thô để khóa chặt bàn đạp pivot**. Tư duy *"thu nhỏ bán kính sát thương theo từng lớp"* chính là luận điểm xương sống của toàn bộ phần phòng thủ.

- **Kết quả chấm điểm `docker-bench`:** Trên stack `hardened`, bạn có thể kỳ vọng `PASS` ở phần lớn các hạng mục kiểm tra tầng runtime, và còn lại một số cảnh báo `WARN` ở tầng host hoặc daemon chưa can thiệp tới (ví dụ cấu hình auditing hệ thống, `live-restore`, hay `userns-remap` trừ phi bạn đã áp thêm cấu hình `daemon-hardened.json`). Hãy sử dụng bảng điểm này như một thước đo chuẩn ngành đáng tin cậy để củng cố lập luận, chứ không xem nó là bằng chứng duy nhất.

> **Ghi chú trung thực:** Độ phủ cảnh báo của Falco (coverage) **không đồng nghĩa** với việc Falco *ngăn chặn* được cuộc tấn công. Falco làm nhiệm vụ báo động; ở cấu hình mặc định nó không chặn hành vi. Số đếm từng luật cũng có thể xê dịch nhẹ tùy lần chạy và tùy phiên bản kernel. Khi viết báo cáo hay thuyết trình, hãy trình bày chuẩn xác là *"mọi bước đều kích hoạt ≥1 alert trong các lần chạy thực nghiệm của mình"*, tuyệt đối không tuyên bố *"đảm bảo phát hiện 100%"*.

---

## E. Nâng cao (tùy chọn)

Nếu bạn vẫn còn dư thời gian và muốn đào sâu thêm để lấy điểm cộng ấn tượng với hội đồng:

- Thử áp dụng cấu hình cứng hóa cho chính Docker daemon trong `provision/daemon-hardened.json` (kích hoạt `userns-remap`), sau đó chạy chấm lại `docker-bench` để định lượng xem điểm số cải thiện thêm bao nhiêu mục.
- Tự tay sinh một **seccomp profile siết chặt** đo ni đóng giày cho ứng dụng (xem hướng dẫn chi tiết trong `defense/hardening/README.md`) và demo trực tiếp cảnh nó chặn đứng một `syscall` mà ngay cả profile mặc định của Docker vẫn đang cho phép lọt qua.

---

## F. Bàn giao cho người viết report/slide (workstream 5)

Khi hoàn tất phần việc của mình, bạn hãy đóng gói gọn gàng 4 mảnh ghép sau gửi sang cho đồng đội phụ trách tổng hợp báo cáo và slide ở Workstream 5 nhé:

- **2–3 câu chốt ngắn gọn, súc tích** trả lời trực diện cho câu hỏi sân khấu ở đầu tài liệu.
- **Bảng thống kê độ phủ 6C** đi kèm đoạn kể chuyện phát hiện điểm mù `debugfs` rồi viết luật khâu vá ("né → vá" — đây chắc chắn sẽ là một slide cực kỳ nổi bật của cả nhóm).
- **Bảng đối chiếu `before/after`** trên cùng chuỗi đòn đánh, ghi rõ kết quả kèm **lý do kỹ thuật** chặn đứng ở từng bước.
- **Một dòng tóm tắt điểm số `docker-bench`** (so sánh trước và sau khi lên `hardened`) kèm lời lưu ý rõ ràng rằng bảng điểm này đóng vai trò *bổ sung* chứ không thay thế bằng chứng bắn lại exploit thực tế — và đừng quên gửi kèm kết quả **Thử thách 1** nếu bạn đã chinh phục thành công!
