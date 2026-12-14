import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = sys.argv[1]; OUT = sys.argv[2]
W, H = 2560, 1280
FONT = "/System/Library/Fonts/SFNS.ttf"

def font(size, weight):
    f = ImageFont.truetype(FONT, size)
    f.set_variation_by_name(weight)
    return f

def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))

# 배경: 대각선 그라데이션 + 흐린 빛 두 개
bg = Image.new("RGBA", (W, H))
px = ImageDraw.Draw(bg)
c1, c2 = (12, 16, 38, 255), (34, 22, 82, 255)
for x in range(W):
    px.line([(x, 0), (x, H)], fill=lerp(c1, c2, x / W))
glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
g = ImageDraw.Draw(glow)
g.ellipse([-300, -400, 1100, 900], fill=(70, 140, 255, 70))
g.ellipse([1500, 500, 2900, 1700], fill=(140, 70, 255, 80))
bg = Image.alpha_composite(bg, glow.filter(ImageFilter.GaussianBlur(220)))

d = ImageDraw.Draw(bg)

# 왼쪽: 아이콘, 제목, 설명, 배지
icon = Image.open(f"{S}/icon-1024.png").convert("RGBA").resize((300, 300), Image.LANCZOS)
bg.alpha_composite(icon, (150, 230))
d.text((170, 560), "DisplayRotator", font=font(124, "Bold"), fill=(255, 255, 255, 255))
sub = font(54, "Regular")
d.text((172, 730), "Rotate your MacBook's built-in display", font=sub, fill=(200, 205, 230, 255))
d.text((172, 800), "right from the menu bar.", font=sub, fill=(200, 205, 230, 255))

pill_font = font(36, "Semibold")
pills = Image.new("RGBA", (W, H), (0, 0, 0, 0))
pd = ImageDraw.Draw(pills)
x = 172
for label in ["Apple Silicon", "macOS 13+", "Notarized"]:
    tw = pd.textlength(label, font=pill_font)
    box = [x, 930, x + tw + 64, 1000]
    pd.rounded_rectangle(box, radius=35, fill=(255, 255, 255, 24), outline=(255, 255, 255, 80), width=2)
    pd.text((x + 32, 942), label, font=pill_font, fill=(235, 238, 255, 255))
    x = box[2] + 22
bg = Image.alpha_composite(bg, pills)
d = ImageDraw.Draw(bg)

# 오른쪽: 메뉴바 띠 + 상태 아이콘, 메뉴, 확인창
menu = Image.open(f"{S}/menu.png").convert("RGBA")
confirm = Image.open(f"{S}/confirm.png").convert("RGBA")
status = Image.open(f"{S}/statusitem-open.png").convert("RGBA")

mx, my = 1380, 148
strip = Image.new("RGBA", (W, H), (0, 0, 0, 0))
ImageDraw.Draw(strip).rounded_rectangle([1290, 112, 2470, 176], radius=18, fill=(255, 255, 255, 26))
sd = ImageDraw.Draw(strip)
clock = "Mon 9:41 AM"
cf = font(30, "Medium")
sd.text((2470 - 36 - sd.textlength(clock, font=cf), 125), clock, font=cf, fill=(255, 255, 255, 190))
bg = Image.alpha_composite(bg, strip)
# 메뉴 창 캡처에는 그림자 여백이 있다. 메뉴 본문 왼쪽 위에 상태 아이콘을 맞춘다.
bg.alpha_composite(status, (mx + 48 + 6, 120))
bg.alpha_composite(menu, (mx, my))
bg.alpha_composite(confirm, (1760, 600))

bg.convert("RGB").save(OUT, optimize=True)
print(OUT, bg.size)
