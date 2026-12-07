import sys
from PIL import Image, ImageDraw, ImageFont

out = sys.argv[1]
font_path = sys.argv[2]
n = 256
img = Image.new("RGB", (n, n))
d = ImageDraw.Draw(img)
for y in range(4):
    for x in range(4):
        c = (232, 232, 234) if (x + y) % 2 == 0 else (196, 198, 202)
        d.rectangle([x * 64, y * 64, x * 64 + 63, y * 64 + 63], fill=c)
font = ImageFont.truetype(font_path, 120)
d.text((n / 2 + 4, n / 2 + 6), "umg", font=font, anchor="mm", fill=(40, 40, 48))
d.text((n / 2, n / 2), "umg", font=font, anchor="mm", fill=(255, 255, 255), stroke_width=5, stroke_fill=(40, 40, 48))
img.save(out)
