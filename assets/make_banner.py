import pathlib
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parent
FONT = ROOT / "fonts" / "ComicNeue-Bold.ttf"
ICON = ROOT / "icons" / "umg_square_1024.png"
S = 2
W, H = 900 * S, 260 * S
INK = (23, 20, 33)


def checker(w, h, cell):
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(0, h, cell):
        for x in range(0, w, cell):
            c = (232, 232, 234, 255) if ((x // cell) + (y // cell)) % 2 == 0 else (204, 206, 210, 255)
            d.rectangle([x, y, x + cell - 1, y + cell - 1], fill=c)
    return img


def outlined(d, xy, text, font, fill, stroke):
    d.text((xy[0] + 3 * S, xy[1] + 4 * S), text, font=font, anchor="ls", fill=INK, stroke_width=stroke, stroke_fill=INK)
    d.text(xy, text, font=font, anchor="ls", fill=fill, stroke_width=stroke, stroke_fill=INK)


def main():
    img = checker(W, H, 52 * S)
    size = 196 * S
    x0, y0 = 46 * S, (H - size) // 2
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x0 + 6 * S, y0 + 10 * S, x0 + size + 6 * S, y0 + size + 10 * S], radius=42 * S, fill=(0, 0, 0, 90))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(9 * S)))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([x0, y0, x0 + size, y0 + size], radius=42 * S, fill=(255, 255, 255, 255))
    inner = 14 * S
    icon = Image.open(ICON).convert("RGBA").resize((size - inner * 2, size - inner * 2), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, icon.size[0] - 1, icon.size[1] - 1], radius=30 * S, fill=255)
    img.paste(icon, (x0 + inner, y0 + inner), mask)
    d = ImageDraw.Draw(img)
    outlined(d, (290 * S, 128 * S), "untitled", ImageFont.truetype(str(FONT), 92 * S), (255, 255, 255), 7 * S)
    outlined(d, (294 * S, 206 * S), "momentum game", ImageFont.truetype(str(FONT), 62 * S), (255, 210, 64), 6 * S)
    img = img.resize((900, 260), Image.LANCZOS)
    out = HERE / "banner.png"
    img.save(out)
    print("wrote", out)


if __name__ == "__main__":
    main()
