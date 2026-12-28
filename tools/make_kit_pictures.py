"""Pictures for shirts, shorts, socks, hair and boots of the players (all drawn here, no outside source but the font).
python3 tools/make_kit_pictures.py <repository>"""
import sys
import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont
OUT = sys.argv[1] + "/assets/figuren/"
FONT = "/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf"
S = 512
R = np.random.default_rng(5)


def mask(a, name):
    """A stencil in white and in black: the game only has to lay it on top."""
    a = np.clip(a, 0, 1)
    for tone, value in (("hell", (224, 224, 224)), ("dunkel", (26, 20, 18))):
        im = np.zeros((*a.shape, 4), np.uint8); im[..., :3] = value; im[..., 3] = (a * 255).astype(np.uint8); cv2.imwrite(OUT + name + "_" + tone + ".png", im)


def field(shape, sx, sy, seed):
    """Smooth random field, wavelengths in pixels, repeats at the edge."""
    r = np.random.default_rng(seed).normal(size=shape); k = np.fft.fftfreq(shape[1])[None] * sx; q = np.fft.fftfreq(shape[0])[:, None] * sy
    f = np.fft.ifft2(np.fft.fft2(r) * np.exp(-2 * (k * k + q * q))).real; return f / f.std()


def normal(h, strength, name):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    cv2.imwrite(OUT + name + ".png", ((n[..., ::-1] * .5 + .5) * 255).astype(np.uint8))


Y, X = np.mgrid[0:S, 0:S]
top = Y < 400                                # front and back
x = (X % 256) / 256.0; y = Y / 400.0         # inside one of the two
arm = Y > 432
soft = lambda d: np.clip(d * 1.5 + .5, 0, 1)
stripes = lambda n: soft((np.abs(((x - .5) * n) % 1 - .5) - .25) * 256 / n)
P = {
    1: stripes(5) * top, 2: (np.abs(((x - .5) * 13) % 1 - .5) < .07) * top * .9, 3: soft((np.abs((y * 5.5) % 1 - .5) - .25) * 70) * top,
    4: soft((np.where(X < 256, x, 1 - x) - .5) * 256) * (top | arm), 5: soft((.10 - np.abs(np.where(X < 256, x, 1 - x) - .16 - y * .78)) * 200) * top,
    6: soft((.085 - np.abs(y - .37)) * 400) * top, 7: np.clip((y - .35) / .65, 0, 1) ** 1.3 * top * .85,
    8: (soft((.075 + .30 * np.abs(x - .5) ** 1.2 - y) * 400) * top * (np.abs(x - .5) > .10)) + arm * 1.0,
}
P[1] = P[1] + arm * 0; P[3] = P[3] + arm * soft((np.abs(((Y - 435) / 40) % 1 - .5) - .25) * 40)
for k, a in P.items(): cv2.imwrite(OUT + "muster_%d.png" % k, cv2.resize((np.clip(a, 0, 1) * 255).astype(np.uint8), (256, 256), interpolation=cv2.INTER_AREA))
# edges in the colour of the numbers: cuffs, hem, collar, thin line at the sides
trim = ((Y > 498) | ((Y > 402) & (Y < 432)) | ((Y > 368) & (Y < 374) & top)).astype(float)
mask(trim, "rand")
# folds and seams as shade on the cloth
fold = field((S, S), 34, 60, 1) * .6 + field((S, S), 60, 26, 2) * .5
ridge = 1 - np.abs(fold); ridge = np.maximum(ridge, -1.2)
belly = np.where(top, np.clip(.35 + y * .8, 0, 1), .8)
relief = ridge * belly
seam = ((np.abs(x - .035) < .006) | (np.abs(x - .965) < .006)) * top + (np.abs(Y - 436) < 2) * 1.0
shade = np.clip((-relief - .1) * .16, 0, .30) + seam * .22 + np.clip(.11 - np.minimum(x, 1 - x), 0, 1) * top * 1.3
im = np.zeros((S, S, 4), np.uint8); im[..., 3] = np.clip(shade * 255, 0, 160); cv2.imwrite(OUT + "falten_schatten.png", im)
weave = (np.sin(X * np.pi / 2) * np.sin(Y * np.pi / 2)) * .05
normal(relief + weave, .85, "trikot_n")
# shorts: grey picture, multiplied with the colour
f2 = 1 - np.abs(field((S, S), 40, 90, 7)); down = np.clip(Y / S * 1.3, .2, 1)
g = 1 - np.clip(-f2 * down * .10, 0, .3); xs = (X % 256) / 256
g[(Y > 494)] *= .84; g[(np.abs(xs - .5) < .006) & (Y < 300)] *= .82; g[Y < 40] *= .9
side = np.minimum(xs, 1 - xs); g[(side > .06) & (side < .085)] *= .70
cv2.imwrite(OUT + "hose.png", np.clip(g * 255, 0, 255).astype(np.uint8)); normal(f2 * down + weave, .9, "hose_n")
# socks
rib = .5 + .5 * np.cos(X * 2 * np.pi / 8); g = 1 - .10 * rib; g[(Y > 30) & (Y < 62)] *= .72; g[(Y > 74) & (Y < 84)] *= .72
cv2.imwrite(OUT + "stutzen.png", (g * 255).astype(np.uint8)); normal(rib * .8 + (1 - np.abs(field((S, S), 90, 22, 9))) * np.clip((Y - 330) / 100, .15, 1) * .7, .6, "stutzen_n")
# hair, straight and curly
h = field((256, 256), 3, 90, 11) * .55 + field((256, 256), 9, 120, 12) * .45; cv2.imwrite(OUT + "haar_glatt.png", np.clip(178 + h * 40, 40, 255).astype(np.uint8)); normal(h, .7, "haar_glatt_n")
h = field((256, 256), 6, 6, 13); h = 1 - np.abs(h); cv2.imwrite(OUT + "haar_locken.png", np.clip(175 + h * 62, 30, 255).astype(np.uint8)); normal(h, 1.3, "haar_locken_n")
# boots in grey, coloured by player
b = cv2.imread(sys.argv[1] + "/assets/players/player_base_high_boots_pro.png").astype(np.float32).max(2); b = np.where(b < 70, 205 + b * .4, 90)
cv2.imwrite(OUT + "schuhe.png", b.astype(np.uint8))
# numbers and letters
f = ImageFont.truetype(FONT, 168); a = Image.new("L", (640, 256), 0); d = ImageDraw.Draw(a)
for i in range(10):
    c = Image.new("L", (160, 220), 0); ImageDraw.Draw(c).text((80, 100), str(i), 255, font=f, anchor="mm"); box = c.getbbox(); c = c.crop(box).resize((56, 140), Image.LANCZOS)
    if i == 1: c = c.resize((38, 140))
    a.paste(c, (i * 64 + (64 - c.width) // 2, 4))
LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜ-.ŁŚŻĆÉ"; f = ImageFont.truetype(FONT, 34); px = 0; row = 150; table = {}
for ch in LETTERS:
    w = int(f.getlength(ch) * .74) + 1; c = Image.new("L", (60, 50), 0); ImageDraw.Draw(c).text((4, 40), ch, 255, font=f, anchor="ls"); c = c.crop((4, 0, 4 + int(f.getlength(ch)) + 1, 46)).resize((w, 40), Image.LANCZOS)
    if px + w + 3 > 640: px = 0; row += 44
    a.paste(c, (px, row)); table[ch] = (px, row, w); px += w + 3
mask(np.array(a) / 255, "schrift")
print("const LETTERS := {" + ", ".join('"%s": Rect2i(%d, %d, %d, 40)' % (k, *v) for k, v in table.items()) + "}")
# sponsors, all invented
for i, (big, small) in enumerate([("NORDSTRÖM", "ENERGIE"), ("VELOFORM", "SPORT"), ("Alpenquell", "MINERALWASSER"), ("SOLARIS", "TECH"), ("Brotzeit+", "BÄCKEREI"), ("KRAFTWERK 9", "FITNESS")]):
    a = Image.new("L", (300, 120), 0); d = ImageDraw.Draw(a); f = ImageFont.truetype(FONT, 60)
    while d.textlength(big, font=f) > 290: f = f.font_variant(size=f.size - 2)
    d.text((150, 45), big, 255, font=f, anchor="mm"); d.text((150, 96), small, 255, font=ImageFont.truetype(FONT, 24), anchor="mm")
    a = a.resize((112, 60), Image.LANCZOS); mask(np.array(a) / 255, "sponsor_%d" % i)
a = Image.new("L", (96, 96), 0); d = ImageDraw.Draw(a); d.polygon([(10, 8), (86, 8), (86, 52), (48, 92), (10, 52)], fill=255); d.polygon([(20, 18), (76, 18), (76, 48), (48, 78), (20, 48)], fill=90); d.ellipse((34, 26, 62, 54), fill=255)
mask(np.array(a.resize((24, 30), Image.LANCZOS)) / 255, "wappen")
