from contextlib import nullcontext
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock

from host.serial_log import capture


class SerialLogTest(unittest.TestCase):
    def test_reconnect(self):
        one = Mock()
        one.read_until.side_effect = [b"U-Boot\r\n", b"bad\xff\n", OSError("gone")]
        two = Mock()
        two.read_until.side_effect = [b"", b"kernel panic", KeyboardInterrupt]
        sleep = Mock()
        with TemporaryDirectory() as work:
            path = Path(work) / "console.log"
            capture("test", 1500000, path,
                    opener=Mock(side_effect=[nullcontext(one), nullcontext(two)]), retry=sleep)
            log = path.read_text(encoding="utf-8")
        self.assertEqual(log.count("OPEN test"), 2)
        self.assertIn("U-Boot", log)
        self.assertIn("bad\\xff", log)
        self.assertIn("DISCONNECTED", log)
        self.assertIn("kernel panic", log)
        self.assertIn("STOP", log)
        sleep.assert_called_once_with(3)
        one.write.assert_not_called()
        two.write.assert_not_called()
