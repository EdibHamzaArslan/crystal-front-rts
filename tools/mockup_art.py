"""Small 2D drawing helpers (team colors, units, buildings) used by make_icons.py."""
import math
from PIL import Image, ImageDraw, ImageFont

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


def textured(size, c_dark, c_light, blotch=10, sigma=60):
    """Two-colour noisy texture (no numpy needed)."""
    w, h = size
    coarse = Image.effect_noise((max(1, w // blotch), max(1, h // blotch)), sigma)
    coarse = coarse.resize((w, h), Image.BICUBIC)
    fine = Image.effect_noise((w, h), 30)
    m = Image.blend(coarse, fine, 0.35)
    return Image.composite(Image.new("RGB", size, c_light), Image.new("RGB", size, c_dark), m)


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
