# Workstream 5 — Lab, Hiệu năng & Tổng hợp báo cáo

> **Câu hỏi dành cho bạn khi thuyết trình:** *"Một bạn khác có thể dựng lại lab từ mã nguồn của nhóm không? Sau khi gia cố, web có còn hoạt động đúng và phản hồi nhanh như trước không?"*

Người thực hiện: ____________  ·  Phần việc phụ trách: **kiểm tra tính tái lập**, **đo hiệu năng web (6D)**, **tích hợp** và **phụ trách tổng hợp báo cáo và slide** (do *nhóm tự viết*, bằng **tiếng Anh**)

Nhìn bảng phân công, có thể bạn sẽ hơi chạnh lòng. Bốn bạn kia được thử RCE, leo thang đặc quyền qua `debugfs` hay dùng Falco để phát hiện hành vi bất thường. Còn mình thì chỉ dựng lab và ghép báo cáo thôi sao?

Thật ra, bạn phụ trách **việc kết nối các phần của đồ án**. Bốn mảng kia dù hay đến mấy mà không thể chạy lại trên máy khác, hoặc mỗi người viết một kiểu rời rạc như bốn bài tập nhỏ ghép vội, thì hội đồng sẽ khó thấy được mối liên hệ giữa các kết quả. Bạn giúp cả nhóm trình bày công trình nghiên cứu sao cho người khác có thể dựng lại lab, kiểm chứng kết quả và hiểu từng con số góp phần làm sáng tỏ luận điểm chung như thế nào.

Mảng này ít "lệnh tấn công" hơn nhưng lại rèn tư duy làm nghề rất sát thực tế. Để tránh làm theo hướng dẫn một cách máy móc, ở mỗi bước dưới đây, bạn hãy dừng lại một chút để đoán xem chỗ nào dễ gặp lỗi, tự tay chạy trên máy sạch để kiểm chứng, mở script ra tìm hiểu cách hoạt động rồi tập giải thích lại thật gãy gọn cho đồng đội. Cứ đi từng bước một, bạn sẽ dần nắm chắc cả quy trình nhé.

---

## A. Bức tranh lớn bạn cần nắm vững (để tự tin giải thích cho cả nhóm)

### 1. Lab-as-code — vì sao câu "trên máy em vẫn chạy mà" không có giá trị?

Trong nghiên cứu bảo mật, một kết quả mà người khác không thể tái lập được thì chưa được coi là bằng chứng — nó mới chỉ là lời kể miệng. Vì vậy, thay vì cài đặt thủ công rồi quên mất mình đã sửa tệp nào, nhóm mô tả toàn bộ môi trường bằng mã nguồn và các tệp cấu hình lưu ngay trong repo (`lab/`, `scripts/`, `attacks/`, `defense/`). Cách làm này gọi là **lab-as-code**.

Bạn cần kiểm chứng xem quy trình *"`git clone` → chạy đúng 1 script → có ngay môi trường lab giống hệt của nhóm"* có đúng 100% không.

### 2. Mã nguồn và cấu hình đã có sẵn — bạn không cần viết lại từ con số 0

Nếu bạn đang băn khoăn *"Mình có phải tự viết toàn bộ mã nguồn cho lab này không?"* thì cứ yên tâm nhé. Mã nguồn dùng chung nằm ngay trong repo `Final_pentest` bạn đang mở trước mặt. Mọi thứ đã được chuẩn bị đầy đủ, không ai trong nhóm phải viết lại hạ tầng từ đầu cả.

Bạn có thể bắt đầu bằng cách xem từng thư mục và script trong repo dùng để làm gì:
- `lab/images/` chứa 2 Dockerfile (một bản đầy lỗ hổng, một bản đã gia cố).
- `lab/compose/` chứa 2 stack tương ứng để khởi động từng môi trường lab.
- `lab/provision/setup.sh` lo toàn bộ khâu cài đặt công cụ và cấu hình Docker daemon.
- `attacks/` chứa trọn bộ script khai thác (PoC 01→04).
- `defense/` chứa các thí nghiệm đo đạc phòng thủ (6A/6B/6C/6D + hardening).
- `scripts/run-chain.sh` là kịch bản tự động chạy xuyên suốt chuỗi tấn công từ đầu đến cuối.

Các workstream cùng nghiên cứu một hệ thống dưới **5 góc nhìn khác nhau**, thay vì tách thành 5 bài lab riêng lẻ.

### 3. Viết báo cáo sao cho người đọc theo được lập luận của nhóm

Khi mới viết báo cáo pentest, chúng ta rất dễ sa vào việc liệt kê các thao tác theo kiểu *"Em chạy tool A ra kết quả X, chạy tool B ra kết quả Y, gõ lệnh Z lấy được root."* Chỉ sau vài trang, người đọc sẽ khó theo dõi vì chưa rõ các kết quả này liên quan đến nhau như thế nào.

Bạn hãy hình dung mình đang trình bày bằng chứng để bảo vệ một lập luận trước tòa. Một báo cáo thuyết phục cần có **đúng một luận điểm xuyên suốt** — *"Vì container thực chất là một tiến trình trên Linux, nhóm mình có thể kiểm chứng cách cấu hình sai ở ba lớp lần lượt làm mất tác dụng của các cơ chế cách ly, từ đó đánh giá khả năng khai thác và đo hiệu quả phòng thủ ở từng lớp"* — rồi dùng bảng số liệu, log và bằng chứng do nhóm tự thu thập khi chạy thử để bảo vệ luận điểm đó.

### 4. Gắn lab với sự cố có thật (2024–2026) và ranh giới đạo đức

Tại sao một bài lab chạy trên máy ảo lại đáng để người nghe quan tâm? Các cơ chế cách ly mà nhóm bạn tìm hiểu trong lab cũng liên quan đến nhiều vấn đề bảo mật trong thực tế giai đoạn 2024–2026. Có thể kể đến lỗ hổng thoát container ở tầng runtime runc **"Leaky Vessels" CVE-2024-21626**, hàng loạt CVE của BuildKit, lỗi **AuthZ bypass Docker Engine CVE-2024-41110**, vụ cài backdoor trong **xz-utils CVE-2024-3094** (một ví dụ về rủi ro trong chuỗi cung ứng phần mềm khi sử dụng base image) và các khuyến cáo bảo mật mới trong giai đoạn 2025–2026. Hiện **`agy` đang tìm hiểu và trích dẫn nguồn** cho từng vụ việc. Bạn hãy dựa vào các ghi chép có nguồn rõ ràng đó để giải thích mối liên hệ với kết quả của nhóm. Tuyệt đối đừng tự suy diễn hay bịa chi tiết CVE mà không có trích dẫn.

Tương tự, nếu nhóm muốn thêm số liệu về mức độ phơi nhiễm trong thực tế (**pillar D tùy chọn** — ước tính có bao nhiêu máy trên thế giới đang để lộ Docker API ra Internet), hãy lấy con số từ **các báo cáo công khai của Shodan/Censys** kèm nguồn và ngày công bố rõ ràng. Nhóm cần tuân thủ nguyên tắc sau đây: **chỉ tra cứu báo cáo công khai, tuyệt đối không tự quét (scan) bất kỳ hệ thống nào trên Internet.**

### 5. Trung thực học thuật — phân biệt tài liệu hỗ trợ với phần nhóm cần tự viết

Bộ lab và loạt bài hướng dẫn này giúp nhóm bắt đầu nhanh hơn và hiểu rõ bản chất vấn đề qua từng lần thực hành. Khi chuẩn bị bài nộp cho giảng viên, cả 5 thành viên cần tự diễn đạt bằng lời của mình, từ toàn bộ nội dung báo cáo bằng tiếng Anh, phần phân tích kết quả cho đến bộ slide và lời thuyết trình trước lớp. Đừng quên trích dẫn minh bạch mọi nguồn tham khảo (kể cả bộ kit học tập này và việc sử dụng AI hỗ trợ) đúng theo quy định của môn học.

---

## B. Bắt tay vào làm từng bước (tái lập + tích hợp)

> **Chuẩn bị:** mảng này ít "lệnh tấn công" nhưng là xương sống về *tính tái lập*. Mạch làm việc: dựng lại lab từ số 0 → kiểm từng công cụ & từng service một → thu bằng chứng tập trung → đo đánh đổi hiệu năng (6D) → chu trình teardown/rebuild để chứng minh tái lập → snapshot & tập demo → nhận bàn giao và ghép báo cáo.

<figure class="diagram">
<svg viewBox="0 0 888 226" role="img" aria-label="Sơ đồ quy trình lab-as-code: từ repo, git clone về một VM Ubuntu sạch, chạy đúng một script setup.sh là có lab chạy đầy đủ, rồi run-chain.sh sinh ra bằng chứng trong thư mục evidence. Vòng teardown rồi rebuild cho ra số liệu trùng, chứng minh tính tái lập." xmlns="http://www.w3.org/2000/svg" style="max-width:100%;height:auto;font-family:inherit">
  <defs>
    <marker id="r_ah" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="currentColor"/></marker>
    <marker id="r_aha" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="#d97706"/></marker>
    <marker id="r_ahg" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0 L10 5 L0 10 z" fill="#16a34a"/></marker>
  </defs>
  <rect x="16" y="36" width="150" height="60" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="91" y="62" text-anchor="middle" font-size="12">Repo</text>
  <text x="91" y="80" text-anchor="middle" font-size="10.5" opacity="0.75">lab-as-code</text>
  <rect x="246" y="36" width="150" height="60" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="321" y="62" text-anchor="middle" font-size="12">VM Ubuntu sạch</text>
  <text x="321" y="80" text-anchor="middle" font-size="10.5" opacity="0.75">chưa cài gì</text>
  <rect x="476" y="36" width="150" height="60" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="551" y="62" text-anchor="middle" font-size="12">Lab chạy đầy đủ</text>
  <text x="551" y="80" text-anchor="middle" font-size="10.5" opacity="0.75">mọi container lên đúng</text>
  <rect x="706" y="36" width="166" height="60" rx="8" fill="none" stroke="currentColor" stroke-width="1.5"/>
  <text x="789" y="62" text-anchor="middle" font-size="12">evidence/</text>
  <text x="789" y="80" text-anchor="middle" font-size="10.5" opacity="0.75">số liệu + log</text>
  <!-- arrows -->
  <path d="M166 66 L246 66" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#r_ah)"/>
  <text x="206" y="58" text-anchor="middle" font-size="9.5" opacity="0.72">git clone</text>
  <path d="M396 66 L476 66" fill="none" stroke="#d97706" stroke-width="2" marker-end="url(#r_aha)"/>
  <text x="436" y="58" text-anchor="middle" font-size="9.5" fill="#d97706">setup.sh · 1 lệnh</text>
  <path d="M626 66 L706 66" fill="none" stroke="currentColor" stroke-width="1.5" marker-end="url(#r_ah)"/>
  <text x="666" y="58" text-anchor="middle" font-size="9.5" opacity="0.72">run-chain.sh</text>
  <!-- reproducibility loop: Lab -> down -> back to VM -->
  <path d="M551 96 C 551 170, 321 170, 321 98" fill="none" stroke="#16a34a" stroke-width="1.8" marker-end="url(#r_ahg)"/>
  <text x="436" y="200" text-anchor="middle" font-size="10.5" fill="#16a34a">teardown → rebuild: số liệu trùng = tái lập được</text>
</svg>
<figcaption><strong>Vì sao đây là "bằng chứng":</strong> một kết quả người khác không dựng lại được thì chỉ là lời kể miệng. Lab-as-code biến nó thành <em>“clone → đúng 1 lệnh → lab y hệt”</em>; vòng teardown rồi rebuild cho ra cùng số liệu chính là thứ chứng minh tính tái lập trước hội đồng.</figcaption>
</figure>

### Giai đoạn 1 — Dựng lại lab từ con số 0 trên máy sạch

#### Bước 1 — Chuẩn bị VM sạch + snapshot trắng

Trên một VM Ubuntu 24.04 **vừa cài xong** (chưa đụng gì tới Docker), chụp ngay một snapshot tên `blank` để lỡ sai còn quay lại trong vài giây. Trước khi chạy, đoán: khâu nào dễ trục trặc nhất — phiên bản tool khác, kernel khác, hay quyền nhóm `docker` chưa có hiệu lực?

#### Bước 2 — Clone + chạy đúng MỘT script, rồi kiểm từng công cụ

```bash
git clone https://github.com/wtd-vg/docker-security-lab.git Final_pentest && cd Final_pentest
./lab/provision/setup.sh
#   >>> đăng xuất/đăng nhập lại 1 lần (để nhóm docker có hiệu lực) <<<
./lab/provision/setup.sh --status        # tổng quan: mọi tool + 2 image phải OK
```

Đừng chỉ tin dòng tổng `--status`. Hãy tự kiểm *từng* công cụ để biết chính xác cái nào thiếu:

```bash
docker --version ; docker compose version
trivy --version ; grype version ; syft version
falco --version
docker images | grep docker-sec-lab      # phải thấy cả vuln-web và hardened-web
```

Mỗi mục chưa `OK` là một điểm người khác sẽ vấp khi dựng lại — sửa `setup.sh` hoặc ghi rõ cách xử lý vào `README`. Ghi lại phiên bản OS/Docker/kernel của VM này.

#### Bước 3 — Bật và kiểm từng service của lab

Tái lập không chỉ là "cài được tool" mà là "mọi container lên đúng". Kiểm từng stack:

```bash
( cd lab/compose && docker compose -f vulnerable.yml up -d )
docker ps --format '{{.Names}}'          # phải thấy đủ: dsl-web, dsl-privileged, dsl-capadmin, dsl-socket, dsl-api
curl -s -o /dev/null -w 'web /healthz = %{http_code}\n' http://localhost:8080/healthz
( cd lab/compose && docker compose -f hardened.yml up -d )
docker ps --format '{{.Names}}' | grep dslh   # các service bản gia cố
```

Nếu thiếu service nào, đó là một lỗi tái lập cần ghi nhận và xử lý trước khi thu số liệu.

#### Bước 4 — Đọc `setup.sh` + nhờ người khác dựng lại độc lập

```bash
sed -n '1,60p' lab/provision/setup.sh    # xem nó cài gì, cấu hình daemon ra sao, --status kiểm gì
```

Sau đó nhờ **một bạn không viết/sửa script này** tự làm lại y hệt trên máy của bạn ấy — một lần kiểm tra độc lập là bằng chứng tái lập mạnh nhất.

### Giai đoạn 2 — Thu bằng chứng gốc tập trung cho cả nhóm

#### Bước 5 — Chạy trọn chuỗi trên cả hai cấu hình

Vì sao không để mỗi bạn tự chụp trên máy riêng? Vì ghép số liệu từ nhiều máy/nhiều ngày rất dễ "râu ông nọ cắm cằm bà kia". Chạy tập trung một lượt trên VM chuẩn:

```bash
sed -n '1,40p' scripts/run-chain.sh      # xem nó gọi PoC 01→04 theo thứ tự nào
./scripts/run-chain.sh vulnerable
./scripts/run-chain.sh hardened
```

#### Bước 6 — Chạy các thí nghiệm đo đạc 6A & 6B

```bash
./defense/scanners/compare.sh && python -I defense/scanners/parse_results.py   # 6A
./defense/hardening/escape-matrix.sh                                            # 6B
# 6C: phối hợp với bạn WS4 (xem workstream-4, phần Falco coverage)
```

#### Bước 7 — Kiểm kê và chia sẻ thư mục `evidence/`

```bash
ls -R evidence/
cat evidence/run-vulnerable-*/SUMMARY.md ; cat evidence/run-hardened-*/SUMMARY.md
```

Xác nhận đã đủ `SUMMARY.md` (cả vulnerable & hardened), `comparison.md`, `matrix.md` và log Falco. Chia sẻ `evidence/` cho 4 bạn kia để mỗi người tự chú giải phần của mình.

### Giai đoạn 3 — Thí nghiệm 6D: đánh đổi hiệu năng khi gia cố web

#### Bước 8 — Đo hiệu năng vulnerable vs hardened

**Câu hỏi của WS5:** chuyển sang bản hardened, web có còn mở nhanh, tốn thêm bao nhiêu tài nguyên? Mỗi bạn dự đoán một chỉ số trước khi đo (image nhỏ hơn có chắc phản hồi nhanh hơn khi đã chạy ổn định?).

```bash
python -I defense/performance/benchmark.py
```

Script tự tạo/dọn từng container web trên cổng ngẫu nhiên `127.0.0.1`, áp đúng giới hạn của web hardened, chạy 6 cặp theo thứ tự AB,BA,AB,BA,AB,BA; mỗi lượt làm nóng 20 request rồi đo 500 `GET /` tuần tự.

| Chỉ số | Cách đọc |
|---|---|
| `image_MiB` | Dung lượng image (MiB). |
| `ready_ms` | Từ lúc start tới lần đầu `/healthz` trả 200 `ok`. |
| `mean_ms`, `p95_ms` | Trung bình và phân vị 95 của 500 request (gồm cả request lỗi). |
| `cpu_pct` | Thời gian CPU container / thời gian đo, quy theo 1 lõi. |
| `memory_MiB` | Trung bình 50 mẫu `memory.current` của cgroup. |
| `success_pct` | Tỷ lệ request trả 200 + đúng tiêu đề trang. |
| `checks_passed` | Số kiểm tra đạt trên 2 đường dẫn (`/healthz` và `/`). |

**Đọc kết quả:** mở `evidence/6d-<UTC>/`; đối chiếu 12 dòng `runs.csv` với `manifest.json` (Docker/kernel/tài nguyên/image ID). Với từng cặp tính `100×(B−A)/A` rồi lấy trung vị 6 thay đổi. Nếu p95 đổi dấu nhiều lần → ghi rõ "chưa nhất quán". Nếu script dừng giữa chừng → giữ log, ghi lý do, chạy lại đủ 6 cặp (không gộp lượt dang dở). Bàn giao 3 tệp kết quả + 1 biểu đồ nối hai giá trị p95 mỗi cặp; khi trình bày nêu cả chênh lệch ms lẫn %.

### Giai đoạn 4 — Chứng minh tái lập & chuẩn bị demo

#### Bước 9 — Chu trình teardown → rebuild (bằng chứng tái lập mạnh nhất)

Dựng được một lần chưa đủ; hãy chứng minh **xóa đi dựng lại vẫn y hệt**:

```bash
./scripts/teardown.sh 2>/dev/null || ( cd lab/compose && docker compose -f vulnerable.yml down && docker compose -f hardened.yml down )
docker ps -a | grep dsl- || echo "đã dọn sạch container lab"
( cd lab/compose && docker compose -f vulnerable.yml up -d )   # dựng lại
./scripts/run-chain.sh vulnerable | tail -5                    # kết quả có khớp lần trước không?
```

Nếu kết quả lần 2 trùng lần 1, bạn có bằng chứng tái lập đúng nghĩa để viết phần *Reproducibility*.

#### Bước 10 — Snapshot `lab-ready` + tập demo bấm giờ

Khi môi trường sạch và mọi thứ chạy trơn, tạo snapshot VM tên `lab-ready`. Tập dượt đúng trình tự bảo vệ: khôi phục `lab-ready` → `run-chain.sh vulnerable` → `run-chain.sh hardened`, bấm giờ. **Luôn quay sẵn 1 video dự phòng** của lần demo mượt nhất.

> **Tự kiểm:** nói trôi chảy 3 ý — *vì sao tái lập được = bằng chứng (không phải thủ tục phụ) · vì sao phải nhờ người-không-dựng-lab làm lại từ số 0 · nếu số liệu lệch đáp án tham khảo thì dựa vào đâu để giải thích*. Nói mạch lạc là bạn sẵn sàng cho phần phương pháp luận.

### Giai đoạn 5 — Tích hợp thành một báo cáo thống nhất

#### Bước 11 — Nhận 4 bản bàn giao và ghép báo cáo

Bạn **không** viết thay phần chuyên môn của 4 bạn. Hãy nhận đủ 4 bản bàn giao (mỗi bản: 2–3 câu trả lời thuyết trình, bảng số liệu, ảnh chụp tiêu biểu, ghi chú cách đọc). Mục "Bàn giao" ở cuối mỗi guide WS1–WS4 là checklist để đối chiếu đã nhận đủ chưa. Dùng khung 16 mục ở phần D bên dưới để ghép, giữ **một luận điểm xuyên suốt**.

> **Chia sẻ repo / nộp kèm:** repo đã ở GitHub riêng tư (xem `README` mục "Lấy lab về máy mình"); mỗi bạn `git clone` rồi tự dựng. *(Cần commit/đẩy bản mới thì nhờ Claude; mặc định Claude không tự push.)*

---

## ⚠️ Bẫy thường gặp

- **Đưa số liệu vào báo cáo mà không ghi rõ tệp nguồn:** Với mỗi con số trong báo cáo, hãy chỉ rõ bạn lấy số liệu đó từ tệp nào trong thư mục `evidence/`. Nếu thiếu nguồn, người đọc sẽ khó kiểm chứng kết quả và nhóm có thể mất điểm ở phần tái lập.
- **Chép y nguyên số trong đáp án tham khảo làm kết quả của nhóm:** Các con số ở phần tham khảo là kết quả của một lần chạy chuẩn tại một thời điểm cụ thể. Nhóm bạn cần tự chạy thử và ghi lại số liệu của mình — và nếu kết quả chênh lệch đôi chút (do cơ sở dữ liệu CVE được cập nhật hay do khác bản build), việc *giải thích được vì sao nó khác* sẽ giúp phần phân tích của nhóm thuyết phục hơn.
- **Đưa quá nhiều ảnh chụp màn hình vào báo cáo:** Đừng đặt hàng chục ảnh chụp terminal nối tiếp nhau rồi để người đọc tự đoán ý. Hãy chọn mỗi ảnh để minh họa cho một luận điểm cụ thể và viết chú thích ngay bên dưới, nêu rõ ảnh đó chứng minh điều gì.
- **Trộn lẫn phạm vi giữa lab nội bộ và số liệu ngoài đời:** Hãy luôn phân định rạch ròi đâu là thực nghiệm nhóm tự chạy bên trong máy ảo cô lập, đâu là số liệu phơi nhiễm ngoài Internet lấy từ báo cáo công khai (kèm trích dẫn nguồn).
- **Quên khai báo việc dùng AI và nguồn tham khảo:** Việc che giấu nguồn tài liệu hay công cụ hỗ trợ vi phạm nguyên tắc trung thực học thuật. Hãy ghi rõ những nguồn và công cụ đã dùng theo đúng quy định của môn học.
- **Quên khôi phục môi trường trước khi demo trực tiếp:** Chỉ cần một container cũ từ lần chạy thử trước còn sót lại cũng đủ làm `run-chain` báo lỗi ngay khi bạn trình bày. Trước mỗi lần demo, hãy luôn dọn môi trường cũ (teardown) hoặc khôi phục lại snapshot sạch.

---

## C. Câu hỏi suy ngẫm (hãy tự trả lời bằng lời của riêng bạn)

1. Trong lần dựng lại lab từ con số 0 trên máy mới, số liệu nhóm bạn thu được có khớp hoàn toàn với đáp án tham khảo không? Nếu có chỗ lệch đi, bạn có giải thích được nguyên nhân dựa trên sự khác biệt về phiên bản công cụ, kernel hay cơ chế cgroup không? *(Bạn có thể dùng chính câu trả lời này để viết phần Reproducibility trong báo cáo đấy!)*
2. Nếu bắt buộc phải gói gọn toàn bộ thông điệp của báo cáo vào **đúng 1 câu duy nhất**, câu đó sẽ là gì? Sau khi viết ra, bạn hãy rà lại từng chương xem mỗi phần đã thực sự góp sức bảo vệ câu đó chưa.
3. Trong tất cả kết quả của cả nhóm, phát hiện nào khiến bạn thấy *bất ngờ hoặc mang tính thời sự* nhất — chẳng hạn việc `cgroup-v2` chặn được một kỹ thuật thoát container từng rất phổ biến, việc cấp `--device=phân-vùng` thực chất nguy hiểm gần bằng trao quyền `root`, việc kết quả của các trình quét lỗ hổng chỉ trùng nhau ở mức `~13%` hay việc image `distroless` chặn được RCE dù lỗ hổng trong mã nguồn ứng dụng vẫn còn nguyên? Hãy dùng chính phát hiện ấy để mở đầu bài thuyết trình và thu hút người nghe!
4. Nhìn lại toàn bộ đồ án, đâu là điểm nhóm bạn chưa phân tích kỹ hoặc chưa kiểm chứng đầy đủ? Làm sao để trình bày giới hạn đó một cách thẳng thắn, chính xác về mặt kỹ thuật mà không né tránh những điểm còn chưa rõ?
5. Khi demo trực tiếp trên lớp, nhóm cần chạy những lệnh nào để có phần trình diễn *tối giản nhất* mà vẫn cho thấy đầy đủ quá trình từ lúc khai thác thành công đến khi chặn được cuộc tấn công trong `~5 phút`? Và nếu máy bị treo ngay lúc đó thì phương án dự phòng của nhóm là gì?
6. Nếu image nhỏ đi nhưng p95 không giảm, em giải thích thế nào? Dữ liệu 6D cho phép kết luận gì về chi phí của từng biện pháp gia cố?

---

## 🎯 Thử thách tự giải (không có lời giải sẵn — chỉ gợi ý)

**Thử thách 1 — Tự dựng lại lab mà không cần trợ giúp (kiểm tra tính tái lập).** Hãy chọn một bạn trong nhóm **chưa từng** tham gia dựng lab lần đầu, giao cho bạn ấy một VM sạch và đề nghị bạn ấy tự clone repo → chạy `setup.sh` → chạy đủ cả 3 thí nghiệm, và **tuyệt đối không được hỏi bất kỳ ai trong quá trình làm**. Nhờ bạn ấy ghi chép lại *mọi* chỗ phải dừng lại để tự tìm cách làm tiếp.
- *Gợi ý:* Mỗi chỗ bạn ấy gặp khó khăn có thể là do một dòng hướng dẫn còn thiếu trong `README` hoặc một bước chưa tự động hóa hết trong `setup.sh`. Hãy bổ sung từng chỗ còn thiếu cho đến khi quy trình thực sự đạt mục tiêu `"clone → 1 lệnh → xong"`.
- *Tự kiểm:* Tới lượt một người thứ ba làm lại trên VM mới, bạn ấy có thể hoàn thành toàn bộ quy trình mà không gặp vướng mắc. Các số liệu thu được khớp với đáp án chuẩn (hoặc nếu lệch đều có lời giải thích rõ ràng về mặt kỹ thuật).

**Thử thách 2 — Kiểm tra tính nhất quán của báo cáo bằng một câu.** Hãy viết luận điểm cốt lõi của toàn bộ báo cáo gói gọn trong **đúng 1 câu**, sau đó lần lượt đối chiếu **từng** phát hiện của cả 5 mảng với câu đó. Phát hiện này *ủng hộ trực tiếp*, *bổ sung một góc nhìn*, hay *không liên quan* đến luận điểm chung?
- *Gợi ý:* Với mỗi phát hiện không liên quan, bạn có hai cách xử lý. Bạn có thể bỏ phát hiện đó để bài viết không bị lạc đề hoặc viết lại luận điểm để bao quát cả kết quả này. Bước rà soát ấy giúp bạn liên kết các kết quả riêng lẻ thành một *lập luận khoa học*.
- *Tự kiểm:* Mỗi chương từ mục 6 đến mục 10 của báo cáo (xem khung ở mục D bên dưới) đều có thể liên hệ với luận điểm chính chỉ bằng một dòng chuyển ý tự nhiên.

---

## D. Đáp án tham khảo — khung báo cáo *để nhóm tự điền bằng lời mình*

Hãy xem khung 16 mục dưới đây như một gợi ý để nhóm tránh bỏ sót nội dung. Toàn bộ phần phân tích cần do nhóm tự viết bằng tiếng Anh và trích dẫn nguồn đầy đủ.

1. **Executive summary** — nêu luận điểm xuyên suốt của nhóm và 3–4 kết quả nổi bật nhất (diễn đạt mỗi kết quả bằng 1 câu rõ ràng).
2. **Introduction & scope** — giới thiệu bài toán, cách tiếp cận xuyên suốt bằng một chuỗi tấn công thống nhất, khẳng định phạm vi chỉ thực nghiệm trong lab cô lập và nguyên tắc đạo đức.
3. **Background** — giải thích ngắn gọn vì sao container ≠ VM, vai trò của các cơ chế cách ly và bảo vệ như namespaces, cgroups (v1/v2), capabilities, seccomp, LSM cùng cơ chế hoạt động của Docker API. *(tham khảo hướng dẫn của WS2 và WS3)*
4. **Methodology & lab architecture** — trình bày tư duy lab-as-code, bảng phiên bản chi tiết, quy trình kiểm chứng tính tái lập và hướng dẫn dựng lại môi trường. *(tham khảo chính tài liệu hướng dẫn này)*
5. **Threat model** — xác định rõ kẻ tấn công là ai, họ có quyền gì lúc bắt đầu và khi nào thì được xem là đã đạt mục tiêu (chiếm toàn quyền trên host).
6. **Pillar 1 — Images** — phân tích nguy cơ lộ thông tin bí mật trong từng layer, các CVE có trong image, vai trò của SBOM, và thí nghiệm **6A về sự khác biệt giữa kết quả của các trình quét**. *(từ hướng dẫn WS1)*
7. **Pillar 2 — Privileges** — phân tích capabilities/cgroups, kỹ thuật escape qua `debugfs`, cơ chế chặn tự nhiên của `cgroup-v2`, và **bảng chân trị 6B**. *(từ hướng dẫn WS2)*
8. **Pillar 3 — Sockets & API** — phân tích mối nguy từ `docker.sock`, cổng `2375` không xác thực, và **chuỗi tấn công chính từ RCE trong ứng dụng đến quyền root trên host**. *(từ hướng dẫn WS3)*
9. **Detection — 6C Falco coverage** — bảng độ phủ cảnh báo theo từng bước tấn công và ví dụ thực tế về hành vi lọt qua các luật hiện có cùng cách nhóm bổ sung luật để phát hiện hành vi đó. *(từ hướng dẫn WS4)*
10. **Hardening & chạy đối chiếu trước và sau khi gia cố** — bảng so sánh kết quả của cùng một chuỗi tấn công trên hai cấu hình và mức cải thiện điểm số đo bằng `docker-bench`. *(từ hướng dẫn WS4)*
   - **6D — Performance trade-off (WS5).** Nêu tải thử, mức dao động giữa các lượt, tỷ lệ thành công và tác động lên p95, CPU, RAM. Giải thích phạm vi so sánh.
11. **Current landscape** — liên hệ các CVE nổi bật giai đoạn 2024–2026 với 3 mảng tương ứng trong lab (**sử dụng kết quả nghiên cứu có trích nguồn của `agy`**) và trình bày số liệu phơi nhiễm thu thập thụ động từ các báo cáo công khai.
12. **Discussion** — dùng kết quả thực nghiệm để giải thích những ngộ nhận phổ biến (đòn escape kinh điển nay đã bị chặn; quan niệm cho rằng mount socket `:ro` là an toàn; thói quen tin tuyệt đối vào một trình quét duy nhất; hay hiểu lầm rằng dùng `distroless` đồng nghĩa với zero-CVE).
13. **Recommendations** — danh sách khuyến nghị sắp theo thứ tự ưu tiên, thực tế và áp dụng được ngay cho từng tầng (image, runtime, socket, detection, daemon).
14. **Limitations & honesty** — thẳng thắn nhìn nhận những khía cạnh nhóm chưa kiểm thử, những con số có thể thay đổi theo thời gian, và lưu ý riêng cho các hệ thống cũ còn chạy `cgroup-v1`.
15. **Reproducibility appendix** — phụ lục ghi trọn bộ lệnh chính xác, phiên bản từng công cụ và từng bước dựng lại lab cho người chấm kiểm tra.
16. **Mapping & references** — bảng đối chiếu với chuẩn CIS Docker Benchmark + MITRE ATT&CK (Containers); danh mục toàn bộ tài liệu trích dẫn; và lời khai báo minh bạch về việc dùng AI hỗ trợ.

**Gợi ý phân công viết báo cáo để không ai bị quá tải:** Mỗi bạn phụ trách một trong ba mảng chính sẽ tự viết chương tương ứng (6/7/8). Bạn phụ trách phát hiện và gia cố hệ thống viết chương 9/10. Bạn phụ trách WS5 viết các phần về phương pháp nghiên cứu (2/4/15), đồng thời tổng hợp phần mở đầu và tổng kết (1/12/13/14). Bạn phụ trách tìm hiểu sâu về CVE (cùng với `agy`) sẽ viết chương 11. Khi có bản nháp, cả 5 bạn cùng đọc chéo toàn bộ báo cáo để thống nhất cách diễn đạt và giọng văn giữa các chương.

---

## E. Đáp án tham khảo — dàn ý cho bộ slide (~12–15 slide, ~15 phút)

1. Tiêu đề đồ án + tên các thành viên + luận điểm chính của nhóm.
2. "Container chỉ là một tiến trình" — sơ đồ trực quan các lớp hàng rào bảo vệ.
3. Chuỗi tấn công thống nhất xuyên suốt đồ án (dùng sơ đồ tổng thể từ `00-START-HERE`).
4. Toàn cảnh bộ lab gói gọn trong 1 slide (kiến trúc lab-as-code, bảng phiên bản, cam kết phạm vi & đạo đức).
5. Pillar 1: minh họa vì sao lệnh `rm` ở layer sau không thể xóa sạch thông tin bí mật đã lộ ở layer trước + so sánh mức giảm kích thước image từ `1.38 GB` xuống còn `87.6 MB`.
6. Thí nghiệm 6A: bảng so sánh kết quả giữa các trình quét (mở đầu bằng con số đáng chú ý `"trùng 13%"`).
7. Pillar 2: màn thoát container qua `debugfs` (kèm clip ngắn) + điểm nhấn "kỹ thuật thoát container kinh điển không còn hiệu quả trên `cgroup v2`".
8. Thí nghiệm 6B: bảng chân trị các cờ phân quyền (nhấn mạnh hai kết luận quan trọng: chỉ chạy `non-root` mới chặn triệt để, còn trao `--device=phân-vùng` thì nguy hiểm xấp xỉ giao quyền `root`).
9. Pillar 3: chuỗi tấn công chính — từ một lỗi trong ứng dụng web đến quyền `root` trên host (kèm clip ngắn).
10. Thí nghiệm 6C: độ phủ cảnh báo của Falco và cách nhóm bổ sung luật sau khi phát hiện một hành vi bị bỏ sót.
11. Kết quả trước và sau khi gia cố: đặt kết quả của từng bước trên hai cấu hình cạnh nhau (đây là slide quan trọng giúp người nghe thấy rõ hiệu quả phòng thủ).
   - Dành một slide cho 6D. WS5 trình bày biểu đồ p95 theo cặp và kết quả kiểm tra chức năng.
12. Bối cảnh thời sự: liên hệ các CVE thực tế 2024–2026 với từng mảng của nhóm (ghi rõ nguồn trích dẫn).
13. Checklist khuyến nghị phòng thủ ngắn gọn, dễ áp dụng.
14. Giới hạn của nghiên cứu & sự trung thực kỹ thuật.
15. Lời cảm ơn, Q&A / đường dẫn mở nhanh sang video demo dự phòng khi cần.

**Kế hoạch phối hợp khi demo trực tiếp:** Chạy `run-chain.sh vulnerable` rồi đến `hardened` ngay sau khi khôi phục snapshot `lab-ready`. Hãy mở sẵn video dự phòng trong 1 tab để có thể phát ngay khi cần. Nhớ phân công **1 người chuyên gõ lệnh + 1 người chuyên thuyết minh** (vừa gõ vừa nói trên sân khấu rất dễ luống cuống gõ nhầm).

---

## F. Danh sách kiểm tra sau khi tích hợp (đánh dấu trước khi nộp)

- [ ] Bộ lab đã được một thành viên không tham gia dựng ban đầu cài lại thành công từ con số 0. Nhóm đã ghi đầy đủ thông tin phiên bản của từng thành phần.
- [ ] Ở cả 5 mảng chuyên môn, nội dung đều do chính người thực hiện viết bằng lời của mình và các thành viên đã đọc chéo để góp ý cho nhau.
- [ ] Mọi con số đưa vào báo cáo đều có thể đối chiếu với một tệp kết quả cụ thể trong `evidence/`.
- [ ] Bất kỳ nhận định nào không thể tái lập được bằng thực nghiệm đều đã được lược bỏ hoặc gắn cờ ghi chú giới hạn thật rõ ràng.
- [ ] Mọi thông tin về CVE và bối cảnh thời sự đều có trích dẫn nguồn chuẩn xác (từ nguồn nghiên cứu của `agy`); số liệu thống kê phơi nhiễm ghi rõ lấy từ báo cáo công khai nào, ngày bao nhiêu.
- [ ] Trong bài có mục tuyên bố rõ về phạm vi thực nghiệm và các nguyên tắc đạo đức, kèm phần khai báo sử dụng AI hỗ trợ đúng theo quy định môn học.
- [ ] Nội dung trên slide khớp hoàn toàn với số liệu trong báo cáo. Nhóm đã tập dượt và bấm giờ cho phần demo trực tiếp, đồng thời chuẩn bị sẵn tệp video dự phòng.
- [ ] WS5 đã đối chiếu đủ 6 cặp trong `runs.csv`, giải thích các lỗi nếu có và ghi rõ giới hạn của phép đo 6D.
