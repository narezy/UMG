import math
import sys
from PIL import Image, ImageDraw

INK = (23, 20, 33, 255)
N = 256
OUT = sys.argv[1]


def canvas():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save(img, name):
    img.resize((64, 64), Image.LANCZOS).save(f"{OUT}/{name}.png")


img, d = canvas()
d.polygon([(28, 122), (226, 42), (178, 214), (124, 168)], fill=INK)
d.polygon([(124, 168), (110, 206), (100, 150)], fill=INK)
d.polygon([(100, 150), (124, 168), (200, 72)], fill=(0, 0, 0, 0))
d.line([(102, 150), (196, 76)], fill=(255, 255, 255, 0), width=14)
save(img, "telegram")

img, d = canvas()
d.rounded_rectangle([30, 62, 226, 200], radius=60, fill=INK)
d.polygon([(46, 70), (80, 44), (104, 70)], fill=INK)
d.polygon([(152, 70), (176, 44), (210, 70)], fill=INK)
d.ellipse([78, 104, 116, 146], fill=(0, 0, 0, 0))
d.ellipse([140, 104, 178, 146], fill=(0, 0, 0, 0))
save(img, "discord")

img, d = canvas()
d.ellipse([22, 22, 234, 234], fill=INK)
d.ellipse([62, 70, 194, 186], fill=(0, 0, 0, 0))
d.polygon([(66, 102), (70, 50), (106, 78)], fill=(0, 0, 0, 0))
d.polygon([(190, 102), (186, 50), (150, 78)], fill=(0, 0, 0, 0))
d.rectangle([100, 180, 156, 236], fill=(0, 0, 0, 0))
save(img, "github")
