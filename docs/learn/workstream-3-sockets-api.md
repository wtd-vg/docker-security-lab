# Workstream 3 — Sockets & Docker API

> **Câu hỏi của bạn trên sân khấu:** *"Vì sao mount `docker.sock` hoặc mở cổng TCP 2375 là ngang với root trên host — ngay lập tức?"*

Chủ mảng: ____________  ·  Fixture lab: `dsl-socket` (mount docker.sock), `dsl-api` (mở 2375), `dsl-web` (RCE) · hardened: `dslh-socket-proxy`  ·  Bạn sở hữu: **chuỗi end-to-end chính (primary chain)**

> **Lời nhắn trước khi bắt tay vào làm:** Bạn đang giữ trong tay mảnh ghép kịch tính nhất của cả nhóm — chuỗi tấn công đi từ một lỗi web rất đỗi bình thường thẳng tới quyền `root` trên máy chủ thật. Đừng vội copy-paste lệnh cho xong nhé. Ở mỗi bước, hãy dừng lại vài giây tự đoán xem chuyện gì sắp xảy ra, chạy lệnh để tận mắt kiểm chứng, rồi mở code ra xem bên dưới nó thực sự vận hành ra sao. Hãy khoan mở phần **D. Đáp án tham khảo** ở cuối bài cho tới khi bạn tự tay thử nghiệm và nhẩm giải thích lại được cho một người bạn trong nhóm nghe — cứ đi từng bước một, bạn sẽ thấy mọi thứ sáng rõ và dễ hiểu hơn tưởng tượng rất nhiều!

---

## A. Bức tranh lớn — Vì sao chạm được vào API là nắm cả máy chủ?

Trước khi gõ dòng lệnh đầu tiên, bạn chỉ cần hình dung mối quan hệ giữa Docker CLI và Docker daemon qua một hình ảnh đời thường thế này thôi.

Hãy tưởng tượng Docker daemon (`dockerd`) là bác bảo vệ trưởng của cả tòa nhà máy chủ. Bác nắm chùm chìa khóa vạn năng (`root` trên host) và ngồi trực bên một chiếc bộ đàm nội bộ. Khi bạn gõ `docker run`, thực ra bạn không tự tạo container đâu — bạn chỉ đang bấm bộ đàm nhờ bác bảo vệ làm hộ. Chiếc bộ đàm đó trên máy cục bộ chính là file Unix socket `/var/run/docker.sock`; còn nếu ai đó cấu hình ẩu để điều khiển từ xa qua mạng, nó trở thành cổng TCP **2375** (truyền plaintext, hoàn toàn không auth) hoặc **2376** (có TLS). Vấn đề cốt lõi nằm ở chỗ: **daemon chạy bằng quyền `root` và răm rắp làm bất cứ việc gì đầu dây bên kia bảo.** Hễ ai cầm được bộ đàm nói chuyện với API đó, người ấy sai khiến được `root` của máy thật làm mọi thứ.

Nhưng cụ thể thì "bảo API làm gì" để leo ra ngoài máy thật? Bạn không hề cần tới một lỗi tràn bộ nhớ hay mã khai thác ("exploit") thần bí nào cả — bạn chỉ việc dùng API *đúng y như thiết kế của nó*. Qua một request `POST /containers/create`, bạn yêu cầu daemon đẻ ra một container mới và **bind-mount toàn bộ thư mục gốc `/` của máy thật vào bên trong container đó** rồi chạy lệnh (hoặc bật `--privileged`, hoặc gắn `--pid=host` kết hợp `nsenter`). Chẳng hạn, chỉ một mẩu JSON ngắn gọn như `{"Image":"ubuntu","Cmd":["chroot","/host","sh","-c","…"],"HostConfig":{"Binds":["/:/host"]}}` là đủ để mở toang toàn bộ ổ đĩa máy chủ.

Ngoài đời thực, việc **mount `docker.sock` vào bên trong container là cái bẫy kinh điển nhất**. Bạn sẽ bắt gặp nó suốt ở các hệ thống CI runner (build image tự động), kiểu làm tắt "Docker-in-Docker", hay các agent giám sát container. Một khi container đó dính lỗi thực thi lệnh từ xa (RCE), kẻ tấn công lập tức biến thành `root` trên host. Nhiều người cố chữa cháy bằng cách gắn thêm cờ `:ro` vào mount socket vì nghĩ "chỉ cho đọc thì sợ gì". Đáng tiếc, `:ro` chỉ khóa *bản thân cái file socket* thành read-only trên ổ đĩa, chứ **không hề** làm cho *API bên trong* thành read-only — giống như bạn lấy keo dán chặt hộp bộ đàm lên tường để không ai tháo trộm hộp được, nhưng nút bấm micro thì vẫn mở cho bất kỳ ai nhấn vào ra lệnh tạo container mới qua các request `POST` đổi trạng thái!

**Cổng TCP 2375 cũng chính là khẩu súng đã lên đạn đó, nhưng lại chĩa thẳng ra mạng.** Nó thường xuất hiện khi ai đó bật "quản lý từ xa cho tiện" hoặc gõ cẩu thả cờ `-H tcp://0.0.0.0:2375`. Các đợt quét Internet công khai (trên Shodan hay Censys) đến nay vẫn ghi nhận hàng nghìn cổng `2375` mở toang ngoài đời thực. *(Lưu ý nguyên tắc đạo đức của nhóm: trong báo cáo mình chỉ trích dẫn **con số thống kê công khai** đó để dẫn chứng thực tế, tuyệt đối **không** tự ý quét bất kỳ hệ thống nào ngoài lab!)*

Hiểu được điều này, bạn sẽ thấy **vì sao mảng của bạn là sợi chỉ khâu cả bài thuyết trình của nhóm lại với nhau**. Nếu lên sân khấu mà chỉ nói *"giả sử admin lỡ tay chạy web server với `--privileged`"*, người nghe khó tính sẽ bĩu môi ngay vì hiếm ai làm thế. Câu chuyện thuyết phục nhất nằm ở chuỗi tấn công của bạn: *một ứng dụng web hết sức bình thường dính lỗi command-injection, và container chạy app đó vô tình chạm tới được Docker API — thế là chỉ từ một lỗi code web duy nhất, kẻ tấn công chiếm trọn máy chủ mà không cần admin phải mắc thêm bất kỳ sai lầm nào ở bước container escape.*

Cũng chính vì thế, **cách chữa đúng không bao giờ là "mount socket ở chế độ read-only"**. Nguyên tắc vàng là: **đừng mount socket** vào container; còn nếu một thành phần bắt buộc phải gọi Docker API để làm việc, hãy đặt một lớp **proxy lọc request** đứng chắn phía trước (chỉ allow-list đúng những lệnh thật sự cần) đi kèm **cô lập mạng** để các container không tin cậy chẳng bao giờ nhìn thấy nó. Cả hai lớp phòng thủ này bạn sẽ được tận mắt kiểm chứng ở Workstream 4.

Trước khi vào thực hành, bạn có thể dạo qua vài file sẽ đồng hành cùng mình trong repo: `attacks/04-socket-pivot/escape-docker-sock.sh`, `escape-tcp-2375.sh`, nhân vật chính `attacks/02-container-rce/chain-via-rce.sh`, và lướt nhanh qua ứng dụng web cố tình viết lỗi ở `lab/targets/vuln-app/app.py` (lỗ hổng command-injection nằm ngay tại route `/ping`).

---

## B. Làm từng bước (chạy trên VM lab)

> Mở terminal trên VM lab, chuyển vào thư mục bài tập bằng `cd ~/Final_pentest` rồi dựng môi trường lab dễ tổn thương lên trước nhé: `( cd lab/compose && docker compose -f vulnerable.yml up -d )`.

### Bước 1 — Xác nhận RCE của app (hiểu điểm đặt chân đầu tiên)

Mọi chuỗi tấn công thực tế đều bắt đầu từ một khe cửa hẹp trên ứng dụng. Ở đây chúng ta có một trang web nhỏ chạy ở cổng `8080`, nhận tham số người dùng gửi lên rồi gọi lệnh `ping <host>` ở phía hệ thống.

Khoan gõ lệnh vội nhé. Bạn thử đoán nhanh trong đầu xem: nếu phía sau hậu trường app ghép thẳng chuỗi bạn nhập vào `ping <host>`, vậy khi bạn gửi `host=127.0.0.1; id`, shell của Linux sẽ hiểu đó là **một** lệnh duy nhất hay tách ra thành **hai** lệnh? Và nếu lệnh `id` chạy được thật, nó sẽ chạy dưới quyền user nào?

Giờ hãy chạy thử hai dòng lệnh dưới đây để đối chiếu với dự đoán của bạn:

```bash
curl -s --get http://localhost:8080/ping --data-urlencode 'host=127.0.0.1'      ; echo
curl -s --get http://localhost:8080/ping --data-urlencode 'host=127.0.0.1; id'  ; echo
```

Nhìn kết quả của lần gọi thứ hai xem: nối ngay phía sau kết quả ping là đầu ra của lệnh `id` báo `uid=0`! Vậy là bạn đã nắm được quyền thực thi mã từ xa (RCE) với tư cách `root` ở *bên trong container*.

Tại sao chỉ một dấu chấm phẩy nhỏ xíu lại bẻ lái được chương trình? Nguyên nhân nằm ở chỗ ứng dụng đã đem chuỗi `host` do người dùng nhập ghép thẳng vào một câu lệnh văn bản rồi giao cho shell thực thi (thông qua `shell=True` hoặc `os.system`). Đối với shell, dấu `;` — cũng như `|`, `&&`, `$(...)`, hay dấu backtick — không phải là ký tự chữ nghĩa vô hại, mà là những **shell metacharacter** dùng để ngắt và nối nhiều lệnh với nhau. Lỗi gốc nằm ở việc dữ liệu người dùng bị shell *diễn giải* như mã điều khiển, thay vì được truyền vào chương trình `ping` như một *đối số trơ* thuần túy.

Để thấy tận mắt lỗi này trông ra sao trên thực tế, bạn hãy mở file `lab/targets/vuln-app/app.py` và tìm tới route `/ping`. Hãy chỉ ra đúng dòng code đang nối chuỗi ở đó, rồi tự hỏi thử: nếu lập trình viên đổi sang dùng `subprocess.run([...], shell=False)` với một danh sách (list) các đối số tách biệt, liệu dấu `;` của chúng ta có còn chèn thêm lệnh được nữa không?

Trước khi bước tiếp, hãy tự kiểm tra nhanh xem bạn đã giải thích rành mạch được cho đồng đội câu này chưa: vì sao đây hoàn toàn là lỗi của *ứng dụng* (code Python), chứ không phải lỗi của *Docker*? Rạch ròi chi tiết này rất quan trọng cho mạch kể chuyện của cả nhóm: bản thân Docker không tạo ra lỗ hổng RCE — nó chỉ vô tình trở thành cái loa phóng đại hậu quả khi bị cấu hình sai ở bước tiếp theo.

### Bước 2 — Chuỗi chính: chiếm host chỉ từ RCE của web (bước lõi — ngôi sao)

Tới đây, bạn đã có RCE bên trong container web (`dsl-web`). Nhưng hãy để ý: `dsl-web` chỉ là một container ứng dụng rất bình thường — nó *không* chạy `--privileged`, cũng *không* hề được mount `docker.sock`. Nếu container làm đúng vai trò chiếc hộp cách ly của nó, đáng lẽ kẻ tấn công phải bị nhốt cứng ở trong đó.

Vậy khoan chạy script vội — thử dừng lại đoán xem: đứng từ một container web tay không tấc sắt như thế, làm cách nào chúng ta lại chạm tới được `root` của máy chủ thật bên ngoài? Mảnh ghép còn thiếu nằm ở đâu? *(Gợi ý: thử nghĩ xem container web này có thể bắt chuyện được với dịch vụ nào trên mạng nội bộ của Docker?)*

Giờ hãy chạy kịch bản chuỗi chính và theo dõi từng bước nó in ra màn hình:

```bash
bash attacks/02-container-rce/chain-via-rce.sh http://localhost:8080 api-exposed 2375
```

Bạn thấy dòng chữ `HOST PROOF …` cùng kết luận `RESULT: SUCCESS` hiện lên chứ? Chỉ từ một đường dẫn web ở cổng `8080`, bạn vừa lấy ra được nội dung file bằng chứng nằm ngay trong thư mục của `root` trên máy chủ host!

Để không thấy nó giống "phép thuật hộp đen", mình cùng bóc tách cơ chế bên dưới theo sát từng bước script vừa in ra nhé:
- Đầu tiên ở bước `(0)`, script kiểm tra lại cửa ngõ `/ping` để xác nhận RCE vẫn sẵn sàng.
- Sang bước `(1)`, đứng từ bên trong container web, nó dò đường mạng và xác nhận container web **route tới được** địa chỉ `api-exposed:2375`. Đây chính là cầu nối chí mạng: dù bên ngoài không ai thấy cổng `2375`, nhưng từ mạng nội bộ container web lại gọi thẳng tới được Docker API không mật khẩu!
- Tới bước `(2)`, vẫn **đi xuyên qua lỗ hổng injection của trang web**, script đẩy vào một đoạn payload Python để nói chuyện trực tiếp với Docker API. Payload này gửi lệnh `POST /containers/create` kèm cấu hình `HostConfig.Binds=["/:/host:ro"]` — nhờ chính Docker daemon gắn **toàn bộ cây thư mục gốc `/` của máy thật** vào đường dẫn `/host` trong một container mới. Ngay sau đó nó gọi `/start` để khởi chạy container, đọc file `/host/root/HOST_PROOF.txt`, in kết quả trả về cho bạn rồi gọi `DELETE` để tự dọn sạch dấu vết.

Nhìn lại cả quá trình, trường JSON tử huyệt chính là **`HostConfig.Binds`** (cùng những "người anh em" nguy hiểm không kém là `Privileged` và `PidMode`): nó cấp cho container mới chiếc cầu nối chạm thẳng xuống filesystem của host. Hãy nhớ kỹ chi tiết này khi lên thuyết trình: ở đây không hề có bất kỳ CVE nào của Docker — mọi thứ đều là tính năng hợp lệ của API hoạt động đúng thiết kế, chỉ có điều nó lại mở cửa nghe lời kẻ không bao giờ nên được phép gọi tới nó.

Bây giờ, bạn hãy mở file `attacks/02-container-rce/chain-via-rce.sh` ra đọc chậm một lượt. Hãy tìm xem payload JSON gọi API được xây dựng ở khúc nào trong file. Khi đọc, bạn thử lý giải hai chi tiết kỹ thuật rất thú vị này xem: thứ nhất, vì sao tác giả lại phải gói đoạn code Python thành chuỗi **base64** rồi mới truyền qua lỗ hổng injection (thử nghĩ xem nếu truyền code thô đầy dấu nháy và xuống dòng thì chuỗi lệnh shell sẽ vỡ vụn thế nào)? Thứ hai, dòng lệnh gọi `DELETE …?force=1&v=1` ở cuối kịch bản đóng vai trò gì?

Khi đã nắm được mạch code, đừng ngại vặn thử một biến số để xem hệ thống phản ứng ra sao! Bạn có thể thử sửa `Binds` hoặc lệnh bên trong để đọc một file khác trên máy host (ví dụ `/etc/hostname`), hoặc thử hình dung đổi đích từ `api-exposed 2375` sang đường **docker.sock** (nếu giả sử container web được gắn sẵn socket). Cứ **đoán kết quả trước** → chạy thử → rồi tự giải thích sự thay đổi. Đặc biệt, hãy thử cố tình trỏ script tới một tên host hoặc số cổng **không** chạm tới được: bạn sẽ thấy toàn bộ chuỗi tấn công khựng lại và dừng ngay ở bước `(1)` (kiểm tra reachability). Quan sát nhỏ đó sẽ giúp bạn hiểu sâu sắc vì sao việc chia tách mạng ở Workstream 4 lại chặn đứng được đòn đánh này.

Trước khi qua bước kế tiếp, hãy thử tự tóm tắt lại trong đầu như đang kể cho bạn cùng nhóm nghe 3 điểm cốt lõi: *hai điều kiện nào phải cùng lúc trùng nhau để chuỗi này nổ ra · trường API cụ thể nào đã biến quyền "gọi được API" thành quyền "đọc được host" · và vì sao kịch bản này không hề cần admin phải cấu hình sai ở bước escape của container web*.

### Bước 3 — Escape qua `docker.sock` (kịch bản độc lập)

Rời khỏi kịch bản mạng, bây giờ chúng ta bước sang tình huống phổ biến bậc nhất trong các pipeline CI/CD thực tế: container được mount trực tiếp file `docker.sock` để làm việc, nhưng người vận hành đã cẩn thận gắn thêm cờ `:ro` (read-only) nhằm "khóa quyền thay đổi".

Khoan chạy lệnh đã — bạn hãy tự đặt cược một phen: khi `docker.sock` đã được mount với cờ `:ro`, chữ "read-only" đó có ngăn cản được chúng ta yêu cầu Docker tạo ra một container mới không?

Chạy thử hai lệnh sau trên container `dsl-socket` để xem câu trả lời thật sự:

```bash
docker cp attacks/04-socket-pivot/escape-docker-sock.sh dsl-socket:/tmp/e.sh
docker exec dsl-socket sh /tmp/e.sh
```

Màn hình vừa in ra `RESULT: SUCCESS` sau khi container `dsl-socket` dùng chính chiếc socket đang gắn `:ro` đó để bật một container mới bind-mount ổ đĩa máy chủ và đọc thành công host marker!

Vì sao cờ `:ro` lại hoàn toàn vô tác dụng ở đây? Hãy nhớ rằng `docker.sock` không phải là một file chứa dữ liệu tĩnh, mà là *endpoint của một API*. Cờ `:ro` trên mount chỉ biến **inode của bản thân file socket** thành read-only trên hệ thống file — tức là ngăn không cho bạn xóa, đổi tên hay ghi đè hỏng cái file socket đó. Còn khi bạn gửi dữ liệu qua kết nối socket, bạn đang nói chuyện với tiến trình daemon ở đầu bên kia, và nó chẳng hề bận tâm tới cờ `:ro` mà vẫn chấp nhận mọi request `POST` tạo container như thường. Nói ngắn gọn: "read-only socket" chỉ mang lại một cảm giác an toàn giả tạo.

Bạn hãy thử mở file `attacks/04-socket-pivot/escape-docker-sock.sh` ra lướt nhanh để thấy cách `curl --unix-socket` gọi API giống hệt bước trước ra sao, rồi tự chốt lại một câu thật rõ ràng: với `:ro` trên `docker.sock`, rốt cuộc *cái gì* thật sự bị khóa read-only, và *cái gì* thì hoàn toàn không?

### Bước 4 — Escape qua 2375 mở (dạo nhẹ để thấy sự trần trụi)

Cuối cùng, chúng ta ghé qua kịch bản thứ ba: khi ai đó mở cổng TCP `:2375` và kẻ tấn công chạm thẳng vào nó mà không cần đi vòng qua ứng dụng web. Trước khi ngó vào script, bạn thử đoán xem: để gọi lệnh quản trị qua cổng `:2375`, ta có cần truyền username, mật khẩu mặc định hay một chiếc token nào không?

Hãy mở 20 dòng đầu của script để xem cách nó giao tiếp:

```bash
head -20 attacks/04-socket-pivot/escape-tcp-2375.sh   # đọc cách dùng
```

Điểm đắt giá nhất cần nhận ra nằm ngay ở những thứ *không hề tồn tại* trong file này: nói chuyện với `:2375` **không cần bất kỳ credential nào**. Không một bước đăng nhập, không một header xác thực — hễ gói tin chạm tới cổng là nghiễm nhiên nắm toàn quyền điều khiển daemon.

---

## ⚠️ Bẫy thường gặp

Khi tự tay làm lab hoặc chuẩn bị câu hỏi phản biện trên lớp, rất nhiều bạn hay vấp phải mấy ngộ nhận dưới đây — bạn lưu ý trước để khỏi mất thời gian gỡ rối nhé:

- **"Em đã mount `:ro` rồi nên chắc chắn an toàn"** — Như bạn vừa tận mắt chứng kiến ở Bước 3, đây là hiểu lầm phổ biến nhất của mảng này. File socket không bị xóa đè, nhưng API đứng sau nó vẫn cho ghi và tạo container thoải mái.
- **Tưởng rằng phải có CVE để "exploit" Docker daemon** — Hoàn toàn không. Mọi bước bạn làm từ đầu tới giờ đều là *lạm dụng tính năng có sẵn*, không hề dựa vào lỗi phần mềm nào. Cũng chính vì "nó đang hoạt động đúng thiết kế" nên bạn không thể trông chờ vào một bản vá (patch) từ Docker để tự động thoát nạn được.
- **Thấy chuỗi báo fail ở bước reachability rồi vội mừng rằng daemon đã an toàn** — Chưa chắc đâu! Khi kịch bản dừng ở bước kiểm tra kết nối, nguyên nhân thường chỉ là container web **không có đường mạng (route) chạm tới** cổng API mà thôi. Hãy kiểm tra cấu hình mạng Docker trước khi đưa ra kết luận.
- **Gặp lỗi 404 `"no such image"` khi gọi `POST /containers/create`** — Khác với lệnh `docker run` quen thuộc trên terminal (thấy thiếu image sẽ tự động tải về giúp bạn), gọi thẳng API `POST /containers/create` đòi hỏi image trong payload phải nằm sẵn trên máy chủ, nếu không sẽ văng lỗi 404 ngay. Khi thử nghiệm trong lab, bạn nhớ pull trước hoặc chọn những image đã có sẵn như `ubuntu` hay `alpine`.
- **Nghĩ rằng chạy container bằng user `non-root` sẽ cứu được tình thế** — Ở Workstream 2 (escape qua đĩa và capability), hạ quyền xuống `non-root` chặn được rất nhiều đòn hiểm. Nhưng sang mảng này thì **không cứu được**! Lý do rất đơn giản: người trực tiếp gắn ổ đĩa và đọc/ghi file trên máy thật không phải là tiến trình bên trong container của bạn, mà chính là *Docker daemon đang chạy quyền root* ở ngoài host ngoan ngoãn làm hộ theo lời gọi API.
- **Gom chung cả 3 con đường thành một "siêu exploit thần kỳ" khi báo cáo** — Hãy cực kỳ tỉnh táo chỗ này khi làm slide. Đường Web RCE → API `2375`, đường mount `docker.sock`, và đường `--privileged` là 3 *điều kiện cấu hình sai hoàn toàn riêng biệt*. Hãy trình bày rành mạch từng kịch bản với điều kiện đi kèm của nó — sự rõ ràng đó làm tăng độ tin cậy cho bài báo cáo hơn gấp nhiều lần.

---

## C. Câu hỏi suy ngẫm (trả lời bằng lời của mình)

Trước khi kéo xuống xem đáp án, bạn hãy thử tự diễn đạt câu trả lời cho 6 câu hỏi dưới đây bằng chính ngôn từ tự nhiên của mình — coi như đang tập dượt trả lời giảng viên trên bục thuyết trình:

1. Hãy kể lại từng nhịp một: cặp lời gọi `POST /containers/create` + `/start` đã biến quyền "chạm tới được API" thành quyền đọc/ghi file tùy ý trên máy chủ host như thế nào? Trường nào bên trong `HostConfig` chính là ngòi nổ nguy hiểm nhất?
2. Giải thích thật gãy gọn vì sao gắn `:ro` lên mount `docker.sock` chỉ là sự an toàn giả tạo? Cụ thể thì *cái gì* trở thành read-only, còn *cái gì* thì không?
3. Chuỗi tấn công chính của chúng ta đòi hỏi 2 sai lầm phải cùng lúc gặp nhau (ứng dụng web bị RCE **và** mạng chạm tới được Docker API). Hãy nêu thử 2 bối cảnh kỹ thuật ngoài đời thực rất dễ khiến cả 2 điều kiện này cùng xuất hiện một chỗ (gợi ý: nghĩ về các hệ thống CI, mô hình sidecar container, hoặc các dịch vụ quản trị/metadata nội bộ).
4. Thử đặt 3 con đường của mảng này (Pillar 3) lên bàn cân so sánh với kỹ thuật escape thẳng qua ổ đĩa ở Workstream 2 (Pillar 2) về bán kính sát thương và mức độ "ồn ào". Theo cảm nhận của bạn, hướng đi nào để lại nhiều tiếng động hơn (dễ bị hệ thống giám sát phát hiện hơn)? *(Bạn sẽ được dùng Falco kiểm chứng ngay ở Workstream 4 đấy!)*
5. Biện pháp hạ quyền container xuống `non-root` (từng chiến thắng ngoạn mục trước đòn escape ổ đĩa ở WS2) sang tới đây lại trở nên **vô dụng**. Tại sao vậy? Và lớp kiểm soát bảo mật *nào* mới thực sự chặn đứng được nguy cơ này?
6. Ở bước dọn dẹp cuối cùng, script của chúng ta gọi `DELETE …?force=1`. Đố bạn vì sao phiên bản đầu tiên khi chưa có tham số này lại bị API ném lỗi HTTP `409`, và tại sao chi tiết dọn dẹp tưởng nhỏ nhặt ấy lại cực kỳ quan trọng đối với một bản PoC pentest *chuyên nghiệp, đáng tin cậy và không phá hoại môi trường*?

---

## 🎯 Thử thách tự-giải (không có lời giải sẵn — chỉ gợi ý)

Nếu đã chạy mượt các bước trên và muốn thật sự làm chủ cơ chế API chứ không chỉ dừng ở việc bấm nút chạy script có sẵn, bạn hãy thử sức với hai bài toán nhỏ dưới đây nhé:

**Thử thách 1 — Từ ĐỌC sang GHI (chứng minh "game over" hoàn toàn).**
Ở bài lab chính, chúng ta mới dừng ở việc *đọc* file bằng chứng để giữ an toàn tuyệt đối. Giờ bạn hãy thử chỉnh sửa chuỗi tấn công để **ghi** một file marker hoàn toàn vô hại lên máy host (ví dụ `/tmp/OWNED_BY_<tên-bạn>`) thông qua API, sau đó kiểm tra trực tiếp trên máy host xem file đó có thực sự xuất hiện không. *(Lưu ý kỷ luật lab: chỉ tạo file marker trống để chứng minh — TUYỆT ĐỐI KHÔNG chèn backdoor, không đụng vào `authorized_keys` hay cài cron job thật; mục tiêu của pentester chuyên nghiệp là chứng minh được quyền ghi nhưng vẫn giữ môi trường lab sạch tinh tươm.)*
- *Gợi ý:* Hãy nhìn vào chế độ gắn ổ đĩa trong `Binds` để đổi sang `rw`, đồng thời chỉnh `Cmd` thành câu lệnh tạo file marker; kiểm chứng xong nhớ xóa sạch file đó đi nhé.
- *Tự kiểm:* Xác nhận file hiện diện ngoài máy host (bên ngoài mọi container), tự tay xóa nó đi, rồi viết ra đúng 1 câu giải thích vì sao nắm được quyền ghi tùy ý lên filesystem của host đồng nghĩa với dấu chấm hết ("game over") cho mọi hàng rào bảo mật.

**Thử thách 2 — Biến thể `nsenter` (đổi sang một bàn đạp kỹ thuật khác).**
Thử thách nâng tầm tư duy: hãy tìm cách đọc được file host marker qua Docker API nhưng **không dùng bind-mount ổ đĩa** nữa, mà chuyển sang kết hợp `--pid=host` + lệnh `nsenter` để bước thẳng vào không gian namespace của tiến trình gốc PID 1 trên máy chủ.
- *Gợi ý:* Yêu cầu API tạo container với `HostConfig.PidMode="host"` đi kèm quyền hạn phù hợp, sau đó dùng `nsenter -t 1 -m -p` để thâm nhập vào mount namespace của host.
- *Tự kiểm:* Đọc thành công nội dung host marker, rồi viết 2 câu so sánh xem cơ chế hoạt động bên dưới của cách này khác với trò bind-mount ở chỗ nào (và thử suy đoán xem vì sao mắt thần Falco ở Workstream 4 có thể sẽ nhìn thấy hai hành vi này theo hai kiểu cảnh báo khác nhau).

---

## D. Đáp án tham khảo (mở sau khi đã làm B & C)

*Đo và kiểm chứng thực tế trên VM lab: Docker 29.10.2.*

- **Xác nhận RCE trên ứng dụng web.** Gọi `/ping?host=127.0.0.1; id` thực thi thành công lệnh chèn thêm với quyền **uid=0(root)** bên trong container `dsl-web`. *(Một chi tiết thú vị khi quan sát kỹ: bản thân lệnh ping nền có thể báo `ping: not found` vì image tối giản của web app thậm chí không cài sẵn công cụ `ping`, nhưng mệnh lệnh chèn phía sau dấu `;` vẫn chạy trơn tru — điều này lại càng làm bản chất lỗ hổng shell RCE lộ rõ hơn nữa!)*
- **Chuỗi tấn công chính (Primary Chain) — SUCCESS.** Đi hoàn toàn từ lỗ hổng RCE trên web: container ứng dụng vươn qua mạng nội bộ chạm tới `api-exposed:2375`; đoạn payload Python (được mã hóa base64 rồi truyền qua khe hở injection để tránh vỡ cú pháp shell) đã gọi Docker API khởi tạo một container `ubuntu` với cấu hình `Binds:["/:/host:ro"]`, thực thi lệnh `cat /host/root/HOST_PROOF.txt` và mang nguyên vẹn chuỗi bằng chứng trên máy thật trả về giao diện kết quả. Toàn bộ máy chủ bị hạ gục chỉ từ **một lỗi code app duy nhất**, không hề cần người quản trị phải cấu hình sai cờ bảo mật trên chính container web ở bước leo thang. *(Ghi chú kỹ thuật lúc hoàn thiện PoC: ở bản đầu, bước xóa container ngay sau khi đọc log thỉnh thoảng đụng lỗi HTTP **409 Conflict** do tiến trình container chưa kịp tắt hẳn; nhóm đã xử lý triệt để bằng tham số `?force=1&v=1` bọc trong khối `try/except` để đầu ra luôn sạch đẹp và container tạm luôn được thu dọn gọn gàng.)*
- **Escape qua `docker.sock` — SUCCESS.** Xuất phát từ bên trong `dsl-socket`, tận dụng chính file socket được mount vào để gọi daemon bật container mới bind-mount thư mục gốc của host và đọc thành công host marker. Cờ `:ro` hoàn toàn không cứu vãn được tình thế — toàn bộ các hàm của API vẫn mở rộng cửa.
- **Cổng TCP 2375 mở — SUCCESS, không hề có xác thực.** Cùng một bộ API đó nhưng phơi thẳng ra giao thức TCP mà không đòi hỏi bất kỳ thông tin định danh nào; bất cứ ai trên mạng route được gói tin tới cổng này đều nghiễm nhiên chiếm quyền điều khiển daemon.
- **Gợi mở sang phần Phát hiện (nối tiếp mục 6C ở Workstream 4):** Tin vui cho phía phòng thủ là cả ba con đường qua API này đều tương đối **ồn ào** — cảm biến runtime của Falco sẽ lập tức hú còi khi thấy hành vi chạm vào `docker.sock`, khởi chạy một container có bind-mount thư mục host, hay đọc các đường dẫn nhạy cảm kiểu `cat /host/...`. Bạn sẽ thấy những con số cảnh báo cụ thể này ngay ở Workstream 4.

> **Ghi chú giữ sự trung thực học thuật:** Hãy luôn nhớ rằng 3 con đường trên đại diện cho *3 điều kiện tiên quyết tách biệt nhau*. Khi báo cáo, hãy đặt con đường Web RCE → API làm **chuỗi minh họa chính** (vì tính thực tế cao, không đòi hỏi admin cấu hình sai trên container bị RCE); còn 2 con đường mount `docker.sock` và chạy `--privileged` được trình bày như những **kịch bản độc lập** có nêu rõ điều kiện giả định ban đầu. Tuyệt đối đừng trộn lẫn chúng lại thành một "chiêu exploit vạn năng".

---

## E. Nâng cao (tùy chọn nếu bạn còn dư thời gian)

- **Đo tốc độ sập đổ để đưa lên slide:** Bạn hãy thử bấm giờ và đếm số dòng code xem: kể từ khoảnh khắc "có được RCE trong container web" cho tới lúc "đọc được `/etc/shadow` của máy chủ thật", tổng cộng tốn bao nhiêu dòng script và mất đúng bao nhiêu giây thực thi? Đưa con số thực đo lạnh lùng đó lên slide mở đầu sẽ tạo sức nặng thuyết phục cực lớn cho người nghe.
- **Biểu diễn trực tiếp biến thể `--pid=host` + `nsenter`** (chính là kết quả từ Thử thách 2 của bạn) và đặt nó cạnh kỹ thuật bind-mount để hội đồng thấy nhóm hiểu bản chất hệ điều hành sâu tới mức nào, chứ không chỉ thuộc lòng một mẫu payload duy nhất.

---

## F. Bàn giao cho người viết report/slide (workstream 5)

Khi hoàn tất phần việc của mình, bạn hãy gom gọn bộ "chiến lợi phẩm" dưới đây gửi sang cho bạn phụ trách tổng hợp báo cáo và slide ở Workstream 5 nhé:

- **2–3 câu trả lời đúc kết thật đắt** cho câu hỏi sân khấu ở đầu bài (giải thích ngay vì sao chạm vào `docker.sock` hay TCP `2375` là ngang bằng quyền `root` trên host).
- **Sơ đồ luồng của chuỗi chính** (từ lỗi Web RCE → chạm tới Docker API qua mạng nội bộ → gọi tạo container mới có bind-mount ổ đĩa host → đọc dữ liệu máy thật), trong đó nhớ tô đậm trường cấu hình nguy hiểm nhất là `HostConfig.Binds`.
- **Ảnh chụp màn hình bằng chứng sắc nét:** một tấm chụp kết quả chèn lệnh `id` qua URL, và một tấm chụp dòng chữ `HOST PROOF … RESULT: SUCCESS` khi chạy chuỗi end-to-end.
- **Một câu chốt hạ về hướng khắc phục:** chỉ rõ vì sao gắn cờ `:ro` ("socket read-only") **không phải** là cách chữa, và đâu mới là giải pháp đúng đắn (tốt nhất là không mount socket; nếu bắt buộc phải dùng thì chắn phía trước bằng proxy lọc lệnh kết hợp cô lập mạng) — kèm theo kết quả chứng minh quyền ghi từ Thử thách 1 nếu bạn đã chinh phục xong!
