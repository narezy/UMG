import sys
from PIL import Image, ImageDraw, ImageFont

font_path = sys.argv[1]
out = sys.argv[2]


def checker(n, cells):
    img = Image.new("RGBA", (n, n))
    d = ImageDraw.Draw(img)
    s = n / cells
    for y in range(cells):
        for x in range(cells):
            c = (232, 232, 234, 255) if (x + y) % 2 == 0 else (196, 198, 202, 255)
            d.rectangle([x * s, y * s, (x + 1) * s - 1, (y + 1) * s - 1], fill=c)
    return img


def text(img, size, cx, cy):
    d = ImageDraw.Draw(img)
    font = ImageFont.truetype(font_path, size)
    sw = max(3, size // 22)
    d.text((cx + size * 0.03, cy + size * 0.05), "umg", font=font, anchor="mm", fill=(40, 40, 48, 255))
    d.text((cx, cy), "umg", font=font, anchor="mm", fill=(255, 255, 255, 255), stroke_width=sw, stroke_fill=(40, 40, 48, 255))


checker(432, 6).save(out + "/adaptive_bg.png")
fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
text(fg, 108, 216, 212)
fg.save(out + "/adaptive_fg.png")
mono = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
ImageDraw.Draw(mono).text((216, 212), "umg", font=ImageFont.truetype(font_path, 108), anchor="mm", fill=(255, 255, 255, 255))
mono.save(out + "/adaptive_mono.png")
main = checker(192, 4)
text(main, 74, 96, 94)
main.save(out + "/main_192.png")
