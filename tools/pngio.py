"""Minimal pure-Python PNG reader/writer (RGBA8) used by the tile tools.

Only the standard library is used so the tools run anywhere Python 3 runs,
including the CI runners, without installing Pillow.
"""

import struct
import zlib


class Image:
    """An RGBA8 image stored as one bytearray, row-major."""

    def __init__(self, width, height, fill=(0, 0, 0, 0)):
        self.width = width
        self.height = height
        self.data = bytearray(bytes(fill) * (width * height))

    def fill_rect(self, x, y, w, h, rgba):
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.width, x + w), min(self.height, y + h)
        if x1 <= x0 or y1 <= y0:
            return
        row = bytes(rgba) * (x1 - x0)
        for yy in range(y0, y1):
            o = (yy * self.width + x0) * 4
            self.data[o : o + len(row)] = row

    def set(self, x, y, rgba):
        if 0 <= x < self.width and 0 <= y < self.height:
            o = (y * self.width + x) * 4
            self.data[o : o + 4] = bytes(rgba)

    def get(self, x, y):
        o = (y * self.width + x) * 4
        return tuple(self.data[o : o + 4])

    def blit(self, src, dx, dy):
        for yy in range(src.height):
            if not 0 <= dy + yy < self.height:
                continue
            so = yy * src.width * 4
            do = ((dy + yy) * self.width + dx) * 4
            self.data[do : do + src.width * 4] = src.data[so : so + src.width * 4]


def _chunk(kind, payload):
    out = struct.pack(">I", len(payload)) + kind + payload
    return out + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)


def write_png(path, img):
    raw = bytearray()
    stride = img.width * 4
    for y in range(img.height):
        raw.append(0)
        raw += img.data[y * stride : (y + 1) * stride]
    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n")
        fh.write(
            _chunk(b"IHDR", struct.pack(">IIBBBBB", img.width, img.height, 8, 6, 0, 0, 0))
        )
        fh.write(_chunk(b"IDAT", zlib.compress(bytes(raw), 9)))
        fh.write(_chunk(b"IEND", b""))


def read_png(path):
    """Read a PNG file into an RGBA8 Image (see decode_png)."""
    with open(path, "rb") as fh:
        return decode_png(fh.read(), path)


def _unfilter(raw, pos, rows, stride, bpp):
    """Undo the per-row filters of `rows` rows of `stride` bytes starting at
    raw[pos]; returns (list of row bytearrays, next pos)."""
    out = []
    prev = bytearray(stride)
    for _ in range(rows):
        f = raw[pos]
        line = bytearray(raw[pos + 1 : pos + 1 + stride])
        pos += stride + 1
        if f == 1:
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 255
        elif f == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 255
        elif f == 3:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 255
        elif f == 4:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                q = a + b - c
                pa, pb, pc = abs(q - a), abs(q - b), abs(q - c)
                pr = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 255
        out.append(line)
        prev = line
    return out, pos


_ADAM7 = ((0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4),
          (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2))


def decode_png(blob, name="PNG"):
    """Decode an 8-bit-per-sample PNG of any colour type (grey, RGB,
    palette, grey+alpha, RGBA; tRNS honoured), interlaced or not, into an
    RGBA8 Image."""
    if blob[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("%s: not a PNG" % name)
    pos, idat, w = 8, bytearray(), 0
    plte, trns = b"", b""
    while pos < len(blob):
        (n,) = struct.unpack(">I", blob[pos : pos + 4])
        kind = blob[pos + 4 : pos + 8]
        body = blob[pos + 8 : pos + 8 + n]
        pos += 12 + n
        if kind == b"IHDR":
            w, h, depth, ctype, _, _, inter = struct.unpack(">IIBBBBB", body)
            if depth != 8 or ctype not in (0, 2, 3, 4, 6):
                raise ValueError("%s: unsupported PNG format" % name)
        elif kind == b"PLTE":
            plte = body
        elif kind == b"tRNS":
            trns = body
        elif kind == b"IDAT":
            idat += body
        elif kind == b"IEND":
            break
    bpp = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[ctype]
    if ctype == 3:
        pal = []
        for k in range(len(plte) // 3):
            a = trns[k] if k < len(trns) else 255
            pal.append(bytes(plte[k * 3 : k * 3 + 3]) + bytes((a,)))
    key = None
    if ctype == 0 and len(trns) >= 2:
        key = struct.unpack(">H", trns[:2])[0] & 255
    elif ctype == 2 and len(trns) >= 6:
        key = tuple(v & 255 for v in struct.unpack(">HHH", trns[:6]))

    def px(line, x):
        o = x * bpp
        if ctype == 6:
            return bytes(line[o : o + 4])
        if ctype == 3:
            return pal[line[o]]
        if ctype == 2:
            rgb = tuple(line[o : o + 3])
            return bytes(rgb) + bytes((0 if rgb == key else 255,))
        g = line[o]
        if ctype == 4:
            return bytes((g, g, g, line[o + 1]))
        return bytes((g, g, g, 0 if g == key else 255))

    raw = zlib.decompress(bytes(idat))
    img = Image(w, h)
    passes = _ADAM7 if inter else ((0, 0, 1, 1),)
    pos = 0
    for x0, y0, dx, dy in passes:
        pw = (w - x0 + dx - 1) // dx if w > x0 else 0
        ph = (h - y0 + dy - 1) // dy if h > y0 else 0
        if pw == 0 or ph == 0:
            continue
        lines, pos = _unfilter(raw, pos, ph, pw * bpp, bpp)
        for j, line in enumerate(lines):
            y = y0 + j * dy
            if ctype == 6 and dx == 1:
                img.data[y * w * 4 : (y + 1) * w * 4] = line
                continue
            for i in range(pw):
                x = x0 + i * dx
                o = (y * w + x) * 4
                img.data[o : o + 4] = px(line, i)
    return img
