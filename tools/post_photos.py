# Плёночная обработка рендеров: зерно, виньетка, дата, темнота. python post_photos.py RAW OUT
import sys, os, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
RAW, OUT = sys.argv[1], sys.argv[2]; rng = np.random.default_rng(5); F = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'fonts', 'mono_bold.ttf')
P = {'bowl': dict(g=1.25, date="10 12 '98"), 'pier': dict(g=1.25), 'kodiak': dict(g=1.05), 'studio': dict(g=1.7), 'onair': dict(g=1.2), 'lighthouse': dict(g=1.1), 'evidence': dict(g=0.085, noise=.6, q=97), 'mirror': dict(g=1.5), 'dial': dict(g=1.3, date="05 09 '02"), 'cannery': dict(g=1.6), 'ward': dict(g=1.25), 'office': dict(g=1.7), 'memorial': dict(g=1.2), 'board': dict(g=1.2), 'dawn': dict(g=1.1), 'desk': dict(g=1.15), 'desk_off': dict(g=1.0), 'wallpaper': dict(g=1.12, noise=.4), 'cctv_hall_fig': dict(cc=2.6), 'cctv_lot_fig': dict(cc=2.6), 'cctv_lot_van': dict(cc=2.4), 'cctv_dock_fig': dict(cc=3.6)}
for n, o in P.items():
    p = f'{RAW}/{n}.png'
    if not os.path.exists(p): print('нет', n); continue
    a = np.asarray(Image.open(p).convert('RGB'), float) / 255; h, w, _ = a.shape; y, x = np.mgrid[0:h, 0:w]; r2 = ((x / w - .5) ** 2 + (y / h - .5) ** 2) * 2
    if 'cc' in o:
        g = a.mean(2) * o['cc']; g = np.asarray(Image.fromarray((np.clip(g, 0, 1) * 255).astype(np.uint8)).resize((480, 360)).resize((w, h), Image.BILINEAR), float) / 255; g += rng.normal(0, .035, g.shape) * 1.0; g *= np.where(y % 4 < 2, 1.06, .9)[..., ] * (1 - .5 * r2); a = np.stack([g * .93, g * 1.02, g * .97], -1)
    else:
        a = a * o['g'] * (1 - .38 * r2)[..., None]; k = o.get('noise', 1); s = np.asarray(Image.fromarray(rng.integers(0, 255, (h // 2, w // 2), np.uint8)).resize((w, h), Image.BILINEAR), float) / 255 - .5; scale = .06 if o['g'] < .2 else 1; a += (s * .05 + rng.normal(0, .012, (h, w)))[..., None] * k * scale + rng.normal(0, .007, a.shape) * k * scale
    im = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))
    if 'date' in o:
        f = ImageFont.truetype(F, h // 17); d = ImageDraw.Draw(im); gl = Image.new('RGB', im.size); dg = ImageDraw.Draw(gl); pos = (w - f.getlength(o['date']) - w * .05, h * .885); dg.text(pos, o['date'], fill=(255, 90, 10), font=f); gl = gl.filter(ImageFilter.GaussianBlur(6)); im = Image.fromarray(np.clip(np.asarray(im, int) + np.asarray(gl, int), 0, 255).astype(np.uint8)); ImageDraw.Draw(im).text(pos, o['date'], fill=(255, 160, 60), font=f)
    im.save(f'{OUT}/{n}.jpg', quality=o.get('q', 88))
b = f'{RAW}/bezel.png'
if os.path.exists(b): Image.open(b).save(f'{OUT}/bezel.png', optimize=True)
