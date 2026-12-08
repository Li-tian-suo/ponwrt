import io
import json
from pathlib import Path
import tempfile
import unittest

from npu_pc_capture import capture, discover
from npu_pc_profile import analyze

ROW = "core=0 BOOT_BASE=0x84000000 PC=0x84000100\n"


class ProfilerTests(unittest.TestCase):
    def test_discover(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            sysfs = root / "driver"
            sysfs.mkdir()
            debugfs = root / "status"
            with self.assertRaises(FileNotFoundError):
                discover(sysfs, debugfs)
            debugfs.write_text(ROW)
            self.assertEqual(discover(sysfs, debugfs), debugfs)
            for name in ("dev0", "dev1"):
                dev = sysfs / name
                dev.mkdir()
                (dev / "core_pc").write_text(ROW)
                if name == "dev0":
                    self.assertEqual(discover(sysfs, debugfs), dev / "core_pc")
            with self.assertRaises(ValueError):
                discover(sysfs, debugfs)

    def test_capture_and_analyze(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "status"
            p.write_text(ROW)
            out = io.StringIO()
            capture(p, 2, .02, out)
            result = analyze(out.getvalue().splitlines())
            self.assertEqual(result["frames"], 2)
            self.assertEqual(result["cores"][0]["pc_change_fraction"], 0)
            self.assertEqual(result["cores"][1]["missing"], 2)
            self.assertIsNone(result["cores"][0]["busy_fraction"])

    def test_capture_limits(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "status"
            for count, interval in ((0, .1), (10001, .1), (1, .001), (1, float("nan"))):
                with self.assertRaises(ValueError):
                    capture(p, count, interval, io.StringIO())
            p.write_text("garbage")
            with self.assertRaises(ValueError):
                capture(p, 1, .1, io.StringIO())
            p.write_text(ROW + "x" * 65536)
            with self.assertRaises(ValueError):
                capture(p, 1, .1, io.StringIO())

    def test_boot_and_missing_break_comparisons(self):
        rows = [ROW, "", ROW, ROW.replace("84000000", "85000000"),
                ROW.replace("84000000", "85000000").replace("84000100", "85000100")]
        result = analyze(json.dumps(dict(monotonic_s=i, status=row))
                         for i, row in enumerate(rows))
        c = result["cores"][0]
        self.assertEqual(c["boot_changes"], 1)
        self.assertEqual(c["comparisons"], 1)
        self.assertEqual(c["pc_change_fraction"], 1)

    def test_invalid_frames(self):
        def frame(t, status=ROW):
            return json.dumps(dict(monotonic_s=t, status=status))
        for lines in ([], [frame(1), frame(1)], [frame(float("nan"))],
                      [frame(1, ROW * 2)], [frame(-1)]):
            with self.assertRaises(ValueError):
                analyze(lines)


if __name__ == "__main__":
    unittest.main()
