# Lists or extracts files from the game's POTATO70 bundles, which is where the gameplay XMLs live
# (gameplay\rewards\rewards.xml named the rewards quest_reward is tested with).
# Usage: bundle_extract.py <bundle> [<part of a path>] > out.xml
# A table-of-contents entry is 304 bytes: the path at +0x000, then at +0x110 the offset in the bundle, a zero,
# the size in memory, the size in the bundle, a stamp and the compression (0/uncompressed, 1/zlib).
import struct
import sys
import zlib

STRIDE = 304


def entries(data):
    toc = struct.unpack_from("<I", data, 0x10)[0]
    for off in range(0x20, 0x20 + toc, STRIDE):
        name = data[off:off + 0x100].split(b"\x00")[0].decode("latin1")
        offset, _zero, in_memory, in_bundle, _stamp, compression = struct.unpack_from("<6I", data, off + 0x110)
        yield name, offset, in_memory, in_bundle, compression


def main(argv):
    if not argv:
        print(__doc__ or "usage: bundle_extract.py <bundle> [<part of a path>]", file=sys.stderr)
        return 2
    data = open(argv[0], "rb").read()
    # the bundle spells its paths with backslashes; take either kind
    want = argv[1].lower().replace("/", "\\") if len(argv) > 1 else None
    found = 0
    for name, offset, in_memory, in_bundle, compression in entries(data):
        if want is None:
            print(f"{name:<60} memory={in_memory:<9} bundle={in_bundle:<9} compression={compression}")
            continue
        if want not in name.lower():
            continue
        raw = data[offset:offset + in_bundle]
        if compression == 0 or in_memory == in_bundle:
            out = raw
        elif compression == 1:
            out = zlib.decompress(raw)
        else:
            print(f"{name}: compression {compression} is not handled", file=sys.stderr)
            continue
        found += 1
        print(f"{name}: {len(out)} bytes", file=sys.stderr)
        sys.stdout.buffer.write(out)
    if want is not None and not found:
        print(f"no file matching {argv[1]!r}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
