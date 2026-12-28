"""Check the Zero N OpenWrt disk before flashing, using only Python 3."""
from pathlib import Path
import argparse
import hashlib
import lzma
import struct


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def filesum(path):
    digest = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def check_partition(stream, size, markers):
    pending = set(markers)
    carry = b""
    while size:
        block = stream.read(min(1024 * 1024, size))
        require(block, "partition truncated")
        merged = carry + block
        pending = {m for m in pending if m not in merged}
        carry = merged[-128:]
        size -= len(block)
    require(not pending, f"missing disk markers {pending}")


def verify(path):
    require(path.name.startswith("zeron-openwrt-") and path.name.endswith(".img.xz"),
            "expected a Zero N OpenWrt .img.xz")
    sums = (path.parent / "SHA256SUMS").read_text(encoding="ascii").splitlines()
    expected = {name: sha for sha, name in (line.split() for line in sums)}
    require(filesum(path) == expected.get(path.name), "SHA-256 mismatch")
    with lzma.open(path) as disk:
        sector = disk.read(512)
        require(sector[510:] == b"\x55\xaa" and sector[440:444] != bytes(4), "invalid MBR")
        boot, root = [struct.unpack_from("<II", sector, 454 + n * 16) for n in range(2)]
        require(boot == (65536, 196608) and root[0] == sum(boot) and root[1] == 524288,
                "unexpected card layout")
        for offset, magic in ((32768, b"RKNS"), (0x800000, bytes.fromhex("d00dfeed"))):
            disk.seek(offset)
            require(disk.read(4) == magic, f"missing boot stage at offset {offset}")
        for (start, sectors), markers in (
            (boot, (b"embedfire,lubancat-zero-n", b"rk3566-lubancat-zero-n.dtb",
                    b"booti ", b"ARM\x64")),
            (root, (b"zeron-info", b"dhcp.lan.ignore", b"zeron-openwrt")),
        ):
            disk.seek(start * 512 + 1080)
            require(disk.read(2) == bytes.fromhex("53ef"), "missing ext4 signature")
            check_partition(disk, sectors * 512 - 1082, markers)
        require(len(disk.read(16 * 1024**2 + 1)) == 16 * 1024**2, "incorrect disk size")
    print("PASS SHA-256, XZ, partition table, RK loader, U-Boot FIT and Zero N disk markers")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("image", type=Path)
    verify(cli.parse_args().image)
