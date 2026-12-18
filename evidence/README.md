# evidence/

Thư mục này chứa **bằng chứng do chính bạn chạy ra** trên máy mình — không commit lên git.

Sinh ra bằng:
```bash
./scripts/run-chain.sh vulnerable
./scripts/run-chain.sh hardened
./defense/scanners/compare.sh && python3 -I defense/scanners/parse_results.py
./defense/hardening/escape-matrix.sh
```
Mỗi lần chạy tạo một thư mục `run-<mode>-<timestamp>/` kèm `SUMMARY.md`.

Khi viết report, **mọi con số phải truy được về một file trong đây** (nguyên tắc tái lập). Số "đáp án tham khảo" trong `docs/learn/` là từ một lần chạy chuẩn của nhóm — lần chạy của bạn nên khớp, hoặc bạn ghi rõ vì sao khác (version tool / kernel / cgroup).
