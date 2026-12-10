import sys
from PIL import Image, ImageDraw, ImageFont

src, dst = sys.argv[1], sys.argv[2]
sizes = [int(s) for s in sys.argv[3].split(",")]
out = ["#pragma once", "#include <stdint.h>", "#include \"text.h\""]
names = []
for size in sizes:
    font = ImageFont.truetype(src, size)
    asc, desc = font.getmetrics()
    glyphs = []
    cells = []
    for c in range(32, 127):
        ch = chr(c)
        x0, y0, x1, y1 = font.getbbox(ch, anchor="ls")
        w, h = max(x1 - x0, 0), max(y1 - y0, 0)
        img = Image.new("L", (w + 2, h + 2), 0)
        if w and h:
            ImageDraw.Draw(img).text((1 - x0, 1 - y0), ch, font=font, anchor="ls", fill=255)
        glyphs.append([x0 - 1, y0 - 1, w + 2, h + 2, round(font.getlength(ch))])
        cells.append(img)
    aw = 1024
    x = y = rowh = 0
    pos = []
    for img in cells:
        if x + img.width > aw:
            x = 0
            y += rowh + 1
            rowh = 0
        pos.append((x, y))
        x += img.width + 1
        rowh = max(rowh, img.height)
    ah = y + rowh + 1
    atlas = Image.new("L", (aw, ah), 0)
    for img, p in zip(cells, pos):
        atlas.paste(img, p)
    n = f"font{size}"
    names.append(n)
    out.append(f"static const Glyph {n}_g[95] = {{")
    out.append(",".join(f"{{{p[0]},{p[1]},{g[2]},{g[3]},{g[0]},{g[1]},{g[4]}}}" for g, p in zip(glyphs, pos)))
    out.append("};")
    data = atlas.tobytes()
    out.append(f"static const uint8_t {n}_px[{len(data)}] = {{")
    for i in range(0, len(data), 64):
        out.append(",".join(str(b) for b in data[i:i + 64]) + ",")
    out.append("};")
    out.append(f"static const Font {n} = {{{size}, {asc}, {desc}, {aw}, {ah}, {n}_g, {n}_px}};")
open(dst, "w").write("\n".join(out) + "\n")
