"""The README pictures (docs/readme/*.webp), from frames of the real app.

    flutter test video/capture_test.dart --plain-name readme   (the screens)
    python video/readme.py                                      (the pictures)

Each picture is a headline and the app on phones, in a light and a dark
version (the README picks one with prefers-color-scheme).
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
SHOTS = ROOT / "assets/app/readme"
OUT = ROOT.parent / "docs/readme"
FONT = str(ROOT / "assets/fonts/BricolageGrotesque.ttf")

THEMES = {
    "light": dict(ground=(201, 223, 240), ink=(17, 19, 24), soft=(43, 51, 64), accent=(224, 65, 47), bezel=(17, 19, 24)),
    "dark": dict(ground=(28, 32, 39), ink=(240, 242, 246), soft=(190, 198, 210), accent=(242, 110, 92), bezel=(6, 7, 9)),
}


def font(size, weight):
    f = ImageFont.truetype(FONT, size)
    try:
        # Axes: optical size, weight, width.
        f.set_variation_by_axes([min(96, max(12, size)), weight, 100])
    except OSError:
        pass
    return f


def phone(shot, height, bezel):
    """The screen [shot] in a phone [height] px tall."""
    screen = Image.open(shot).convert("RGB")
    b = round(height * 0.014)
    sh = height - 2 * b
    sw = round(screen.width * sh / screen.height)
    screen = screen.resize((sw, sh), Image.LANCZOS)
    w = sw + 2 * b
    out = Image.new("RGBA", (w, height), (0, 0, 0, 0))
    r = round(w * 0.14)
    ImageDraw.Draw(out).rounded_rectangle((0, 0, w - 1, height - 1), r, fill=bezel)
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw - 1, sh - 1), r - b, fill=255)
    out.paste(screen, (b, b), mask)
    return out


def wrap(draw, text, f, width):
    lines, line = [], ""
    for word in text.split():
        test = f"{line} {word}".strip()
        if draw.textlength(test, font=f) <= width:
            line = test
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def text_block(draw, xy, text, f, fill, width, gap):
    x, y = xy
    for line in wrap(draw, text, f, width):
        draw.text((x, y), line, font=f, fill=fill)
        y += f.size + gap
    return y


def wait_picture(mode, t):
    W, H = 2080, 1300
    im = Image.new("RGB", (W, H), t["ground"])
    d = ImageDraw.Draw(im)
    x = 150
    y = 330
    d.text((x, y), "BondiUY", font=font(44, 650), fill=t["accent"])
    y += 90
    y = text_block(d, (x, y), "The bus trip, one step at a time", font(104, 760), t["ink"], 960, 8)
    y += 40
    text_block(
        d,
        (x, y),
        "It plans the trip on the phone, follows the bus you are waiting for "
        "and tells you when to board and when to get off.",
        font(46, 400),
        t["soft"],
        900,
        18,
    )
    p = phone(SHOTS / f"waiting-{mode}.png", 1180, t["bezel"])
    im.paste(p, (W - p.width - 230, (H - p.height) // 2), p)
    return im


def trip_picture(mode, t):
    W, H = 2080, 1980
    im = Image.new("RGB", (W, H), t["ground"])
    d = ImageDraw.Draw(im)
    x = 120
    d.text((x, 110), "BondiUY", font=font(44, 650), fill=t["accent"])
    d.text((x, 175), "From the map to your stop", font=font(104, 760), fill=t["ink"])
    text_block(
        d,
        (x, 320),
        "The demo replays trips recorded from the real network, so it needs no GPS and no server.",
        font(44, 400),
        t["soft"],
        1700,
        14,
    )
    steps = [
        ("home", "1", "Pick where you’re going"),
        ("options", "2", "Choose a trip"),
        ("ride", "3", "Ride, and get off at the right stop"),
    ]
    ph = 1220
    phones = [phone(SHOTS / f"{s}-{mode}.png", ph, t["bezel"]) for s, _, _ in steps]
    gap = (W - 2 * x - sum(p.width for p in phones)) // 2
    px = x
    top = 470
    for p, (_, n, caption) in zip(phones, steps):
        im.paste(p, (px, top), p)
        f = font(40, 500)
        d.text((px, top + ph + 40), n, font=font(40, 700), fill=t["accent"])
        text_block(d, (px + 44, top + ph + 40), caption, f, t["ink"], p.width - 44, 10)
        px += p.width + gap
    return im


for mode, t in THEMES.items():
    wait_picture(mode, t).save(OUT / f"01-wait-{mode}.webp", quality=88, method=6)
    trip_picture(mode, t).save(OUT / f"02-trip-{mode}.webp", quality=88, method=6)
    print("wrote", mode)
