"""BondiUY on the post in the field: the product film's story in Médano Labs' set (4:5, 1080 x 1350, 30 fps, mute).

The set is the studio's (medano-kb, ops/clips-medano/recorrido): the phone on a cut post (telefono/hardware-op2.png
and its screen mask), the field at sunset recorded from the landing's engine (fondo-bondiuy-4x5.mp4, the "campo"
stop) and the studio's 4:5 plate at the end. The method is montaje5.py's: the screen is warped onto the phone, the
camera moves by keys over the set with the background in parallax, and the labels are the studio's cards
(rotulos.mjs). What plays on the screen is the film's footage (video/record_test.dart): the plan take, the styles
and the accessibility take, light edition.

    node video/campo/rotulos.mjs
    python video/campo/componer.py --sheet          (a contact sheet, 24 frames)
    python video/campo/componer.py --frame 12.5     (one frame at full size)
    python video/campo/componer.py                  (renders/campo/bondiuy-campo-4x5.mp4)

Inputs live in video/assets/take/ (not in git): campo/ holds the set, the fonts, the labels, the background frames
(ffmpeg -ss 28 -t 28 -i fondo-bondiuy-4x5.mp4 -q:v 2 fondo/%04d.jpg) and placa-4x5.mp4.
"""

import json
import math
import subprocess
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
TAKE = HERE.parent / 'assets/take'
SET = TAKE / 'campo'
OUT = HERE.parent / 'renders/campo'
W, H, FPS = 1080, 1350, 30
SRC_W, SRC_H = 824, 1784                      # the takes' screen

# ---- story (output seconds) ----
# The plan take plays 1:1 from 0 (its events in plan-light.json), except that the options screen, which is still,
# holds for HOLD seconds from FREEZE: the reading guide gets its time before the taps on the choices change the card.
TEV = {k: v / 60 for k, v in json.load(open(TAKE / 'plan-light.json')).items() if isinstance(v, (int, float))}
AEV = {k: v / 60 for k, v in json.load(open(TAKE / 'access-light.json')).items() if isinstance(v, (int, float))}
OPT = TEV['options']
FREEZE, HOLD = OPT + 3.0, 2.6
EV = {k: v + HOLD if v > FREEZE else v for k, v in TEV.items()}   # the take's events in output time
def take_time(t): return t if t < FREEZE else FREEZE if t < FREEZE + HOLD else t - HOLD
PLAN_END = EV['end']
S = PLAN_END                                  # styles
SW = [S + t for t in (0.9, 1.56, 2.22, 2.88, 3.54, 4.2, 5.25, 6.2)]
A = S + 7.6                                   # accessibility take
E = A + AEV['end']                            # its end
T = E + 3.2                                   # the body's end; the plate follows
# The reading guide: with "It compares trips for you" the light holds the whole card (the three parts at once);
# then the words go, and the light walks the parts one by one, each with its word beside the phone.
GALL = OPT + 3.5
GUIDE = [OPT + 6.2, OPT + 8.0, OPT + 9.8]
GEND = OPT + 11.5
STILLS = [('light', k) for k in range(7)] + [('dark', 1), ('dark', 3)]

LABELS = [  # name, in, out, where
    ('titulo', 0.4, 2.55, 'top'),
    ('paso-1', 3.0, EV['tap'] - 0.1, 'top'),
    ('paso-2', EV['tap'] + 0.3, OPT + 2.35, 'top'),
    ('paso-3', OPT + 2.65, GUIDE[0] - 0.35, 'top'),
    ('paso-3', GEND + 0.3, EV['start'] - 0.2, 'top'),
    ('paso-4', EV['start'] + 0.1, PLAN_END - 0.2, 'top'),
    ('tag', EV['start'] + 0.5, EV['arrived'], 'bottom'),
    ('paso-5', S + 0.2, A - 0.2, 'top'),
    ('paso-6', A + 0.5, E - 0.1, 'top'),
    ('cierre', E + 0.5, T + 1, 'top'),
] + [(f'estilo-{k}', S + 0.3 if k == 0 else SW[k - 1], (SW[k] if k < 8 else A - 0.2), 'sub') for k in range(9)] \
  + [('a11y-0', A + AEV['a11y-text-larger'], A + AEV['a11y-bold'], 'sub'),
     ('a11y-1', A + AEV['a11y-bold'], A + AEV['a11y-contrast'], 'sub'),
     ('a11y-2', A + AEV['a11y-contrast'], A + AEV['close'] + 0.3, 'sub')]

# ---- the set (montaje5.py): the asset at half size, its screen quad, the post running off the bottom ----
K0 = 0.5
AX, AY = W / 2 - 512 * K0, H + 70 - 1536 * K0
QUAD_ASSET = [(241, 94.2), (757, 74.9), (757, 1231.9), (241, 1224.1)]


def stage_of_asset(x, y): return AX + x * K0, AY + y * K0


def F(px, py):
    """a point of the screen (take pixels) on the stage"""
    tl, tr, br, bl = [stage_of_asset(*p) for p in QUAD_ASSET]
    u, v = px / SRC_W, py / SRC_H
    top = (tl[0] + (tr[0] - tl[0]) * u, tl[1] + (tr[1] - tl[1]) * u)
    bot = (bl[0] + (br[0] - bl[0]) * u, bl[1] + (br[1] - bl[1]) * u)
    return top[0] + (bot[0] - top[0]) * v, top[1] + (bot[1] - top[1]) * v


WIDE = (1.12, 540, 800)
BASE = (1.85, *F(412, 892))
_cx, _cy = F(412, 1150)
CARD = (2.0, _cx - 95 / 2.0, _cy)             # the options card, to read it, the phone a little right: room for the word
TOP = (2.3, *F(412, 520))                     # the step's card, while you wait and ride
STY = (1.72, *F(412, 892))
SETS = (2.15, *F(412, 760))                   # the accessibility switches
CAM = [(0, *WIDE), (2.4, *WIDE), (3.9, *BASE), (OPT + 2.9, *BASE), (OPT + 3.8, *CARD), (EV['start'] - 0.5, *CARD),
       (EV['start'] + 0.6, *BASE), (EV['step-1'] - 0.4, *BASE), (EV['step-1'] + 0.7, *TOP), (EV['step-3'] - 0.6, *TOP),
       (EV['step-3'] + 0.5, *BASE), (S, *BASE), (S + 0.7, *STY), (A, *STY), (A + 0.8, *BASE),
       (A + AEV['a11y-text-larger'] - 0.6, *BASE), (A + AEV['a11y-text-larger'] + 0.2, *SETS),
       (A + AEV['close'] - 0.2, *SETS), (A + AEV['close'] + 0.7, *BASE), (E, *BASE), (E + 1.8, *WIDE), (T, *WIDE)]


def smooth(t): return .5 - .5 * math.cos(math.pi * max(0., min(1., t)))
def out3(t): t = max(0., min(1., t)); return 1 - (1 - t) ** 3
def expo_io(t):
    t = max(0., min(1., t))
    if t in (0., 1.): return t
    return 2 ** (20 * t - 10) / 2 if t < .5 else (2 - 2 ** (-20 * t + 10)) / 2
def p3_io(t): t = max(0., min(1., t)); return 4 * t ** 3 if t < .5 else 1 - (-2 * t + 2) ** 3 / 2


def interp(keys, ts):
    """keys: (time, zoom, x, y); zoom eases in log space (montaje5.py)"""
    for (t0, *a), (t1, *b) in zip(keys, keys[1:]):
        if t0 <= ts <= t1:
            k = smooth((ts - t0) / (t1 - t0)) if t1 > t0 else 1
            return (math.exp(math.log(a[0]) + (math.log(b[0]) - math.log(a[0])) * k),
                    a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k)
    return tuple(keys[-1][1:])


# ---- what plays on the screen ----
_cache = {}


def load(path):
    if path not in _cache:
        if len(_cache) > 24: _cache.pop(next(iter(_cache)))
        _cache[path] = Image.open(path).convert('RGB')
    return _cache[path]


def plan(p): return load(TAKE / 'plan-light' / f'{min(2153, max(0, round(p * 60))):04d}.png')
def acc(q): return load(TAKE / 'access-light' / f'{min(695, max(0, round(q * 60))):04d}.png')
def still(k): return load(TAKE / 'styles' / f'{STILLS[k][0]}-{STILLS[k][1]}.jpg')


def wipe(under, over, k):
    """over revealed by a circle from the top right (the film's style change), k from 0 to 1"""
    if k <= 0: return under
    if k >= 1: return over
    r = p3_io(k) * 1.25 * math.hypot(SRC_W, SRC_H)
    m = Image.new('L', (SRC_W, SRC_H), 0)
    cx, cy = SRC_W * .88, SRC_H * .04
    ImageDraw.Draw(m).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return Image.composite(over, under, m.filter(ImageFilter.GaussianBlur(2)))


# The reading guide, in take pixels (the film's SPOT, from its 467 px wide screen).
SPOT = [[v * SRC_W / 467 for v in r] for r in ([19, 569, 429, 82], [26, 651, 384, 49], [26, 703, 400, 49])]
ALL = [min(r[0] for r in SPOT), SPOT[0][1], max(r[0] + r[2] for r in SPOT) - min(r[0] for r in SPOT),
       SPOT[2][1] + SPOT[2][3] - SPOT[0][1]]   # the three parts together


def guide_state(t):
    """(rect, opacity, word index or -1, word blend) of the reading guide at t, or None"""
    if t < GALL or t > GEND + .35: return None
    op = min(out3((t - GALL) / .35), 1 - out3((t - GEND) / .35))
    rect, word, blend = ALL, -1, 1.
    prev = ALL
    for i in range(3):
        if t >= GUIDE[i]:
            k = expo_io((t - GUIDE[i]) / .6)
            rect = [a + (b - a) * k for a, b in zip(prev, SPOT[i])]
            word, blend = i, min(1., (t - GUIDE[i]) / .3)
        prev = SPOT[i]
    return rect, op, word, blend


def guided(img, g):
    rect, op, _, _ = g
    x, y, w, h = rect
    pad = 5
    x0, y0, x1, y1 = x - pad, y - pad, x + w + pad, y + h + pad
    r = 32
    dim = Image.new('L', (SRC_W, SRC_H), int(255 * .62 * op))
    ImageDraw.Draw(dim).rounded_rectangle((x0, y0, x1, y1), r, fill=0)
    out = Image.composite(Image.new('RGB', (SRC_W, SRC_H), (6, 8, 12)), img, dim)
    glow = Image.new('RGBA', (SRC_W, SRC_H), (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    d.rounded_rectangle((x0 - 6, y0 - 6, x1 + 6, y1 + 6), r + 6, outline=(255, 107, 87, int(80 * op)), width=12)
    d.rounded_rectangle((x0, y0, x1, y1), r, outline=(255, 255, 255, int(235 * op)), width=3)
    out = out.convert('RGBA'); out.alpha_composite(glow)
    return out.convert('RGB')


def screen_at(t):
    if t < S:
        img = plan(take_time(t))
        g = guide_state(t)
        return guided(img, g) if g else img
    if t < A:
        base = plan(TEV['end'])
        img = wipe(base, still(0), (t - S) / .55)
        for k, at in enumerate(SW):
            img = wipe(img, still(k + 1), (t - at) / .55)
        return img
    return wipe(still(8), acc(t - A), (t - A) / .55)


# ---- labels ----
_labels = {}


def label(name):
    if name not in _labels:
        im = Image.open(SET / 'rotulos' / f'{name}.png').convert('RGBA')
        _labels[name] = im
    return _labels[name]


PAD = 80                                      # the labels' PNGs keep 40 css px (80 px) round the card, for its shadow
EDGE = 60


def place_labels(canvas, t):
    card_h = label('paso-1').height - 2 * PAD
    for name, t0, t1, where in LABELS:
        if t < t0 - .01 or t > t1 + .3: continue
        a = min(out3((t - t0) / .35), 1 - smooth((t - t1) / .25)) if where != 'sub' else \
            min(out3((t - t0) / .2), 1 - smooth((t - t1) / .15))
        if a <= 0: continue
        im = label(name)
        rise = (1 - out3((t - t0) / .45)) * 14
        if where == 'top': x, y = EDGE - PAD, EDGE - PAD
        elif where == 'sub': x, y = EDGE - PAD, EDGE + card_h + 16 - PAD
        else: x, y = EDGE - PAD, H - EDGE - (im.height - 2 * PAD) - PAD
        if a < 1:
            im = im.copy(); im.putalpha(im.getchannel('A').point(lambda v: int(v * a)))
        canvas.alpha_composite(im, (int(x), int(y + rise)))


def place_tip(canvas, t, to_canvas):
    g = guide_state(t)
    if not g or g[2] < 0: return               # over the whole card the title says it: no word
    rect, op, word, blend = g
    x, y, w, h = rect
    sx, sy = to_canvas(*F(0, y + h / 2))                      # the screen's left edge, level with the light
    for i, a in ((word, blend), (word - 1, 1 - blend)):
        if i < 0 or a <= 0: continue
        im = label(f'tip-{i}')
        tw, th = im.width - 2 * PAD, im.height - 2 * PAD
        a2 = a * op
        if a2 < 1:
            im = im.copy(); im.putalpha(im.getchannel('A').point(lambda v: int(v * a2)))
        canvas.alpha_composite(im, (int(sx - 34 - tw - PAD), int(sy - th / 2 - PAD)))
    line = op * (blend if word == 0 else 1)
    ImageDraw.Draw(canvas).line((sx - 32, sy, sx - 4, sy), fill=(239, 228, 204, int(230 * line)), width=3)


# ---- the frame ----
FONDO = sorted((SET / 'fondo').glob('*.jpg'))
HW = MASK = None


def homography(src, dst):
    M = []
    for (x, y), (u, v) in zip(src, dst):
        M += [[x, y, 1, 0, 0, 0, -u * x, -u * y], [0, 0, 0, x, y, 1, -v * x, -v * y]]
    return np.linalg.solve(np.array(M, float), np.array([c for p in dst for c in p], float))


def render(i):
    global HW, MASK
    if HW is None:
        HW = Image.open(SET / 'hardware-op2.png').convert('RGBA')
        MASK = Image.open(SET / 'screen-mask-op2.png').convert('L')
    t = i / FPS
    z, fx, fy = interp(CAM, t)
    to_canvas = lambda x, y: ((x - fx) * z + W / 2, (y - fy) * z + H / 2)
    # the field, slower than life so it covers the clip, in parallax at a fifth of the camera
    bg_img = load(FONDO[min(len(FONDO) - 1, int(i * len(FONDO) / (T * FPS)))])
    zb = (1 + (z - 1) * .22) * 1.06
    bfx, bfy = W / 2 + (fx - W / 2) * .22, H / 2 + (fy - H / 2) * .22
    bg = bg_img.transform((W, H), Image.AFFINE, (1 / zb, 0, bfx - W / 2 / zb, 0, 1 / zb, bfy - H / 2 / zb), Image.BICUBIC)
    if (z - 1) * 2.2 > .3: bg = bg.filter(ImageFilter.GaussianBlur((z - 1) * 2.2))
    canvas = bg.convert('RGBA')
    # the screen, scaled down first so its text doesn't alias, then warped onto the phone
    scr = screen_at(t)
    sf = min(1., .4 * z)
    if sf < 1: scr = scr.resize((round(SRC_W * sf), round(SRC_H * sf)), Image.LANCZOS)
    quad = [to_canvas(*stage_of_asset(*p)) for p in QUAD_ASSET]
    coeffs = homography(quad, [(0, 0), (scr.width, 0), (scr.width, scr.height), (0, scr.height)])
    screen = scr.transform((W, H), Image.PERSPECTIVE, tuple(coeffs), Image.BICUBIC)
    s = K0 * z; ox, oy = to_canvas(AX, AY)
    if oy + 1536 * s < H + 2: raise SystemExit(f'the post shows its end at t={t:.2f}')
    aff = (1 / s, 0, -ox / s, 0, 1 / s, -oy / s)
    hw_c = HW.transform((W, H), Image.AFFINE, aff, Image.BICUBIC)
    mk_c = MASK.transform((W, H), Image.AFFINE, aff, Image.BICUBIC).filter(ImageFilter.GaussianBlur(.6))
    canvas.paste(screen, (0, 0), mk_c)
    canvas.alpha_composite(hw_c)
    place_tip(canvas, t, to_canvas)
    place_labels(canvas, t)
    return canvas.convert('RGB')


def write(i):
    render(i).save(OUT / 'frames' / f'{i:05d}.jpg', quality=94)
    return i


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    args = sys.argv[1:]
    n = round(T * FPS)
    if '--frame' in args:
        for s in args[args.index('--frame') + 1].split(','):
            render(round(float(s) * FPS)).save(OUT / f'frame-{s}.png')
        return
    if '--sheet' in args:
        picks = [round((n - 1) * k / 23) for k in range(24)]
        tw = 270; th = round(H * tw / W)
        sheet = Image.new('RGB', (tw * 6, th * 4))
        with Pool(8) as p:
            for k, im in enumerate(p.map(render, picks)):
                sheet.paste(im.resize((tw, th), Image.LANCZOS), ((k % 6) * tw, (k // 6) * th))
        sheet.save(OUT / 'sheet.jpg', quality=88)
        print('body seconds', round(T, 2), 'frames', n)
        return
    (OUT / 'frames').mkdir(exist_ok=True)
    if '--join' not in args:                  # --join: only encode the frames already written
        with Pool(8) as p:
            for k, _ in enumerate(p.imap_unordered(write, range(n), chunksize=8)):
                if k % 300 == 0: print('frame', k, 'of', n, flush=True)
    # the body, then the studio's plate after a short dissolve
    body = OUT / 'body.mp4'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-framerate', str(FPS), '-i', str(OUT / 'frames' / '%05d.jpg'),
                    '-c:v', 'libx264', '-preset', 'slow', '-crf', '16', '-pix_fmt', 'yuv420p', str(body)], check=True)
    final = OUT / next((a.split('=')[1] for a in args if a.startswith('--out=')), 'bondiuy-campo-4x5.mp4')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(body), '-i', str(SET / 'placa-4x5.mp4'), '-filter_complex',
                    f'[1:v]scale={W}:{H},fps={FPS},format=yuv420p,setsar=1,settb=AVTB[p];[0:v]fps={FPS},format=yuv420p,setsar=1,settb=AVTB[b];'
                    f'[b][p]xfade=transition=fade:duration=0.4:offset={T - 0.4:.3f}[v]',
                    '-map', '[v]', '-an', '-c:v', 'libx264', '-preset', 'slow', '-crf', '18', '-pix_fmt', 'yuv420p',
                    '-movflags', '+faststart', str(final)], check=True)
    print('wrote', final)


if __name__ == '__main__':
    main()
