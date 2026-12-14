import sys, math
from PIL import Image, ImageDraw, ImageFilter

SS = 4
N = 1024 * SS
CLEAR = (0, 0, 0, 0)

def layer(): return Image.new("RGBA", (N, N), CLEAR)
def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))
def vgradient(top, bottom):
    g = Image.new("RGBA", (N, N)); gd = ImageDraw.Draw(g)
    for y in range(N): gd.line([(0, y), (N, y)], fill=lerp(top, bottom, y / N))
    return g

inset, radius = 100 * SS, 185 * SS
mask = Image.new("L", (N, N), 0)
ImageDraw.Draw(mask).rounded_rectangle([inset, inset, N - inset, N - inset], radius=radius, fill=255)

canvas = layer()
# 바닥 그림자
sh = layer()
ImageDraw.Draw(sh).rounded_rectangle([inset, inset + 14 * SS, N - inset, N - inset + 14 * SS], radius=radius, fill=(0, 0, 0, 120))
canvas = Image.alpha_composite(canvas, sh.filter(ImageFilter.GaussianBlur(20 * SS)))

# 본체: 하늘색 → 보라 그라데이션 + 왼쪽 위 부드러운 빛
body = vgradient((76, 156, 255, 255), (102, 52, 230, 255))
glow = layer()
ImageDraw.Draw(glow).ellipse([-150 * SS, -250 * SS, 650 * SS, 550 * SS], fill=(255, 255, 255, 70))
body = Image.alpha_composite(body, glow.filter(ImageFilter.GaussianBlur(120 * SS)))
clipped = layer(); clipped.paste(body, (0, 0), mask)
canvas = Image.alpha_composite(canvas, clipped)

cx, cy = N // 2 - 20 * SS, N // 2 + 30 * SS

# 이전 방향(가로) 화면: 반투명 흰 윤곽(섞어서 합성)
ghost = layer()
lw, lh = 480 * SS, 300 * SS
ImageDraw.Draw(ghost).rounded_rectangle([cx - lw // 2, cy - lh // 2, cx + lw // 2, cy + lh // 2],
                                        radius=36 * SS, outline=(255, 255, 255, 95), width=16 * SS)
canvas = Image.alpha_composite(canvas, ghost)

# 현재 방향(세로) 화면: 흰 테두리 + 안쪽 화면 그라데이션, 살짝 그림자
pw, ph = 300 * SS, 480 * SS
frame = [cx - pw // 2, cy - ph // 2, cx + pw // 2, cy + ph // 2]
fsh = layer()
ImageDraw.Draw(fsh).rounded_rectangle([frame[0], frame[1] + 10 * SS, frame[2], frame[3] + 10 * SS], radius=44 * SS, fill=(30, 10, 90, 110))
canvas = Image.alpha_composite(canvas, fsh.filter(ImageFilter.GaussianBlur(14 * SS)))
fr = layer(); ImageDraw.Draw(fr).rounded_rectangle(frame, radius=44 * SS, fill=(255, 255, 255, 255))
canvas = Image.alpha_composite(canvas, fr)
inner = 24 * SS
screen_mask = Image.new("L", (N, N), 0)
ImageDraw.Draw(screen_mask).rounded_rectangle([frame[0] + inner, frame[1] + inner, frame[2] - inner, frame[3] - inner], radius=22 * SS, fill=255)
scr = layer(); scr.paste(vgradient((92, 170, 255, 255), (88, 70, 235, 255)), (0, 0), screen_mask)
canvas = Image.alpha_composite(canvas, scr)

# 시계 방향 회전 화살표: 오른쪽 위 호 + 접선 방향 화살촉
arrow = layer(); ad = ImageDraw.Draw(arrow)
stroke = 30 * SS
r_out = 350 * SS
r_mid = r_out - stroke / 2                  # PIL arc 폭은 안쪽으로 그려진다
start, end = -96, -26
ad.arc([cx - r_out, cy - r_out, cx + r_out, cy + r_out], start=start, end=end, fill=(255, 255, 255, 255), width=stroke)
th = math.radians(end)
ex, ey = cx + r_mid * math.cos(th), cy + r_mid * math.sin(th)
tx, ty = -math.sin(th), math.cos(th)          # 시계 방향 접선
nx, ny = math.cos(th), math.sin(th)           # 바깥 방향
L, W = 92 * SS, 58 * SS
ad.polygon([(ex + L * tx, ey + L * ty), (ex + W * nx, ey + W * ny), (ex - W * nx, ey - W * ny)], fill=(255, 255, 255, 255))
# 호 시작점 둥글게
t0 = math.radians(start)
sx, sy = cx + r_mid * math.cos(t0), cy + r_mid * math.sin(t0)
ad.ellipse([sx - stroke / 2, sy - stroke / 2, sx + stroke / 2, sy + stroke / 2], fill=(255, 255, 255, 255))
canvas = Image.alpha_composite(canvas, arrow)

canvas.resize((1024, 1024), Image.LANCZOS).save(sys.argv[1])
