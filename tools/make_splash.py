import pathlib
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONT = ROOT / "fonts" / "ComicNeue-Bold.ttf"
W, H = 1920, 1080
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
    d.text((xy[0] + 6, xy[1] + 9), text, font=font, anchor="ms", fill=INK, stroke_width=stroke, stroke_fill=INK)
    d.text(xy, text, font=font, anchor="ms", fill=fill, stroke_width=stroke, stroke_fill=INK)


def main():
    img = checker(W, H, 135)
    d = ImageDraw.Draw(img)
    outlined(d, (W // 2, 560), "untitled", ImageFont.truetype(str(FONT), 230), (255, 255, 255), 16)
    outlined(d, (W // 2, 730), "momentum game", ImageFont.truetype(str(FONT), 150), (255, 210, 64), 13)
    out = ROOT / "icons" / "splash.png"
    img.convert("RGB").save(out)
    print("wrote", out)


if __name__ == "__main__":
    main()
