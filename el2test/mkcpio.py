#!/usr/bin/env python3
"""Create a tiny newc cpio initramfs containing one static /init binary."""
import os
import stat
import sys


def pad4(data: bytes) -> bytes:
    return data + b"\0" * ((-len(data)) & 3)


def entry(ino: int, mode: int, name: str, data: bytes = b"",
          rdevmajor: int = 0, rdevminor: int = 0) -> bytes:
    name_bytes = name.encode() + b"\0"
    hdr = "070701" + "".join(f"{v:08x}" for v in (
        ino,
        mode,
        0,              # uid
        0,              # gid
        2 if stat.S_ISDIR(mode) else 1,
        0,              # mtime
        len(data),
        0,              # devmajor
        0,              # devminor
        rdevmajor,
        rdevminor,
        len(name_bytes),
        0,              # check
    ))
    return hdr.encode() + pad4(name_bytes) + pad4(data)


def main() -> int:
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} <init-binary> <output.cpio>", file=sys.stderr)
        return 2

    with open(sys.argv[1], "rb") as f:
        init_data = f.read()

    out = bytearray()
    ino = 1
    for name in (".", "dev", "proc", "sys", "tmp"):
        out += entry(ino, 0o040755, name)
        ino += 1
    out += entry(ino, 0o100755, "init", init_data)
    ino += 1
    out += entry(ino, 0o020600, "dev/console", rdevmajor=5, rdevminor=1)
    ino += 1
    out += entry(ino, 0o020666, "dev/null", rdevmajor=1, rdevminor=3)
    ino += 1
    out += entry(0, 0, "TRAILER!!!")

    with open(sys.argv[2], "wb") as f:
        f.write(out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
