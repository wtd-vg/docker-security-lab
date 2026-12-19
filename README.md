# Docker Security Testing — Images, Container Privileges & Exposed Sockets

Penetration Testing final project (USTH, 3rd year). A reproducible lab that chains three common Docker weaknesses — leaky **images**, over-privileged **containers**, and exposed Docker **sockets/APIs** — into full host compromise, then hardens each link and measures the result.

> ⚠️ **Authorized lab use only / Chỉ dùng trong lab.** Mọi kỹ thuật tấn công ở đây chạy trong một VM cô lập. Không nhắm vào bên thứ ba. Số liệu Internet chỉ dùng thụ động (thống kê công khai). Xem `PROJECT-BLUEPRINT.md` §0.

---

## 🧭 Bắt đầu từ đâu

- **Bộ hướng dẫn học (đọc cái này trước):** [`docs/learn/00-START-HERE.md`](docs/learn/00-START-HERE.md) — rồi mở guide theo mảng của bạn (`workstream-1..5`).
- **Kế hoạch tổng:** `PROJECT-BLUEPRINT.md`.
- Mỗi guide: học khái niệm → **tự chạy từng bước trên lab** → trả lời câu hỏi → mới mở *đáp án tham khảo* để đối chiếu.

## 📦 Lấy lab về máy mình (mỗi người làm 1 lần)

**Mô hình:** chia **code** 1 lần qua Git; **mỗi người tự dựng VM Linux** trên máy mình bằng `setup.sh`. Code rất nhẹ — cái "nặng" (Docker, image, Falco) do script dựng tại chỗ.

### Bước 1 — clone code
```bash
git clone https://github.com/wtd-vg/docker-security-lab.git Final_pentest && cd Final_pentest
```

### Bước 2 — cần một VM Linux có Docker
> ⚠️ Phần **escape + Falco cần KERNEL LINUX THẬT**. **Đừng** dùng Docker Desktop trên Windows/Mac cho mấy phần đó — kết quả sẽ không khớp đáp án. Hãy dùng một VM Linux. Yêu cầu: **RAM ≥ 4GB, đĩa ≥ 20GB**.

Chọn **một** cách hợp với máy bạn:

| Cách | Hợp với ai | Lệnh/ghi chú |
|------|-----------|--------------|
| **Multipass** *(dễ nhất, Win/Mac/Linux)* | ai chưa quen VM | `multipass launch 24.04 --name doclab --disk 25G --memory 4G --cpus 2` |
| **VMware / VirtualBox** | ai đã có sẵn | tạo VM Ubuntu Server 24.04, NAT, rồi làm Bước 3 |
| **Cloud free-tier** | ai không chạy nổi VM local | 1 instance Ubuntu 24.04 (AWS/GCP/Oracle Always-Free), SSH vào |
| **Máy Ubuntu/Linux thật** | ai đang dùng Linux | làm thẳng Bước 3 (nên vẫn snapshot/cẩn thận) |

### Bước 3 — đưa code vào VM rồi provision
```bash
# Ví dụ với Multipass:
multipass transfer -r Final_pentest doclab:/home/ubuntu/Final_pentest
multipass shell doclab
cd ~/Final_pentest
./lab/provision/setup.sh            # cài Docker, scanner, Falco; build 2 image (~5–10')
#   (đăng xuất/đăng nhập lại 1 lần để nhóm 'docker' có hiệu lực)
./lab/provision/setup.sh --status   # phải thấy mọi tool + 2 image OK trước khi tấn công
```
> Với VMware/VirtualBox: dùng `scp` để đẩy thư mục vào VM. Với cloud: `git clone` thẳng trong instance.

### Bước 4 — chạy thử cả chuỗi
```bash
./scripts/run-chain.sh vulnerable   # đòn tấn công
./scripts/run-chain.sh hardened     # y hệt đòn đó trên stack đã harden
ls evidence/                        # bằng chứng của riêng bạn, có mốc thời gian
```

**Quy tắc vàng:** snapshot VM tên `lab-ready` *trước khi* tấn công, để roll-back sau các thí nghiệm.

## 🗂 Cấu trúc

```
docs/learn/  BỘ HƯỚNG DẪN HỌC (bắt đầu ở 00-START-HERE.md) — 5 workstream + đáp án
docs/        report (per-section .md), research (CVE/nguồn), presentation (slide + notes)
lab/         lab-as-code: images/ compose/ targets/ provision/  (định nghĩa runtime VM)
attacks/     PoC từng bước chuỗi (01 recon → 02 rce → 03 escape → 04 socket pivot)
defense/     hardening/ (profile, hardened compose), detection/ (Falco), scanners/ (6A)
evidence/    output mỗi người tự chạy (không commit; xem evidence/README.md)
scripts/     điều phối: run-chain, snapshot, teardown
```

## 👥 Chia việc (5 workstream)

| # | Mảng | Guide | Thí nghiệm |
|---|------|-------|-----------|
| 1 | Images | `docs/learn/workstream-1-images.md` | 6A — scanner bất đồng |
| 2 | Container Privileges | `docs/learn/workstream-2-privileges.md` | 6B — bảng chân trị escape |
| 3 | Sockets & Docker API | `docs/learn/workstream-3-sockets-api.md` | chuỗi chính RCE→host |
| 4 | Detection & Hardening | `docs/learn/workstream-4-detection-hardening.md` | 6C — Falco coverage + before/after |
| 5 | Lab & Integration | `docs/learn/workstream-5-lab-and-report.md` | 6D — hiệu năng web trước/sau gia cố, tái lập + tổng hợp báo cáo |

**6D · Performance trade-off (WS5).** Trên VM lab Linux cgroup v2 đã build cả hai image, chạy `python3 -I defense/performance/benchmark.py` từ thư mục gốc khi VM rảnh. Xem [hướng dẫn 6D](docs/learn/workstream-5-lab-and-report.md) và bảng kết quả trong `evidence/6d-<UTC>/comparison.md`.

Report + slide nộp viết bằng **tiếng Anh**; bộ guide để học bằng **tiếng Việt**.

## ⚠️ Đạo đức & phạm vi

Chỉ tấn công VM lab của mình. Không scan/tấn công bên ngoài. Credential trong lab (`lab/lab`, key AWS, SSH key) đều là **đồ giả dùng-rồi-bỏ**, cố tình để lộ phục vụ bài học — đừng dùng lại ở đâu khác.

## 🤖 Phối hợp AI

Claude dựng lab + tài liệu học · Codex review · agy nghiên cứu CVE 2024–2026 + làm slide. Xem blueprint §12. Nhóm tự viết report/slide bằng lời mình và khai báo dùng AI theo quy định môn.
