"""Draw two mockup screenshots: Option 1 (2D top-down) and Option 3 (low-poly 3D)."""
import math
import random
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
W, H = 1280, 720
SIDE = 240
VW = W - SIDE
S = 2  # supersampling factor

BLUE = (60, 120, 225)
BLUE_D = (30, 62, 135)
RED = (215, 60, 50)
RED_D = (125, 30, 25)
FONT_B = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_R = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def font(size, bold=True):
    return ImageFont.truetype(FONT_B if bold else FONT_R, int(size * S))


class Canvas:
    """Draw in logical (1x) coordinates onto an S-times larger image."""

    def __init__(self, img, ox=0, oy=0):
        self.img = img
        self.d = ImageDraw.Draw(img, "RGBA")
        self.ox, self.oy = ox, oy

    def _p(self, pts):
        return [((x + self.ox) * S, (y + self.oy) * S) for x, y in pts]

    def poly(self, pts, fill=None, outline=None, width=1):
        p = self._p(pts)
        if fill:
            self.d.polygon(p, fill=fill)
        if outline:
            self.d.line(p + [p[0]], fill=outline, width=int(width * S), joint="curve")

    def rect(self, x, y, w, h, fill=None, outline=None, width=1):
        self.poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], fill, outline, width)

    def circle(self, x, y, r, fill=None, outline=None, width=1):
        x, y = x + self.ox, y + self.oy
        self.d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S],
                       fill=fill, outline=outline, width=int(width * S) if outline else 0)

    def ellipse(self, x, y, rx, ry, fill=None):
        x, y = x + self.ox, y + self.oy
        self.d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=fill)

    def line(self, pts, fill, width=1):
        self.d.line(self._p(pts), fill=fill, width=max(1, int(width * S)), joint="curve")

    def text(self, x, y, s, size, fill=(230, 230, 230), bold=True, anchor="la"):
        self.d.text(((x + self.ox) * S, (y + self.oy) * S), s, font=font(size, bold),
                    fill=fill, anchor=anchor)


def rot_pts(pts, ang, ox, oy):
    ca, sa = math.cos(ang), math.sin(ang)
    return [(ox + x * ca - y * sa, oy + x * sa + y * ca) for x, y in pts]


def rect_pts(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def shade(col, k):
    return tuple(max(0, min(255, int(c * k))) for c in col[:3])


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def textured(size, c_dark, c_light, blotch=10, sigma=60):
    """Two-colour noisy texture (no numpy needed)."""
    w, h = size
    coarse = Image.effect_noise((max(1, w // blotch), max(1, h // blotch)), sigma)
    coarse = coarse.resize((w, h), Image.BICUBIC)
    fine = Image.effect_noise((w, h), 30)
    m = Image.blend(coarse, fine, 0.35)
    return Image.composite(Image.new("RGB", size, c_light), Image.new("RGB", size, c_dark), m)


def soft_mask(size, draw_fn, blur):
    m = Image.new("L", size, 0)
    draw_fn(ImageDraw.Draw(m))
    m = m.filter(ImageFilter.GaussianBlur(blur))
    return m.point(lambda v: max(0, min(255, (v - 70) * 3)))


# ---------------------------------------------------------------- 2D sprites
def tank2d(c, x, y, ang, team, s=1.0, shadow=True):
    col, dark = team
    L, Wd = 28 * s, 20 * s
    if shadow:
        c.poly(rot_pts(rect_pts(-L / 2, -Wd / 2, L / 2, Wd / 2), ang, x + 4 * s, y + 4 * s), fill=(0, 0, 0, 80))
    for y0, y1 in ((-Wd / 2, -Wd / 2 + 5 * s), (Wd / 2 - 5 * s, Wd / 2)):
        c.poly(rot_pts(rect_pts(-L / 2, y0, L / 2, y1), ang, x, y), fill=(45, 45, 48))
        for i in range(7):
            tx = -L / 2 + 2 * s + i * 4 * s
            c.line(rot_pts([(tx, y0), (tx, y1)], ang, x, y), fill=(80, 80, 82), width=0.8 * s)
    c.poly(rot_pts(rect_pts(-L / 2 + 2 * s, -Wd / 2 + 4 * s, L / 2 - 2 * s, Wd / 2 - 4 * s), ang, x, y),
           fill=col, outline=dark, width=s)
    c.poly(rot_pts(rect_pts(L / 2 - 6 * s, -Wd / 2 + 4 * s, L / 2 - 2 * s, Wd / 2 - 4 * s), ang, x, y),
           fill=shade(col, 1.25))
    c.poly(rot_pts(rect_pts(2 * s, -1.6 * s, L / 2 + 9 * s, 1.6 * s), ang, x, y), fill=(55, 55, 58))
    tx, ty = rot_pts([(-2 * s, 0)], ang, x, y)[0]
    c.circle(tx, ty, 6.5 * s, fill=shade(col, 0.85), outline=dark, width=s)
    c.circle(tx - 1.5 * s, ty - 1.5 * s, 2 * s, fill=shade(col, 1.3))


def soldier2d(c, x, y, ang, team, rocket=False, s=1.0):
    col, dark = team
    c.circle(x + 2 * s, y + 2 * s, 5 * s, fill=(0, 0, 0, 70))
    if rocket:
        c.poly(rot_pts(rect_pts(-7 * s, -3 * s, -3 * s, 3 * s), ang, x, y), fill=(80, 85, 60))
    c.circle(x, y, 4.8 * s, fill=col, outline=(20, 20, 20), width=0.8 * s)
    if rocket:
        c.line(rot_pts([(-4 * s, 3.5 * s), (10 * s, 3.5 * s)], ang, x, y), fill=(95, 100, 70), width=3.2 * s)
    else:
        c.line(rot_pts([(0, 2 * s), (9 * s, 2 * s)], ang, x, y), fill=(25, 25, 25), width=1.6 * s)
    c.circle(x, y, 2.4 * s, fill=dark)


def harvester2d(c, x, y, ang, team, s=1.0):
    col, dark = team
    L, Wd = 36 * s, 22 * s
    c.poly(rot_pts(rect_pts(-L / 2, -Wd / 2, L / 2, Wd / 2), ang, x + 5 * s, y + 5 * s), fill=(0, 0, 0, 80))
    c.poly(rot_pts(rect_pts(-L / 2, -Wd / 2, L / 2, Wd / 2), ang, x, y), fill=(50, 50, 52))
    c.poly(rot_pts(rect_pts(-L / 2 + 2 * s, -Wd / 2 + 3 * s, L / 2 - 12 * s, Wd / 2 - 3 * s), ang, x, y),
           fill=(120, 120, 115), outline=(60, 60, 60), width=s)
    for px, py in ((-12, -3), (-7, 2), (-3, -4), (-10, 4), (0, 1), (-5, -1)):
        cx, cy = rot_pts([(px * s, py * s)], ang, x, y)[0]
        c.circle(cx, cy, 2.6 * s, fill=(235, 195, 60))
    c.poly(rot_pts(rect_pts(L / 2 - 11 * s, -Wd / 2 + 2 * s, L / 2 - 1 * s, Wd / 2 - 2 * s), ang, x, y),
           fill=col, outline=dark, width=s)
    c.poly(rot_pts(rect_pts(L / 2 - 4 * s, -Wd / 2 + 4 * s, L / 2 - 2 * s, Wd / 2 - 4 * s), ang, x, y),
           fill=(160, 210, 240))


def tree2d(c, x, y, r):
    c.ellipse(x + r * 0.5, y + r * 0.5, r, r * 0.9, fill=(0, 0, 0, 70))
    c.circle(x, y, r, fill=(40, 85, 40))
    c.circle(x - r * 0.25, y - r * 0.25, r * 0.65, fill=(55, 110, 50))
    c.circle(x - r * 0.4, y - r * 0.4, r * 0.3, fill=(80, 140, 65))


def building2d(c, x, y, w, h, team, kind):
    col, dark = team
    c.rect(x + 9, y + 9, w, h, fill=(0, 0, 0, 85))
    wall, roof = (120, 122, 128), (160, 163, 168)
    c.rect(x, y, w, h, fill=wall, outline=(45, 45, 50), width=1.5)
    c.rect(x + 4, y + 4, w - 8, h - 8, fill=roof)
    if kind == "hq":
        c.rect(x + 4, y + 4, w - 8, 10, fill=col)
        c.rect(x + 18, y + 24, w - 50, h - 38, fill=(135, 138, 145), outline=(80, 80, 85))
        c.circle(x + w - 22, y + h - 22, 14, fill=(95, 98, 104), outline=(240, 240, 240), width=1.5)
        c.text(x + w - 22, y + h - 22, "H", 13, anchor="mm")
        c.circle(x + 34, y + 44, 9, fill=(210, 210, 215), outline=(90, 90, 95))
        c.line([(x + 34, y + 44), (x + 44, y + 36)], fill=(90, 90, 95), width=2)
        for cx, cy in ((x + 6, y + h - 6), (x + w - 6, y + 18)):
            c.circle(cx, cy, 3, fill=(255, 230, 120))
    elif kind == "power":
        c.rect(x + 4, y + h - 12, w - 8, 8, fill=col)
        for cy in (y + h * 0.3, y + h * 0.62):
            c.circle(x + w / 2, cy, w * 0.32, fill=(205, 205, 200), outline=(110, 110, 110))
            c.circle(x + w / 2, cy, w * 0.2, fill=(60, 62, 66))
            c.circle(x + w / 2 - 4, cy - 5, w * 0.12, fill=(235, 235, 235, 120))
    elif kind == "barracks":
        c.rect(x + 4, y + 4, w - 8, (h - 8) / 2, fill=shade(col, 0.95))
        c.rect(x + 4, y + h / 2, w - 8, (h - 8) / 2, fill=shade(col, 0.7))
        c.line([(x + 4, y + h / 2), (x + w - 4, y + h / 2)], fill=shade(col, 1.3), width=2)
        c.line([(x + w - 10, y - 8), (x + w - 10, y + 8)], fill=(60, 60, 60), width=1.5)
        c.poly([(x + w - 10, y - 8), (x + w + 4, y - 4), (x + w - 10, y)], fill=col)
    elif kind == "factory":
        c.rect(x + 4, y + 4, w - 8, 8, fill=col)
        for i in range(4):
            c.rect(x + 12 + i * (w - 24) / 4, y + 18, (w - 24) / 4 - 6, h - 40, fill=(110, 140, 165),
                   outline=(80, 80, 85))
        dw = w * 0.5
        c.rect(x + (w - dw) / 2, y + h - 12, dw, 10, fill=(40, 40, 40))
        for i in range(8):
            bx = x + (w - dw) / 2 + i * dw / 8
            c.poly([(bx, y + h - 12), (bx + dw / 16, y + h - 12), (bx + dw / 8 - 2, y + h - 2),
                    (bx + dw / 16 - 2, y + h - 2)], fill=(230, 190, 40))
    elif kind == "refinery":
        c.rect(x + 4, y + 4, 8, h - 8, fill=col)
        c.circle(x + w * 0.62, y + h * 0.45, h * 0.32, fill=(190, 190, 185), outline=(90, 90, 90), width=1.5)
        c.circle(x + w * 0.62, y + h * 0.45, h * 0.16, fill=col)
        c.rect(x + 18, y + h - 22, w * 0.35, 14, fill=(150, 125, 60), outline=(90, 80, 50))


def crystal(c, x, y, s):
    c.poly([(x, y - 7 * s), (x + 4 * s, y), (x, y + 3 * s), (x - 4 * s, y)], fill=(225, 175, 40),
           outline=(140, 95, 20), width=0.6)
    c.poly([(x, y - 7 * s), (x + 4 * s, y), (x, y)], fill=(255, 225, 110))


def explosion(img, x, y, r):
    """Soft glowing blast composited onto img (logical coords)."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    lc = Canvas(layer)
    lc.circle(x, y, r * 1.6, fill=(255, 120, 20, 90))
    lc.circle(x, y, r, fill=(255, 160, 40, 220))
    lc.circle(x - r * 0.2, y - r * 0.2, r * 0.6, fill=(255, 220, 120, 255))
    lc.circle(x - r * 0.25, y - r * 0.25, r * 0.3, fill=(255, 255, 230, 255))
    layer = layer.filter(ImageFilter.GaussianBlur(2 * S))
    img.paste(layer, (0, 0), layer)
    c = Canvas(img)
    rnd = random.Random(int(x * 13 + y))
    for _ in range(5):
        a = rnd.random() * 6.28
        d = r * (1.0 + rnd.random() * 0.6)
        c.circle(x + math.cos(a) * d, y + math.sin(a) * d - r * 0.6, r * (0.35 + rnd.random() * 0.3),
                 fill=(70, 70, 70, 110))
    for _ in range(8):
        a = rnd.random() * 6.28
        d = r * (1.4 + rnd.random())
        c.circle(x + math.cos(a) * d, y + math.sin(a) * d, 1.3, fill=(255, 200, 80))


def tracer(c, a, b):
    c.line([a, b], fill=(255, 230, 120, 90), width=4)
    c.line([a, b], fill=(255, 250, 200), width=1.5)
    c.circle(a[0], a[1], 4, fill=(255, 240, 150, 200))


def health_bar(c, x, y, frac, w=26):
    c.rect(x - w / 2 - 1, y - 1, w + 2, 6, fill=(0, 0, 0, 200))
    col = (90, 230, 90) if frac > 0.6 else (240, 210, 60) if frac > 0.3 else (235, 70, 50)
    c.rect(x - w / 2, y, w * frac, 4, fill=col)


def brackets(c, x, y, r, col=(130, 255, 130)):
    k = r * 0.45
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = x + sx * r, y + sy * r
            c.line([(cx, cy - sy * k), (cx, cy), (cx - sx * k, cy)], fill=col, width=1.5)


# ---------------------------------------------------------------- 2D scene
def scene_2d():
    size = (VW * S, H * S)
    img = textured(size, (78, 122, 58), (104, 148, 72), blotch=14 * S)

    def dirt_shapes(d):
        k = S
        d.line([(0, 700 * k), (260 * k, 560 * k), (560 * k, 420 * k), (820 * k, 230 * k), (1040 * k, 120 * k)],
               fill=255, width=46 * k)
        d.ellipse([60 * k, 360 * k, 470 * k, 720 * k], fill=255)
        d.ellipse([760 * k, -40 * k, 1100 * k, 220 * k], fill=255)
    dirt = textured(size, (138, 112, 76), (166, 140, 98), blotch=6 * S)
    img.paste(dirt, (0, 0), soft_mask(size, dirt_shapes, 10 * S))

    ore = textured(size, (150, 120, 60), (185, 155, 80), blotch=4 * S)
    img.paste(ore, (0, 0), soft_mask(size, lambda d: d.ellipse([480 * S, 560 * S, 700 * S, 700 * S], fill=255), 12 * S))

    sand_m = soft_mask(size, lambda d: d.ellipse([350 * S, 90 * S, 560 * S, 230 * S], fill=255), 8 * S)
    img.paste(Image.new("RGB", size, (190, 175, 130)), (0, 0), sand_m)
    water = textured(size, (45, 95, 150), (70, 125, 180), blotch=8 * S)
    img.paste(water, (0, 0), soft_mask(size, lambda d: d.ellipse([362 * S, 100 * S, 548 * S, 220 * S], fill=255), 6 * S))

    c = Canvas(img)
    rnd = random.Random(3)
    for _ in range(140):  # grass tufts
        x, y = rnd.random() * VW, rnd.random() * H
        c.line([(x, y), (x + 1, y - 4)], fill=(60, 100, 45, 160), width=1)
    for x, y, r in ((620, 140, 10), (300, 300, 8), (960, 420, 12), (90, 300, 7)):  # rocks
        c.circle(x + 3, y + 3, r, fill=(0, 0, 0, 60))
        c.poly([(x - r, y), (x - r * 0.4, y - r), (x + r * 0.7, y - r * 0.6), (x + r, y + r * 0.3),
                (x, y + r * 0.8)], fill=(130, 130, 125), outline=(80, 80, 78))
    # scorch mark
    c.ellipse(760, 300, 26, 18, fill=(30, 25, 20, 120))

    # ore crystals + harvester
    for _ in range(38):
        crystal(c, 495 + rnd.random() * 190, 575 + rnd.random() * 115, 0.8 + rnd.random() * 0.6)
    harvester2d(c, 570, 640, -0.4, (BLUE, BLUE_D))

    # player base
    building2d(c, 150, 440, 120, 96, (BLUE, BLUE_D), "hq")
    building2d(c, 30, 330, 60, 80, (BLUE, BLUE_D), "power")
    building2d(c, 30, 440, 60, 80, (BLUE, BLUE_D), "power")
    building2d(c, 310, 360, 130, 86, (BLUE, BLUE_D), "factory")
    building2d(c, 300, 500, 90, 60, (BLUE, BLUE_D), "barracks")
    building2d(c, 120, 590, 120, 80, (BLUE, BLUE_D), "refinery")
    # enemy base (top-right)
    building2d(c, 850, 20, 130, 86, (RED, RED_D), "factory")
    building2d(c, 990, 130, 60, 80, (RED, RED_D), "power")
    building2d(c, 760, -30, 70, 60, (RED, RED_D), "barracks")

    for x, y, r in ((40, 60, 22), (85, 40, 18), (130, 85, 20), (60, 130, 19), (190, 50, 17), (230, 120, 15),
                    (110, 190, 16), (980, 560, 22), (1020, 620, 20), (930, 650, 18), (1000, 690, 22),
                    (880, 700, 16), (600, 40, 15), (660, 70, 13), (520, 300, 12)):
        tree2d(c, x, y, r)

    # battle
    tracer(c, (668, 310), (768, 248))
    tracer(c, (700, 362), (812, 270))
    blue_tanks = [(640, 330, -0.55, 1.0), (690, 375, -0.6, 0.85), (600, 390, -0.5, 1.0), (650, 430, -0.62, 0.55)]
    for x, y, a, hp in blue_tanks:
        tank2d(c, x, y, a, (BLUE, BLUE_D))
    red_tanks = [(780, 240, 2.55), (830, 265, 2.6), (815, 200, 2.5)]
    for x, y, a in red_tanks:
        tank2d(c, x, y, a, (RED, RED_D))
    for i, (x, y) in enumerate(((735, 455), (752, 470), (770, 452), (745, 490))):
        soldier2d(c, x, y, -0.9, (BLUE, BLUE_D), rocket=True)
    c.line([(778, 445), (828, 290)], fill=(220, 220, 220, 120), width=3)  # rocket smoke trail
    c.circle(826, 296, 3, fill=(255, 210, 90))
    for x, y in ((870, 300), (890, 315), (880, 280)):
        soldier2d(c, x, y, 2.6, (RED, RED_D))

    # drag-selected infantry squad
    c.rect(470, 430, 120, 90, fill=(130, 255, 130, 28), outline=(130, 255, 130), width=1)
    for x, y in ((490, 450), (510, 462), (530, 448), (550, 470), (500, 485), (522, 498), (548, 492), (568, 455)):
        soldier2d(c, x, y, -0.7, (BLUE, BLUE_D))

    explosion(img, 832, 262, 18)
    explosion(img, 790, 300, 9)
    c = Canvas(img)
    for x, y, a, hp in blue_tanks:
        brackets(c, x, y, 21)
        health_bar(c, x, y - 30, hp)
    health_bar(c, 780, 212, 0.35)

    # fog of war (unexplored) at top-left
    fog = soft_mask(size, lambda d: d.polygon([(0, 0), (340 * S, 0), (0, 230 * S)], fill=255), 30 * S)
    img.paste(Image.new("RGB", size, (8, 10, 12)), (0, 0), fog.point(lambda v: int(v * 0.9)))
    return img


# ---------------------------------------------------------------- 3D renderer
def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def add(a, b): return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def mul(a, k): return (a[0] * k, a[1] * k, a[2] * k)
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    l = math.sqrt(dot(a, a)) or 1.0
    return mul(a, 1 / l)


class Cam:
    def __init__(self, eye, target, f, cx, cy):
        self.eye, self.f, self.cx, self.cy = eye, f, cx, cy
        self.fw = norm(sub(target, eye))
        self.r = norm(cross((0, 1, 0), self.fw))
        self.u = cross(self.fw, self.r)

    def depth(self, p):
        return dot(sub(p, self.eye), self.fw)

    def proj(self, p):
        d = sub(p, self.eye)
        z = max(0.1, dot(d, self.fw))
        return (self.cx + self.f * dot(d, self.r) / z, self.cy - self.f * dot(d, self.u) / z)


LIGHT = norm((-0.55, 1.0, -0.45))
HAZE = (175, 195, 205)


class Scene3D:
    def __init__(self):
        self.faces = []  # (pts, color, center_of_object)

    def _add(self, pts, color, center):
        self.faces.append((pts, color, center))

    def box(self, cx, cz, w, d, h, color, y0=0.0, ang=0.0, top=None):
        ca, sa = math.cos(ang), math.sin(ang)
        cs = [(x * ca - z * sa, x * sa + z * ca) for x, z in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]
        b = [(cx + x, y0, cz + z) for x, z in cs]
        t = [(cx + x, y0 + h, cz + z) for x, z in cs]
        ctr = (cx, y0 + h / 2, cz)
        self._add(t, top or color, ctr)
        for i in range(4):
            j = (i + 1) % 4
            self._add([b[i], b[j], t[j], t[i]], color, ctr)

    def prism(self, cx, cz, r, h, color, y0=0.0, n=10, top=None, r_top=None):
        rt = r if r_top is None else r_top
        b = [(cx + r * math.cos(2 * math.pi * i / n), y0, cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
        t = [(cx + rt * math.cos(2 * math.pi * i / n), y0 + h, cz + rt * math.sin(2 * math.pi * i / n)) for i in range(n)]
        ctr = (cx, y0 + h / 2, cz)
        self._add(t, top or color, ctr)
        for i in range(n):
            j = (i + 1) % n
            self._add([b[i], b[j], t[j], t[i]], color, ctr)

    def cone(self, cx, cz, r, h, color, y0=0.0, n=8, rot=0.0):
        b = [(cx + r * math.cos(rot + 2 * math.pi * i / n), y0, cz + r * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]
        apex = (cx, y0 + h, cz)
        ctr = (cx, y0 + h / 3, cz)
        for i in range(n):
            self._add([b[i], b[(i + 1) % n], apex], color, ctr)

    def gable(self, cx, cz, w, d, h, color, y0):
        x0, x1, z0, z1, zm = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2, cz
        ctr = (cx, y0 + h / 3, cz)
        self._add([(x0, y0, z0), (x1, y0, z0), (x1, y0 + h, zm), (x0, y0 + h, zm)], color, ctr)
        self._add([(x0, y0, z1), (x1, y0, z1), (x1, y0 + h, zm), (x0, y0 + h, zm)], color, ctr)
        self._add([(x0, y0, z0), (x0, y0, z1), (x0, y0 + h, zm)], shade(color, 0.9), ctr)
        self._add([(x1, y0, z0), (x1, y0, z1), (x1, y0 + h, zm)], shade(color, 0.9), ctr)

    def tank(self, cx, cz, ang, team):
        col, dark = team
        ca, sa = math.cos(ang), math.sin(ang)
        off = lambda x, z: (cx + x * ca - z * sa, cz + x * sa + z * ca)
        for sx in (-0.55, 0.55):
            px, pz = off(sx, 0)
            self.box(px, pz, 0.38, 2.1, 0.42, (50, 50, 52), ang=ang)
        self.box(cx, cz, 0.9, 1.9, 0.55, col, y0=0.12, ang=ang)
        tx, tz = off(0, -0.15)
        self.box(tx, tz, 0.85, 0.95, 0.35, shade(col, 0.85), y0=0.67, ang=ang)
        bx, bz = off(0, 0.95)
        self.box(bx, bz, 0.14, 1.2, 0.14, (60, 60, 62), y0=0.78, ang=ang)

    def soldier(self, cx, cz, team, rocket=False):
        col, dark = team
        self.prism(cx, cz, 0.2, 0.55, col, n=6)
        self.box(cx, cz, 0.24, 0.24, 0.2, dark, y0=0.55)
        if rocket:
            self.box(cx + 0.18, cz, 0.12, 0.12, 0.8, (95, 100, 70), y0=0.45, ang=0.0)

    def tree(self, cx, cz, s=1.0):
        self.prism(cx, cz, 0.15 * s, 0.6 * s, (100, 70, 45), n=5)
        self.cone(cx, cz, 0.95 * s, 1.7 * s, (45, 95, 45), y0=0.5 * s, rot=cx)
        self.cone(cx, cz, 0.7 * s, 1.3 * s, (60, 115, 55), y0=1.4 * s, rot=cz)

    def render(self, cam, img, ground_fn, gx, gz, step):
        c = Canvas(img)
        d = ImageDraw.Draw(img)
        # ground tiles
        z = gz[1]
        while z > gz[0]:
            x = gx[0]
            while x < gx[1]:
                col = ground_fn(x + step / 2, z - step / 2)
                col = self.lit(col, (0, 1, 0), cam.depth((x, 0, z)))
                p = [cam.proj(q) for q in ((x, 0, z), (x + step, 0, z), (x + step, 0, z - step), (x, 0, z - step))]
                p = [(a * S, b * S) for a, b in p]
                d.polygon(p, fill=col, outline=col)
                x += step
            z -= step
        # shadows
        mask = Image.new("L", img.size, 0)
        md = ImageDraw.Draw(mask)
        for pts, _, _ in self.faces:
            sp = [cam.proj(sub(p, mul(LIGHT, p[1] / LIGHT[1]))) for p in pts]
            md.polygon([(a * S, b * S) for a, b in sp], fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(1.2 * S)).point(lambda v: int(v * 0.45))
        img.paste(Image.new("RGB", img.size, (10, 15, 10)), (0, 0), mask)
        self.overlay_ground(c, cam)
        # objects, far to near
        vis = []
        for pts, col, ctr in self.faces:
            fc = mul(tuple(map(sum, zip(*pts))), 1 / len(pts))
            n = norm(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])))
            if dot(n, sub(fc, ctr)) < 0:
                n = mul(n, -1)
            if dot(n, sub(cam.eye, fc)) <= 0:
                continue
            vis.append((cam.depth(fc), pts, col, n))
        vis.sort(key=lambda v: -v[0])
        for dep, pts, col, n in vis:
            fill = self.lit(col, n, dep)
            p = [cam.proj(q) for q in pts]
            c.poly(p, fill=fill, outline=shade(fill, 0.8), width=0.5)

    overlay_ground = staticmethod(lambda c, cam: None)

    @staticmethod
    def lit(col, n, depth):
        k = 0.5 + 0.6 * max(0.0, dot(n, LIGHT))
        out = shade(col, k)
        return mix(out, HAZE, max(0.0, min(1.0, (depth - 30) / 60)) * 0.35)


def value_noise(seed, scale):
    rnd = random.Random(seed)
    grid = {}

    def g(i, j):
        if (i, j) not in grid:
            grid[(i, j)] = rnd.random()
        return grid[(i, j)]

    def f(x, z):
        x, z = x / scale, z / scale
        i, j = math.floor(x), math.floor(z)
        tx, tz = x - i, z - j
        tx, tz = tx * tx * (3 - 2 * tx), tz * tz * (3 - 2 * tz)
        a = g(i, j) + (g(i + 1, j) - g(i, j)) * tx
        b = g(i, j + 1) + (g(i + 1, j + 1) - g(i, j + 1)) * tx
        return a + (b - a) * tz
    return f


def smooth(e0, e1, v):
    t = max(0.0, min(1.0, (v - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def seg_dist(p, a, b):
    ax, az = a
    bx, bz = b
    px, pz = p
    dx, dz = bx - ax, bz - az
    t = max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / (dx * dx + dz * dz)))
    return math.hypot(px - ax - t * dx, pz - az - t * dz)


def scene_3d():
    size = (VW * S, H * S)
    img = Image.new("RGB", size, HAZE)
    cam = Cam((0, 30, -10), (0, 0, 16), 1100, VW / 2, H / 2)
    n1, n2 = value_noise(1, 4.0), value_noise(2, 1.3)
    road = [(-16, 1), (-4, 10), (4, 20), (10, 30), (18, 46)]
    rnd = random.Random(5)

    def ground(x, z):
        v = n1(x, z) * 0.7 + n2(x, z) * 0.3
        col = mix((80, 125, 58), (112, 152, 74), v)
        dr = min(seg_dist((x, z), road[i], road[i + 1]) for i in range(len(road) - 1))
        dirt = mix((140, 115, 78), (170, 145, 102), n2(x + 9, z))
        t = max(smooth(1.9, 1.1, dr), smooth(11, 8, math.hypot(x + 8, z - 9)) * 0.9,
                smooth(10, 7, math.hypot(x - 17, z - 36)) * 0.9)
        col = mix(col, dirt, t)
        col = mix(col, (180, 150, 78), smooth(3.6, 2.4, math.hypot(x - 6.5, z - 5.5)))
        dp = math.hypot((x + 4) / 1.4, z - 29)
        col = mix(col, (190, 175, 130), smooth(3.8, 3.2, dp))
        col = mix(col, mix((50, 100, 155), (75, 130, 180), n2(x, z)), smooth(3.2, 2.9, dp))
        return col

    sc = Scene3D()
    B, R = (BLUE, BLUE_D), (RED, RED_D)
    wall = (150, 153, 160)
    # player base
    sc.box(-9, 8, 6, 5, 2.2, wall)
    sc.box(-9.5, 8.3, 3.6, 3.0, 1.0, BLUE, y0=2.2)
    sc.box(-6.8, 9.8, 0.15, 0.15, 2.4, (90, 90, 95), y0=2.2)
    sc.prism(-6.8, 6.7, 0.7, 0.2, (210, 210, 215), y0=2.2, n=12)
    for z in (13.0, 15.4):
        sc.box(-14, z, 2.8, 2.4, 0.8, wall)
        sc.prism(-14, z, 1.0, 2.4, (200, 200, 195), y0=0.8, n=12, r_top=0.75, top=(55, 58, 62))
    sc.box(-15.5, 14.2, 0.3, 4.8, 0.85, BLUE)
    sc.box(-2.5, 4.0, 4, 3, 1.3, (130, 138, 115))
    sc.gable(-2.5, 4.0, 4.3, 3.3, 1.0, BLUE, 1.3)
    sc.box(-1.5, 12.5, 5.2, 4, 2.1, wall)
    sc.box(-1.5, 12.5, 5.2, 0.6, 0.25, BLUE, y0=2.1)
    sc.box(-1.5, 10.47, 2.8, 0.06, 1.5, (45, 45, 48))
    sc.box(-11.5, 2.8, 4, 2.6, 1.4, wall)
    sc.prism(-12.6, 3.0, 0.9, 2.1, (195, 195, 190), y0=1.4, top=BLUE)
    # ore field + harvester
    for _ in range(30):
        a, r = rnd.random() * 6.28, rnd.random() ** 0.5 * 2.6
        sc.cone(6.5 + math.cos(a) * r, 5.5 + math.sin(a) * r, 0.18 + rnd.random() * 0.1,
                0.4 + rnd.random() * 0.5, (235, 190, 55), n=4, rot=rnd.random())
    sc.box(4.6, 7.2, 1.3, 2.4, 0.9, (120, 120, 115), y0=0.15, ang=0.5)
    sc.box(4.05, 8.15, 1.2, 0.9, 1.2, BLUE, y0=0.15, ang=0.5)
    # enemy base
    sc.box(16, 37, 5.2, 4, 2.2, wall)
    sc.box(16, 37, 5.2, 0.6, 0.25, RED, y0=2.2)
    sc.box(16, 34.97, 2.8, 0.06, 1.5, (45, 45, 48))
    sc.box(23, 33, 2.8, 2.4, 0.8, wall)
    sc.prism(23, 33, 1.0, 2.4, (200, 200, 195), y0=0.8, n=12, r_top=0.75, top=(55, 58, 62))
    sc.box(9, 41, 4, 3, 1.3, (130, 115, 110))
    sc.gable(9, 41, 4.3, 3.3, 1.0, RED, 1.3)
    # armies
    blue_tanks = [(4.5, 16.5, 0.85), (7.0, 15.2, 0.6), (5.5, 19.0, 0.4), (8.2, 18.0, 0.55)]
    red_tanks = [(11.5, 26.0, 0.7), (14.0, 24.5, 0.3), (12.5, 29.0, 0.7)]
    for x, z, _ in blue_tanks:
        sc.tank(x, z, math.atan2(-(12.5 - x), 26 - z), B)
    for x, z, _ in red_tanks:
        sc.tank(x, z, math.atan2(-(5.5 - x), 17 - z), R)
    squad = [(-1.0 + i % 4 * 0.8, 18.5 + i // 4 * 0.9) for i in range(8)]
    for x, z in squad:
        sc.soldier(x, z, B)
    for x, z in ((10.0, 13.5), (10.8, 14.2), (11.4, 13.2)):
        sc.soldier(x, z, B, rocket=True)
    for x, z in ((16.5, 27.5), (17.2, 28.2)):
        sc.soldier(x, z, R)
    # trees and rocks
    for x, z, s in ((-15, 24, 1.1), (-12.5, 26, 1.0), (-14, 28.5, 1.2), (-10.5, 30, 0.9), (-16, 32, 1.1),
                    (-12, 34, 1.0), (-8, 36, 1.2), (-18, 21, 0.9), (14, 6, 1.0), (16, 8.5, 1.2), (13.5, 10.5, 0.9),
                    (17.5, 12, 1.1), (19, 5, 1.0), (2, 33, 0.9), (4, 38, 1.1), (-3, 40, 1.0), (24, 20, 1.2),
                    (26, 24, 1.0), (-6, 22, 0.8)):
        sc.tree(x, z, s)
    for x, z in ((1.5, 26.0), (-7.0, 16.5), (20.5, 16.0)):
        sc.cone(x, z, 0.6, 0.55, (135, 135, 130), n=5, rot=x)

    def overlay(c, cam):
        for x, z, _ in blue_tanks:
            ring = [cam.proj((x + 1.4 * math.cos(a / 16 * 6.283), 0.02, z + 1.4 * math.sin(a / 16 * 6.283))) for a in range(16)]
            c.poly(ring, outline=(130, 255, 130), width=1.5)
        sel = [cam.proj(p) for p in ((-1.6, 0, 17.8), (2.2, 0, 17.8), (2.2, 0, 20.1), (-1.6, 0, 20.1))]
        xs, ys = [p[0] for p in sel], [p[1] for p in sel]
        c.rect(min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys) - 4, fill=(130, 255, 130, 28),
               outline=(130, 255, 130), width=1)
    sc.overlay_ground = overlay
    sc.render(cam, img, ground, (-34, 34), (1.0, 46.0), 0.5)

    c = Canvas(img)
    for (x, z, _), (tx, tz) in zip(blue_tanks[:2], ((11.5, 26.0), (14.0, 24.5))):
        a = cam.proj((x + (tx - x) * 0.12, 0.85, z + (tz - z) * 0.12))
        b = cam.proj((tx, 0.8, tz))
        tracer(c, a, b)
    a, b = cam.proj((10.8, 1.2, 14.2)), cam.proj((12.5, 0.9, 28.0))
    c.line([a, b], fill=(225, 225, 225, 120), width=3)
    ex, ey = cam.proj((14.0, 0.9, 24.5))
    explosion(img, ex, ey, 20)
    ex2, ey2 = cam.proj((12.4, 0.5, 27.6))
    explosion(img, ex2, ey2, 9)
    c = Canvas(img)
    for x, z, hp in blue_tanks:
        hx, hy = cam.proj((x, 1.6, z))
        health_bar(c, hx, hy - 6, (1.0, 0.85, 1.0, 0.55)[blue_tanks.index((x, z, hp))])
    hx, hy = cam.proj((11.5, 1.6, 26.0))
    health_bar(c, hx, hy - 6, 0.35)
    return img


# ---------------------------------------------------------------- HUD
def sidebar(img, view_img):
    c = Canvas(img, VW, 0)
    c.rect(0, 0, SIDE, H, fill=(34, 38, 44))
    c.line([(1, 0), (1, H)], fill=(90, 98, 110), width=2)
    c.text(SIDE / 2, 10, "BLUE COALITION", 11, fill=(140, 180, 255), anchor="mt")
    # minimap
    mx, my, mw, mh = 10, 30, 220, 150
    c.rect(mx - 2, my - 2, mw + 4, mh + 4, fill=(15, 15, 18), outline=(90, 98, 110))
    mini = textured((mw * S, mh * S), (70, 110, 55), (95, 135, 68), blotch=10 * S)
    img.paste(mini, ((VW + mx) * S, my * S))
    vw_w, vw_h = 120, 83
    thumb = view_img.resize((vw_w * S, vw_h * S), Image.LANCZOS)
    img.paste(thumb, ((VW + mx + 12) * S, (my + mh - vw_h - 8) * S))
    c.rect(mx + 12, my + mh - vw_h - 8, vw_w, vw_h, outline=(255, 255, 255), width=1)
    for px, py in ((mx + 175, my + 22), (mx + 190, my + 30), (mx + 182, my + 14), (mx + 200, my + 40)):
        c.rect(px, py, 6, 5, fill=RED)
    for px, py in ((mx + 150, my + 55), (mx + 160, my + 60)):
        c.circle(px, py, 2, fill=RED)
    c.circle(mx + 110, my + 40, 12, fill=(55, 100, 150))
    # money + power
    c.rect(10, 192, 220, 34, fill=(20, 22, 26), outline=(70, 76, 86))
    c.text(20, 209, "$", 18, fill=(120, 230, 120), anchor="lm")
    c.text(220, 209, "4,250", 18, fill=(120, 230, 120), anchor="rm")
    c.text(10, 236, "POWER", 9, fill=(180, 180, 180))
    c.rect(60, 236, 170, 10, fill=(20, 22, 26), outline=(70, 76, 86))
    c.rect(61, 237, 120, 8, fill=(90, 220, 90))
    c.text(232, 248, "120 / 170", 8, fill=(160, 160, 160), anchor="rt", bold=False)
    # tabs
    c.rect(10, 264, 108, 22, fill=(70, 110, 180))
    c.rect(122, 264, 108, 22, fill=(48, 53, 60))
    c.text(64, 275, "BUILD", 10, anchor="mm")
    c.text(176, 275, "UNITS", 10, fill=(170, 170, 170), anchor="mm")
    items = [("Power Plant", "$500"), ("Barracks", "$600"), ("Refinery", "$1500"), ("War Factory", "$2000"),
             ("Soldier", "$150"), ("Rocket Soldier", "$300"), ("Tank", "$800"), ("Harvester", "$1200")]
    for i, (name, price) in enumerate(items):
        bx, by = 10 + (i % 2) * 112, 294 + (i // 2) * 88
        c.rect(bx, by, 108, 82, fill=(52, 58, 66), outline=(95, 104, 118))
        c.rect(bx + 4, by + 4, 100, 50, fill=(85, 120, 70))
        ic = Canvas(img, VW + bx + 54, by + 29)
        if name == "Power Plant":
            building2d(ic, -18, -20, 36, 44, (BLUE, BLUE_D), "power")
        elif name == "Barracks":
            building2d(ic, -26, -16, 50, 34, (BLUE, BLUE_D), "barracks")
        elif name == "Refinery":
            building2d(ic, -30, -19, 58, 38, (BLUE, BLUE_D), "refinery")
        elif name == "War Factory":
            building2d(ic, -32, -20, 62, 40, (BLUE, BLUE_D), "factory")
        elif name == "Soldier":
            soldier2d(ic, 0, 0, -0.6, (BLUE, BLUE_D), s=2.2)
        elif name == "Rocket Soldier":
            soldier2d(ic, 0, 0, -0.6, (BLUE, BLUE_D), rocket=True, s=2.2)
        elif name == "Tank":
            tank2d(ic, -4, 2, -0.5, (BLUE, BLUE_D), s=1.4)
        else:
            harvester2d(ic, 0, 0, -0.4, (BLUE, BLUE_D), s=1.2)
        c.text(bx + 54, by + 60, name, 9, anchor="mt")
        c.text(bx + 54, by + 72, price, 9, fill=(230, 210, 110), anchor="mt", bold=False)
        if name == "Tank":  # in production
            c.rect(bx + 4, by + 4, 100, 20, fill=(0, 0, 0, 150))
            c.text(bx + 54, by + 14, "BUILDING 60%", 9, fill=(255, 255, 255), anchor="mm")
            c.rect(bx + 4, by + 52, 60, 3, fill=(120, 230, 120))
    c.rect(10, 650, 220, 60, fill=(20, 22, 26), outline=(70, 76, 86))
    c.text(20, 660, "4 Tanks selected", 11)
    c.text(20, 680, "Right-click to move / attack", 9, fill=(170, 170, 170), bold=False)


def caption(img, txt):
    c = Canvas(img)
    c.rect(10, 10, 12 + len(txt) * 7.6, 26, fill=(0, 0, 0, 160))
    c.text(18, 23, txt, 12, fill=(255, 255, 255), anchor="lm")


def finish(view, label, path):
    full = Image.new("RGB", (W * S, H * S))
    full.paste(view, (0, 0))
    sidebar(full, view)
    caption(full, label)
    full.resize((W, H), Image.LANCZOS).save(path)
    print("wrote", path)


if __name__ == "__main__":
    finish(scene_2d(), "MOCKUP - Option 1: Godot 2D, top-down", f"{OUT}/option1_2d_topdown.png")
    finish(scene_3d(), "MOCKUP - Option 3: Godot 3D, low-poly", f"{OUT}/option3_3d_lowpoly.png")
