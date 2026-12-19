"""Offline checks for experiment 6D. No Docker daemon required."""
import contextlib
import csv
import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import benchmark as bench


class BenchmarkTests(unittest.TestCase):
    def test_pairs_and_report(self):
        def sample(name, image):
            return dict(mean_ms=10 if name == "vulnerable" else 11,
                        cpu_pct=0, success_pct=100 if name == "vulnerable" else 99,
                        checks_passed=2)

        with tempfile.TemporaryDirectory() as folder, patch.object(bench, "run_web", sample):
            out = Path(folder)
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(bench.run_pairs(out, bench.IMAGES), 1)
            with (out / "runs.csv").open(encoding="utf-8") as stream:
                rows = list(csv.DictReader(stream))
            self.assertEqual([r["profile"] for r in rows],
                             ["vulnerable", "hardened", "hardened", "vulnerable"] * 3)
            report = (out / "comparison.md").read_text(encoding="utf-8")
            for marker in ("+10.00%", "N/A", "-1.00 pp", "Failed requests"):
                self.assertIn(marker, report)

    def test_sampling(self):
        with tempfile.TemporaryDirectory() as folder:
            group = Path(folder)
            (group / "memory.current").write_text(str(10 * bench.MIB))
            # Simulate 500 requests lasting 1, 2, ... 500 ms, one invalid response.
            ticks = [0] + [t for i in range(1, 501) for t in (i, i + i / 1000)] + [501]
            responses = [True] * (2 + bench.WARMUP + 499) + [False]
            with patch.object(bench, "get", side_effect=responses), \
                    patch.object(bench.time, "perf_counter", side_effect=ticks), \
                    patch.object(bench, "cpu_seconds", side_effect=[0, 250.5]):
                row = bench.measure(1234, group)
            self.assertAlmostEqual(row["p95_ms"], 475)
            self.assertAlmostEqual(row["mean_ms"], 250.5)
            self.assertEqual(row["success_pct"], 99.8)
            self.assertEqual(row["cpu_pct"], 50)
            self.assertEqual(row["memory_MiB"], 10)
            self.assertEqual(row["checks_passed"], 2)

    def test_cleanup_on_start_failure(self):
        with patch.object(bench, "docker", side_effect=["test-id", RuntimeError("start"), ""]) as cli:
            with self.assertRaisesRegex(RuntimeError, "start"):
                bench.run_web("hardened", {"Id": "image-id"})
            cli.assert_called_with("rm", "-f", "test-id")


if __name__ == "__main__":
    unittest.main()
