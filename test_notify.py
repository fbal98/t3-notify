import runpy
import unittest
from unittest.mock import patch

notify = runpy.run_path("t3-notify")


class Policy(unittest.TestCase):
    def test_modes(self):
        desired = notify["desired"]
        for locked in (True, False):
            for idle in (True, False):
                with patch.dict(desired.__globals__, locked=lambda: locked):
                    self.assertEqual(desired("auto", idle), locked or idle)
                    self.assertTrue(desired("always-on", idle))
                    self.assertFalse(desired("always-off", idle))

    def test_lock_error_allows_notifications(self):
        with patch("subprocess.run", side_effect=FileNotFoundError):
            self.assertTrue(notify["desired"]("auto", False))

    def test_restore_respects_override(self):
        main = notify["main"]
        for mode in notify["modes"]:
            with patch.dict(main.__globals__, mode=lambda: mode), patch("subprocess.run") as run:
                main("--restore")
                self.assertEqual("--disable" in run.call_args.args[0], mode == "always-off")
