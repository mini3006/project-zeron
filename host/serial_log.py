"""Read-only UART log for the PC (Zero N console) or Zero N (target UART)."""
import argparse
from datetime import datetime, timezone
import logging
from logging.handlers import RotatingFileHandler
from pathlib import Path
import time


def capture(port, baud, dest, *, opener=None, retry=time.sleep):
    if opener is None:
        import serial

        def opener():
            uart = serial.Serial(baudrate=baud, timeout=1)
            uart.dtr = False
            uart.rts = False
            uart.port = port
            uart.open()
            return uart

    logger = logging.Logger("zeron-serial", level=logging.INFO)
    handler = RotatingFileHandler(dest, maxBytes=8 * 1024**2, backupCount=3, encoding="utf-8")
    logger.addHandler(handler)

    def write(line):
        now = datetime.now(timezone.utc).isoformat(timespec="milliseconds")
        logger.info("%s %s", now, line)

    try:
        while True:
            try:
                with opener() as uart:
                    write(f"OPEN {port} {baud} 8N1")
                    while True:
                        chunk = uart.read_until(b"\n", size=4096)
                        if chunk:
                            write(chunk.rstrip(b"\r\n").decode("utf-8", "backslashreplace"))
            except OSError as exc:
                write(f"DISCONNECTED {exc}")
                retry(3)
    except KeyboardInterrupt:
        write("STOP")
    finally:
        handler.close()


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("port", help="COM7 or /dev/serial/by-id/...")
    cli.add_argument("--baud", type=int, default=1500000)
    cli.add_argument("--output", type=Path, default=Path("zeron.log"))
    args = cli.parse_args()
    if args.baud < 1:
        cli.error("baud must be positive")
    capture(args.port, args.baud, args.output)
