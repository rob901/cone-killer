"""Draws the Cone Killer app icon: a standing cone and a pointer cone lying
on its side, on dark asphalt. Writes the Android adaptive icon layers
(432x432 foreground, background, monochrome) and a 512x512 combined icon to
icons/, and the HUD gear to ui/gear.png.
Run from the project folder:  python3 tools/make_icon.py
"""
from PIL import Image, ImageDraw, ImageFilter
import random

S = 4  # supersampling
N = 432 * S
ORANGE = (255, 98, 18, 255)
ORANGE_DARK = (214, 66, 6, 255)
WHITE = (246, 246, 242, 255)
WHITE_DARK = (205, 205, 200, 255)
BLACK = (28, 28, 30, 255)


def p(*pts):
    return [(x * S, y * S) for x, y in pts]


def lerp(a, b, t):
    return a + (b - a) * t


def standing_cone(d, cx, base_y, tip_y, base_w, tip_w):
    # Base plate (seen slightly from above), then the body, darker right half.
    d.rounded_rectangle([(cx - base_w * 0.68) * S, (base_y - 6) * S, (cx + base_w * 0.68) * S, (base_y + 14) * S], 6 * S, fill=BLACK)

    def x_at(y, side):
        t = (base_y - y) / (base_y - tip_y)
        return cx + side * lerp(base_w / 2, tip_w / 2, t)

    def band(y0, y1, light, dark):
        d.polygon(p((x_at(y1, -1), y1), (cx, y1), (cx, y0), (x_at(y0, -1), y0)), fill=light)
        d.polygon(p((cx, y1), (x_at(y1, 1), y1), (x_at(y0, 1), y0), (cx, y0)), fill=dark)

    band(base_y, tip_y, ORANGE, ORANGE_DARK)
    d.ellipse([(cx - tip_w / 2) * S, (tip_y - tip_w / 2) * S, (cx + tip_w / 2) * S, (tip_y + tip_w / 2) * S], fill=ORANGE)
    h = base_y - tip_y
    band(tip_y + h * 0.40, tip_y + h * 0.28, WHITE, WHITE_DARK)
    band(tip_y + h * 0.64, tip_y + h * 0.54, WHITE, WHITE_DARK)


def lying_cone(d, base_x, axis_y, tip_x, base_h, tip_h):
    # Base plate seen edge-on, body tapering to the tip (pointing right),
    # lower half shaded.
    d.rounded_rectangle([(base_x - 16) * S, (axis_y - base_h * 0.7) * S, base_x * S, (axis_y + base_h * 0.7) * S], 4 * S, fill=BLACK)

    def y_at(x, side):
        t = (x - base_x) / (tip_x - base_x)
        return axis_y + side * lerp(base_h / 2, tip_h / 2, t)

    def band(x0, x1, light, dark):
        d.polygon(p((x0, y_at(x0, -1)), (x1, y_at(x1, -1)), (x1, axis_y), (x0, axis_y)), fill=light)
        d.polygon(p((x0, axis_y), (x1, axis_y), (x1, y_at(x1, 1)), (x0, y_at(x0, 1))), fill=dark)

    band(base_x, tip_x, ORANGE, ORANGE_DARK)
    d.ellipse([(tip_x - tip_h / 2) * S, (axis_y - tip_h / 2) * S, (tip_x + tip_h / 2) * S, (axis_y + tip_h / 2) * S], fill=ORANGE)
    w = tip_x - base_x
    band(base_x + w * 0.36, base_x + w * 0.46, WHITE, WHITE_DARK)
    band(base_x + w * 0.60, base_x + w * 0.72, WHITE, WHITE_DARK)


def foreground():
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    # Soft contact shadows.
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse([176 * S, 282 * S, 316 * S, 304 * S], fill=(0, 0, 0, 120))
    sd.ellipse([128 * S, 306 * S, 250 * S, 326 * S], fill=(0, 0, 0, 120))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(6 * S)))
    d = ImageDraw.Draw(img)
    # Kept inside a circle of radius ~130 around the centre (216, 216), so
    # round launcher masks don't clip it.
    standing_cone(d, cx=246, base_y=280, tip_y=112, base_w=96, tip_w=14)
    lying_cone(d, base_x=150, axis_y=294, tip_x=246, base_h=50, tip_h=10)
    return img.resize((432, 432), Image.LANCZOS)


def background():
    rnd = random.Random(7)
    img = Image.new("RGBA", (432, 432), (52, 54, 58, 255))
    d = ImageDraw.Draw(img)
    # Subtle aggregate speckle and a lighter centre.
    for _ in range(2500):
        x, y = rnd.randrange(432), rnd.randrange(432)
        v = rnd.randint(-14, 14)
        d.point((x, y), fill=(52 + v, 54 + v, 58 + v, 255))
    glow = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([60, 40, 372, 372], fill=(255, 255, 255, 26))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(50)))
    return img


def monochrome(fg):
    alpha = fg.getchannel("A").point(lambda a: 255 if a > 140 else 0)
    mono = Image.new("RGBA", fg.size, (255, 255, 255, 0))
    mono.putalpha(alpha)
    return mono


fg = foreground()
bg = background()
fg.save("icons/icon_foreground.png")
bg.save("icons/icon_background.png")
monochrome(fg).save("icons/icon_monochrome.png")
full = bg.copy()
full.alpha_composite(fg)
# Combined icon (store listings, desktop): crop to the adaptive safe area
# look, with rounded corners.
full = full.crop((36, 36, 396, 396)).resize((512, 512), Image.LANCZOS)
mask = Image.new("L", (512 * S, 512 * S), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, 512 * S, 512 * S], 110 * S, fill=255)
full.putalpha(mask.resize((512, 512), Image.LANCZOS))
full.save("icons/icon.png")
print("wrote icons/icon_foreground.png, icon_background.png, icon_monochrome.png, icon.png")


def gear(size=128, teeth=8):
    """White settings gear on transparent, for the HUD menu button."""
    import math
    n = size * S
    c = n / 2
    img = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(img)
    r_body = n * 0.33
    r_tip = n * 0.46
    tooth = n * 0.11  # half-width of a tooth
    d.ellipse([c - r_body, c - r_body, c + r_body, c + r_body], fill=255)
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        ux, uy = math.cos(a), math.sin(a)
        vx, vy = -uy, ux
        pts = []
        for along, side in ((r_body * 0.8, -1.15), (r_tip, -0.85), (r_tip, 0.85), (r_body * 0.8, 1.15)):
            pts.append((c + ux * along + vx * tooth * side, c + uy * along + vy * tooth * side))
        d.polygon(pts, fill=255)
    r_hole = n * 0.14
    d.ellipse([c - r_hole, c - r_hole, c + r_hole, c + r_hole], fill=0)
    out = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    out.putalpha(img)
    return out.resize((size, size), Image.LANCZOS)


gear().save("ui/gear.png")
print("wrote ui/gear.png")
