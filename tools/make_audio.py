# Синтез всех звуков игры. python make_audio.py OUT_AUDIO OUT_IMG [группа]
import numpy as np, sys, json, os, soundfile as sf
from scipy.signal import lfilter, butter, sosfilt, fftconvolve, spectrogram
from PIL import Image, ImageDraw, ImageFont
OUT, IMG = sys.argv[1], sys.argv[2]; GROUP = sys.argv[3] if len(sys.argv) > 3 else 'all'
SR = 44100; rng = np.random.default_rng(347)
HERE = os.path.dirname(os.path.abspath(__file__))
def T(d, sr=SR): return np.arange(int(d * sr)) / sr
def bp(x, lo, hi, sr=SR, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=sr, output='sos'), x)
def lp(x, f, sr=SR, o=2): return sosfilt(butter(o, f, 'low', fs=sr, output='sos'), x, axis=0)
def hp(x, f, sr=SR, o=2): return sosfilt(butter(o, f, 'high', fs=sr, output='sos'), x, axis=0)
def noise(d, sr=SR): return rng.standard_normal(int(d * sr))
def norm(x, p=0.8): return x / (np.max(np.abs(x)) + 1e-9) * p
def dec(d, k, sr=SR): return np.exp(-T(d, sr) * k)
def fade(x, a=0.005, b=0.02, sr=SR):
    x = x.copy(); n, m = int(a * sr), int(b * sr); s = (slice(None),) + (None,) * (x.ndim - 1)
    if n: x[:n] *= np.linspace(0, 1, n)[s]
    if m: x[-m:] *= np.linspace(1, 0, m)[s]
    return x
def at(buf, x, t, g=1.0):
    i = int(t * SR); n = min(len(x), len(buf) - i)
    if n > 0 and i >= 0: buf[i:i + n] += x[:n] * g
def save(name, x, p=0.8, sr=SR, ogg=True):
    x = norm(np.asarray(x), p); sf.write(f'{OUT}/{name}.' + ('ogg' if ogg else 'wav'), x.astype(np.float32), sr, **({} if ogg else {'subtype': 'PCM_16'}))
def verb(x, d=1.6, mix=0.25, dark=4000):
    ir = np.stack([lp(noise(d) * dec(d, 4.5 / d), dark) for _ in range(2)], 1); ir /= np.sqrt((ir ** 2).sum(0)); x = np.stack([x, x], 1) if x.ndim == 1 else x
    w = np.stack([fftconvolve(x[:, i], ir[:, i])[:len(x)] for i in range(2)], 1); return x * (1 - mix) + w * mix
def loop(x, f=0.5):
    n = int(f * SR); s = (slice(None),) + (None,) * (x.ndim - 1); r = np.sqrt(np.linspace(0, 1, n))[s]; y = x[:-n].copy(); y[:n] = y[:n] * r + x[-n:] * np.sqrt(np.linspace(1, 0, n))[s]; return y
def modes(fs, ks, gs, d): return sum(g * np.sin(2 * np.pi * f * T(d) + rng.random() * 6) * dec(d, k) for f, k, g in zip(fs, ks, gs))

def sfx():
    for i in range(5): # механическая клавиша: удар пластика, пружина, дно
        d = 0.12; x = np.zeros(int(d * SR)); a = bp(noise(0.02), 1800 + 250 * i, 6500) * dec(0.02, 260); b = modes([320 + 25 * i, 610 + 30 * i, 1480 + 90 * i, 2900], [70, 90, 140, 200], [1, .6, .35, .15], 0.08)
        at(x, a, 0.002, 0.8); at(x, b, 0.004, 0.5); at(x, bp(noise(0.02), 900, 4000) * dec(0.02, 300), 0.055, 0.25); save(f'key{i+1}', fade(x), 0.5)
    x = np.zeros(int(.09 * SR)); at(x, bp(noise(.01), 2500, 8000) * dec(.01, 500), .001); at(x, modes([1900, 3300], [260, 400], [.6, .3], .02), .001); at(x, bp(noise(.01), 2000, 6000) * dec(.01, 600), .05, .5); save('click', fade(x), .4)
    def chime(ns, d, fm=2.0, k=5): 
        x = np.zeros(int((d + .12 * len(ns)) * SR))
        for i, f in enumerate(ns): t = T(d); at(x, np.sin(2 * np.pi * f * t + fm * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t * 9)) * np.exp(-t * k), i * .11)
        return verb(fade(x), .8, .25)
    save('mail', chime([659, 880, 1319], .7), .5); save('ok', chime([523, 784], .4, 1.2, 8), .45); save('chat_in', chime([988, 784], .25, 1, 14), .4); save('chat_out', chime([587], .15, 1, 22), .3); save('win', chime([523, 659, 784, 1047, 1319], .9, 1.5, 4), .5); save('lantern', chime([440, 554, 659, 831], 1.4, .8, 2.5), .45)
    t = T(.32); x = np.sign(np.sin(2 * np.pi * 155 * t)) * .5 + np.sin(2 * np.pi * 233 * t); save('err', fade(lp(x * dec(.32, 7), 1800)), .4)
    save('open', fade(bp(noise(.09), 700, 3000) * np.sin(np.linspace(0, np.pi, int(.09 * SR))) + .0), .2); save('close', fade(bp(noise(.07), 400, 1600) * np.sin(np.linspace(0, np.pi, int(.07 * SR)))), .2)
    t = T(.22); save('beep', fade(np.sign(np.sin(2 * np.pi * 988 * t))), .22)
    for j in range(3): # головки жёсткого диска
        d = .5 + .25 * j; x = noise(d) * .012; q = .02
        while q < d - .05: at(x, modes([420 + rng.random() * 160, 1150, 2300], [170, 230, 300], [1, .5, .3], .03) + bp(noise(.03), 800, 3500) * dec(.03, 220) * .6, q, .4 + rng.random() * .6); q += rng.choice([.018, .024, .035, .09])
        save(f'hdd{j+1}', fade(lp(x, 4200)), .35)
    d = 9.0; t = T(d); x = lp(noise(d), 420) * 1.2 + bp(noise(d), 700, 1500) * .18
    for f, g in ((60, .10), (120, .16), (180, .06), (236, .05), (472, .02)): x += g * np.sin(2 * np.pi * f * t + .3 * np.sin(2 * np.pi * .3 * t))
    save('fan', loop(x), .5)
    d = 12; b = np.stack([noise(d), noise(d)], 1); x = hp(lp(b, 7000), 500) * .16 + lp(b, 300) * .5
    for _ in range(900): 
        g = modes([rng.uniform(900, 3800)], [rng.uniform(90, 260)], [1], .04); s = rng.random(); at(x, np.stack([g * s, g * (1 - s)], 1), rng.random() * (d - .1), rng.random() ** 3 * .9)
    save('rain', loop(x, 1), .5)
    d = 5; n = noise(d); e = np.minimum(T(d) * 6, 1) * np.exp(-T(d) * .9) * (1 + .7 * lp(noise(d), 4) * 60); save('thunder', verb(fade(lp(n, 160) * e, .01, .8), 2.5, .4, 900), .7)
    save('static', loop(np.stack([hp(noise(6), 350), hp(noise(6), 350)], 1) * .5 + 0), .35)
    x = np.zeros(int(2.2 * SR))
    for q, g in ((.1, 1), (.42, .8), (.75, 1)): at(x, modes([92, 148, 231, 410], [16, 24, 40, 70], [1, .7, .4, .15], .35) + lp(noise(.35), 900) * dec(.35, 90) * .7, q, g)
    save('knock', verb(fade(x), 1.2, .3, 1800), .75)
    x = np.zeros(int(3 * SR)); t = T(1.6); at(x, (np.sin(2 * np.pi * 440 * t) + np.sin(2 * np.pi * 480 * t)), 0); save('ring', fade(bp(x, 300, 3300), .01, .1), .3)
    t = T(3); save('dialtone', loop(np.sin(2 * np.pi * 350 * t) + np.sin(2 * np.pi * 440 * t), .2), .2)
    x = np.zeros(int(.3 * SR)); at(x, bp(noise(.05), 500, 3500) * dec(.05, 70), .01); at(x, modes([700, 1300], [60, 90], [1, .5], .08), .06, .6); save('pickup', fade(x), .4)
    for ch, (a, b) in DTMF.items(): t = T(.16); save('dt_' + {'*': 'star', '#': 'hash'}.get(ch, ch), fade(np.sin(2 * np.pi * a * t) + np.sin(2 * np.pi * b * t)), .25)
    # модем: гудок, набор, рукопожатие
    x = np.zeros(int(6.4 * SR)); t = T(.6); at(x, np.sin(2 * np.pi * 350 * t) + np.sin(2 * np.pi * 440 * t), 0, .5)
    for i, ch in enumerate('5550110'): a, b = DTMF[ch]; t = T(.07); at(x, fade(np.sin(2 * np.pi * a * t) + np.sin(2 * np.pi * b * t)), .65 + i * .1, .6)
    t = T(.7); at(x, fade(np.sin(2 * np.pi * 2100 * t)), 1.6, .6); t = T(.5); at(x, fade(np.sin(2 * np.pi * 1200 * t) + .6 * np.sin(2 * np.pi * 2400 * t)), 2.4, .6)
    t = T(.9); at(x, fade(np.sin(2 * np.pi * np.where((t * 300).astype(int) * 7919 % 3 == 0, 980, 1650) * t)), 2.95, .6); at(x, fade(bp(noise(2.3), 600, 3300) * (1 + .5 * np.sign(np.sin(2 * np.pi * 9 * T(2.3))))), 3.9, .55); at(x, fade(np.sin(2 * np.pi * 1800 * T(.4))), 3.9, .4)
    save('modem', fade(bp(x, 300, 3400), .01, .15), .32)
    t = T(1.3); save('power_on', fade(modes([58, 116], [5, 8], [1, .5], 1.3) + bp(noise(1.3), 5000, 11000) * dec(1.3, 6) * .15 + np.sin(2 * np.pi * np.minimum(200 + t * 12000, 15000) * t) * .02), .6)
    t = T(.9); save('power_off', fade(np.sin(2 * np.pi * (900 * np.exp(-t * 9) + 40) * t) * dec(.9, 6) + bp(noise(.9), 300, 3000) * dec(.9, 25) * .8), .6)
    x = np.zeros(int(.7 * SR))
    for i in range(16): at(x, bp(noise(.05), rng.uniform(200, 2000), rng.uniform(2500, 9000)) * (rng.random() > .3), i * .04, rng.random())
    save('glitch', fade(np.round(x * 6) / 6), .4)
    x = np.zeros(int(1.2 * SR)); 
    for i in range(3): t = T(.22); at(x, fade(np.sign(np.sin(2 * np.pi * (740 if i % 2 == 0 else 620) * t))), i * .26)
    save('alarm', lp(x, 3000), .35)
    x = np.zeros(int(.16 * SR)); at(x, modes([540, 1020, 1900], [60, 80, 140], [1, .5, .3], .12) + bp(noise(.12), 1500, 5000) * dec(.12, 200) * .6, .002); save('tile', fade(x), .4)
    x = np.zeros(int(.4 * SR)); at(x, bp(noise(.3), 1500, 7000) * np.abs(lp(noise(.3), 30)) * 12, .02); save('paper', fade(x), .25)
    x = np.zeros(int(.35 * SR)); at(x, modes([260, 520, 1400], [45, 60, 120], [1, .5, .4], .15) + bp(noise(.15), 900, 5000) * dec(.15, 120), .005); save('tape', fade(x), .5)
    t = T(.05); save('tick', fade(np.sin(2 * np.pi * 1300 * t) * dec(.05, 80)), .25)

DTMF = {c: (r, k) for r, row in ((697, '123A'), (770, '456B'), (852, '789C'), (941, '*0#D')) for k, c in zip((1209, 1336, 1477), row)}

def babble(d, f0, form=1.0, rate=5.0, sr=22050):
    n = int(d * sr); out = np.zeros(n); V = [(730, 1090, 2440), (270, 2290, 3010), (300, 870, 2240), (530, 1840, 2480), (570, 840, 2410), (440, 1020, 2240), (490, 1350, 1690)]
    i = 0; ph = 0; base = f0
    while i < n:
        L = int(sr / rate * rng.uniform(.6, 1.35)); L = min(L, n - i)
        if L < 200: break
        if rng.random() < .1: i += int(sr * rng.uniform(.08, .22)); base = f0 * rng.uniform(.95, 1.15); continue
        t = np.arange(L) / L; f = base * (1.05 - .12 * t + .05 * np.sin(t * 5 + rng.random() * 6)) * (1 + .008 * lp(rng.standard_normal(L), 30, sr) * 10); base *= rng.uniform(.95, 1.02)
        p = ph + np.cumsum(f / sr); ph = p[-1]; g = (p % 1.0); src = np.where(g < .6, np.sin(np.pi * g / .6) ** 2, 0); src = np.diff(src, prepend=0) * 9 + rng.standard_normal(L) * .02; v = V[rng.integers(len(V))]; y = np.zeros(L)
        for F, bw, a in zip(v, (80, 110, 170), (1, .55, .25)): F = F * form; r = np.exp(-np.pi * bw / sr); y += a * lfilter([1 - r], [1, -2 * r * np.cos(2 * np.pi * F / sr), r * r], src)
        env = np.sin(np.pi * np.clip(t, 0, 1)) ** .55; y *= env * rng.uniform(.6, 1); c = int(sr * rng.uniform(.015, .05))
        if rng.random() < .55 and c < L: y[:c] += bp(rng.standard_normal(c), 1800, 6500, sr) * .03 * np.linspace(1, 0, c)
        out[i:i + L] += y; i += L
    return norm(out, .9)
def up(x, a=22050): return np.interp(np.arange(int(len(x) * SR / a)) * a / SR, np.arange(len(x)), x)

VO = {'nora': (190, 1.12, 5.2), 'ben': (112, .95, 4.6), 'ray': (98, .92, 5.4), 'walt': (92, .9, 3.8), 'eli': (125, 1.0, 5.6), 'prui': (108, .96, 4.0), 'irene': (205, 1.15, 4.6), 'robot': (150, 1.05, 4.4)}
def talk():
    for k, (f, fm, r) in VO.items(): save('talk_' + k, loop(bp(up(babble(9, f, fm, r)), 280, 3300), .15), .45)

# записи с субтитрами: (кто, текст, пауза после)
TAPES = {
 'show_0926': [('nora', 'Три часа сорок минут, вы слушаете «Ночную сову» на 88,3. На линии Бен. Привет, Бен.', .5), ('ben', 'Привет, Нора. Я обычно не звоню. Я охранник, ночная смена, сидишь и слушаешь.', .5), ('nora', 'И где ты сторожишь?', .4), ('ben', 'Лучше не буду говорить. Я про сон хотел. Мне третью ночь снится лестница. Винтовая, мокрая. Я поднимаюсь, а наверху свет.', .6), ('nora', 'Свет какой?', .5), ('ben', 'Тёплый. Такой, что хочется идти. А просыпаюсь я на причале. Босиком.', 1.0), ('nora', 'Бен. Ты сейчас где?', .7), ('ben', 'Дома. Дверь запер на два замка, ключ отдал соседке. Просто решил, что кто-то должен знать.', .6), ('nora', 'Ты пятый, кто рассказывает мне этот сон.', 1.2)],
 'memo_1109': [('nora', 'Заметка для себя, девятое ноября.', .5), ('nora', 'Я записала эфир на выходе из студии и дома, с приёмника. Сравнила.', .6), ('nora', 'В студии в 03:47 тишина. Сорок секунд чистой тишины. А в приёмнике тон есть.', .8), ('nora', 'Значит, тон идёт не из студии. Его подмешивают после нас, где-то по дороге к антенне.', .7), ('nora', 'Кто-то в городе держит второй передатчик.', 1.0)],
 'last_show': [('nora', 'Три часа сорок шесть минут. Обычно в это время я молчу и пускаю чужой сигнал. Сегодня не пущу.', .8), ('nora', 'Меня зовут Нора Уитлок. Моя мать Грейс вошла в воду тридцатого апреля прошлого года. Она умела плавать лучше всех в этом городе.', .8), ('nora', 'Если вы участвовали в бесплатном исследовании сна, выключите радио. Прямо сейчас. Заприте дверь и отдайте ключ.', 1.0), ('nora', 'Уолт, я выхожу.', 2.2), ('ray', 'Где она? Где она, чёрт возьми? Микрофон включён, выключи его.', 1.5)],
}
def wave_png(name, x, sr):
    W, H = 900, 180; im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); dr = ImageDraw.Draw(im); m = x if x.ndim == 1 else x.mean(1); k = len(m) // W; pk = np.abs(m[:k * W]).reshape(W, k); a = pk.max(1); r = np.sqrt((pk ** 2).mean(1)); a, r = a / a.max(), r / a.max() if a.max() > 1 else r
    a = pk.max(1) / pk.max(); r = np.sqrt((pk ** 2).mean(1)) / pk.max()
    for i in range(W): dr.line((i, H / 2 - a[i] * 85, i, H / 2 + a[i] * 85), fill=(232, 173, 45, 120)); dr.line((i, H / 2 - r[i] * 85, i, H / 2 + r[i] * 85), fill=(255, 214, 120, 255))
    im.save(f'{IMG}/wave_{name}.png')
def spec_png(name, x, sr, fmax=8000, db=60):
    m = x if x.ndim == 1 else x.mean(1); f, t, s = spectrogram(m, sr, nperseg=2048, noverlap=2048 - max(64, min(1800, len(m) // 1200))); s = 10 * np.log10(s[f <= fmax] + 1e-12); s = np.clip((s - s.max() + db) / db, 0, 1)[::-1]
    stops = np.array([(0, 10, 17, 20), (.35, 24, 66, 74), (.6, 150, 74, 50), (.82, 232, 173, 45), (1, 255, 244, 214)]); c = np.stack([np.interp(s, stops[:, 0], stops[:, i]) for i in (1, 2, 3)], -1).astype(np.uint8); Image.fromarray(c).resize((900, 180), Image.LANCZOS).save(f'{IMG}/spec_{name}.png')
def tape(name, x, sr=SR, **k): save(name, x, .75); wave_png(name, norm(x), sr); spec_png(name, norm(x), sr, **k)
def hiss(x, g=.02): return x + bp(noise(len(x) / SR)[:len(x)], 500, 7000) * g + .01 * np.sin(2 * np.pi * 60 * np.arange(len(x)) / SR)
def tapes():
    subs = {}
    for name, lines in TAPES.items():
        parts, t, sub = [np.zeros(int(.8 * SR))], .8, []
        for who, txt, pause in lines:
            d = len(txt) / 15 + .5; f, fm, r = VO[who]; y = up(babble(d, f, fm, r)); y = bp(y, 90, 7000) if who == 'nora' else bp(y, 300, 3200); sub.append([round(t, 2), round(t + d + .25, 2), who, txt]); parts += [fade(y) * .8, np.zeros(int(pause * SR))]; t += len(y) / SR + int(pause * SR) / SR
        x = np.concatenate(parts + [np.zeros(int(.8 * SR))])
        if name == 'last_show':
            k = sf.read(f'{OUT}/knock.ogg')[0].mean(1); at(x, k, sub[-1][0] - 2.1, .9)
        subs[name] = sub; tape(name, hiss(x), fmax=6000)
        if name == 'memo_1109':
            tt = np.arange(len(x)) / SR; tape(name + '_raw', x * .35 + bp(noise(len(x) / SR)[:len(x)], 400, 6000) * .5 + .4 * np.sin(2 * np.pi * 440 * tt + 6 * np.sin(2 * np.pi * .7 * tt)), fmax=6000)
    json.dump(subs, open(f'{OUT}/subs.json', 'w'), ensure_ascii=False, indent=1)
    x = np.zeros(int(7.2 * SR))
    for i, ch in enumerate('5550148'): a, b = DTMF[ch]; t = T(.45); at(x, fade(np.sin(2 * np.pi * a * t) + np.sin(2 * np.pi * b * t)), .5 + i * .9, .5)
    tape('line2', hiss(x, .03), fmax=2000, db=45)
    def paint(txt, d, lo, hi, size=150):
        f = ImageFont.truetype(HERE + '/../fonts/mono_bold.ttf', size); w = int(f.getlength(txt)) + 40; im = Image.new('L', (w, int(size * 1.15)), 0); ImageDraw.Draw(im).text((20, -size * .12), txt, fill=255, font=f); a = np.asarray(im.resize((int(d * 40), 56)), float)[::-1] / 255; n = int(d * SR); t = np.arange(n) / SR; o = np.zeros(n); xi = np.linspace(0, a.shape[1] - 1, n)
        for r in range(a.shape[0]): o += np.interp(xi, np.arange(a.shape[1]), a[r]) * np.sin(2 * np.pi * (lo + (hi - lo) * r / a.shape[0]) * t + rng.random() * 6)
        return o
    d = 12; t = T(d); x = paint('ИДИ К СВЕТУ', d, 2200, 5600) * .05 + .5 * np.sin(2 * np.pi * 174 * t) * (1 + .4 * np.sin(2 * np.pi * 4 * t)) + .3 * np.sin(2 * np.pi * 261 * t); tape('tone', fade(hiss(x, .01), .5, .5), fmax=7000, db=55)
    fan = sf.read(f'{OUT}/fan.ogg')[0]; d = 8.0; x = fan[:int(d * SR)] * .5; p = paint('0619', d, 2600, 5200)[:len(x)] * .012; tape('hum', x + p, fmax=7000, db=70)
    # колыбельная Грейс: музыкальная шкатулка
    x = np.zeros(int(24 * SR)); q = .6; mel = [(76, 1), (72, 1), (69, 1), (71, 1), (72, 1), (69, 3), (76, 1), (74, 1), (72, 1), (71, 1), (69, 1), (68, 3), (69, 1), (72, 1), (76, 1), (77, 1), (76, 1), (74, 3), (72, 1), (71, 1), (69, 1), (68, 1), (71, 1), (69, 4)]; tt = .6
    for m, l in mel: f = 440 * 2 ** ((m - 69) / 12); at(x, modes([f * 2, f * 4.02, f * 7.1, f], [2.6, 4.5, 9, 3], [1, .35, .12, .3], 2.6), tt + rng.random() * .015, .6); tt += l * .56
    y = verb(x, 1.8, .3, 3500); tape('grace', hiss(y.mean(1), .015), fmax=5000)
    M = {'C': '-.-.', 'A': '.-', 'L': '.-..', '0': '-----', '1': '.----', '6': '-....', '2': '..---', ' ': ' '}; u = .13; seq = []
    for ch in 'CALL 0162':
        if ch == ' ': seq.append((0, 4)); continue
        for s in M[ch]: seq += [(1, 1 if s == '.' else 3), (0, 1)]
        seq.append((0, 2))
    seq.append((0, 10)); ev, tq = [], 0; x = []
    for on, l in seq: n = int(l * u * SR); x.append(fade(np.sin(2 * np.pi * 640 * np.arange(n) / SR), .004, .004) * on); on and ev.append([round(tq, 3), round(tq + n / SR, 3)]); tq += n / SR
    save('morse', hiss(np.concatenate(x), .04), .5); json.dump({'len': tq, 'on': ev}, open(f'{OUT}/morse.json', 'w'))

def mf(m): return 440 * 2 ** ((m - 69) / 12)
def ep(m, d, v=1.0):
    t = T(d); f = mf(m); return v * (np.sin(2 * np.pi * f * t + 1.6 * v * np.sin(2 * np.pi * f * t) * np.exp(-t * 3) + .25 * np.sin(2 * np.pi * f * 14 * t) * np.exp(-t * 22)) * np.exp(-t * (1.1 + m / 90)) * np.minimum(1, t * 300)) * np.minimum(1, (d - t) * 12)
def piano(m, d, v=1.0):
    t = T(d); f = mf(m); o = np.zeros(len(t))
    for h in range(1, 9):
        if f * h > 9000: break
        o += np.sin(2 * np.pi * f * h * np.sqrt(1 + .0004 * h * h) * t + h) * np.exp(-t * (.8 + h * .55 + m / 80)) / h ** (1.5 - .3 * v)
    return v * o * np.minimum(1, t * 400) * np.minimum(1, (d - t) * 10)
def pad(ms, d, cut=1100):
    t = T(d); o = np.zeros((len(t), 2))
    for m in ms:
        for c in (0, 1):
            for det in (-.09, .05, .11): f = mf(m + det * (1 if c else -1)); o[:, c] += ((f * t + rng.random()) % 1 - .5)
    e = np.minimum(1, t / (d * .3)) * np.minimum(1, (d - t) / (d * .3)); return lp(lp(o, cut), cut * 1.6) * e[:, None] / len(ms)
def bass(m, d): t = T(d); return (np.sin(2 * np.pi * mf(m) * t) + .3 * np.sin(4 * np.pi * mf(m) * t)) * np.exp(-t * 2.2) * np.minimum(1, t * 120) * np.minimum(1, (d - t) * 20)
def crackle(d, g=.02):
    x = np.zeros((int(d * SR), 2))
    for _ in range(int(d * 9)): at(x, np.outer(noise(.003) * dec(.003, 900), [rng.random(), rng.random()]), rng.random() * d, rng.random() ** 4)
    return x * g * 8 + lp(np.stack([noise(d), noise(d)], 1), 3000)[:len(x)] * g * .12
def st(x, p=.5): return np.stack([x * np.sqrt(1 - p), x * np.sqrt(p)], 1)
def song(name, bpm, chords, reps, scale, kind, seed):
    r = np.random.default_rng(seed); b = 60 / bpm; bar = 4 * b; n = len(chords) * reps; d = n * bar + 5; mix = np.zeros((int(d * SR), 2)); prev = scale[len(scale) // 2]
    for i in range(n):
        root, ch = chords[i % len(chords)]; t0 = i * bar + .1; sec = i // len(chords); at(mix, pad(ch, bar * 1.35, 700 + 200 * (sec % 3)), t0, .16 if kind != 'amb' else .3)
        if kind in ('jazz', 'lofi'):
            for q, v in ((0, .5), (1.62 if kind == 'jazz' else 1.5, .32), (2.66, .28)):
                if r.random() < .85:
                    for j, m in enumerate(ch): at(mix, st(ep(m, b * 1.9, v), .3 + .1 * j), t0 + q * b + j * .012 + r.random() * .012, .2)
            for q, m in ((0, root), (1.66, root + 7), (2, root), (3.3, root + r.choice([10, 7, 5]))): at(mix, st(bass(m, b * 1.1)), t0 + q * b, .34)
            if sec > 0 or kind == 'lofi':
                for q in range(8):
                    sw = (q // 2 + (.64 if q % 2 else 0)) * b; h = hp(noise(.05), 6500) * dec(.05, 70); at(mix, st(h, .6), t0 + sw, (.05 if q % 2 else .09) * r.uniform(.6, 1))
                for q in (1, 3): s = bp(noise(.22), 900, 5200) * dec(.22, 22) if kind == 'jazz' else (bp(noise(.14), 700, 6000) * dec(.14, 32) + modes([195, 330], [30, 40], [1, .5], .14)); at(mix, st(s, .45), t0 + q * b, .1 if kind == 'jazz' else .17)
                if kind == 'lofi':
                    for q in (0, 1.6, 2.5): t = T(.25); at(mix, st(np.sin(2 * np.pi * (45 * t + 5 * (1 - np.exp(-t * 35)))) * np.exp(-t * 14)), t0 + q * b, .55)
        if kind == 'dark':
            at(mix, st(modes([mf(root), mf(root) * 1.006, mf(root) * 2.01], [.35, .3, .7], [1, .8, .3], bar)), t0, .28)
            if i % 2: at(mix, st(piano(ch[r.integers(len(ch))] + 12, 3.5, .5), r.random()), t0 + b * r.choice([1, 1.5, 2.5]), .3); 
            if i % 4 == 3: at(mix, st(bp(noise(2.5), 300, 900) * np.sin(np.linspace(0, np.pi, int(2.5 * SR))) ** 3), t0, .14)
            continue
        dens = {'jazz': .55, 'lofi': .42, 'amb': .38, 'hope': .62}[kind]; q = 0.0
        while q < 4 and not (sec == 0 and kind != 'hope'):
            if r.random() < dens:
                near = [m for m in scale if abs(m - prev) <= 5 and (q % 1 or m % 12 in [c % 12 for c in ch])] or [prev]; prev = int(r.choice(near)); l = r.choice([.5, 1, 1.5]); ins = piano if kind != 'lofi' else ep; at(mix, st(ins(prev, max(1.4, l * b * 2), r.uniform(.35, .65)), .62), t0 + q * b + r.random() * .015, .36)
            q += r.choice([.5, 1, 1]) if kind != 'amb' else r.choice([1, 1.5, 2])
        if kind == 'hope':
            for j in range(8): at(mix, st(piano(ch[[0, 1, 2, 1, 3 % len(ch), 2, 1, 2][j]], b * 1.4, .32), .35), t0 + j * b / 2, .3)
    x = verb(mix, 2.4 if kind in ('amb', 'dark') else 1.7, .34 if kind in ('amb', 'dark') else .22, 3500); x = lp(x, 7500) + (crackle(d) if kind != 'hope' else 0)[:len(x)] if kind != 'hope' else x; x = np.tanh(x / np.max(np.abs(x)) * 1.5); x = fade(x, .05, 3.5); x = (x / np.max(np.abs(x)) * .8).astype(np.float32)
    with sf.SoundFile(f'{OUT}/m_{name}.ogg', 'w', SR, 2) as f:
        for i in range(0, len(x), 8192): f.write(x[i:i + 8192])
MUS = {
 'harbor': lambda: song('harbor', 66, [(33, [57, 60, 64, 71]), (41, [57, 60, 64, 67]), (38, [57, 60, 65, 72]), (40, [56, 62, 65, 71])], 6, [69, 71, 72, 74, 76, 79, 81, 83, 84], 'jazz', 5),
 'static88': lambda: song('static88', 74, [(38, [57, 60, 65, 69]), (43, [59, 62, 65, 69]), (36, [55, 59, 64, 67]), (33, [55, 61, 64, 67])], 6, [67, 69, 72, 74, 76, 79, 81], 'lofi', 9),
 'lowtide': lambda: song('lowtide', 52, [(33, [57, 64, 69, 72]), (41, [53, 60, 69, 76]), (36, [55, 60, 67, 74]), (43, [55, 62, 67, 71])], 4, [72, 74, 76, 79, 81, 84], 'amb', 3),
 'room6': lambda: song('room6', 50, [(33, [45, 52, 53, 60]), (32, [44, 51, 53, 59]), (33, [45, 52, 58, 60]), (29, [41, 48, 52, 59])], 4, [57], 'dark', 8),
 'dawn': lambda: song('dawn', 72, [(36, [60, 64, 67, 71]), (33, [57, 64, 67, 72]), (41, [57, 60, 65, 69]), (43, [59, 62, 67, 69])], 5, [72, 74, 76, 79, 81, 83, 84], 'hope', 4)}
if __name__ == '__main__':
    if GROUP in ('all', 'sfx'): sfx()
    if GROUP in ('all', 'talk'): talk()
    if GROUP in ('all', 'tapes'): tapes()
    if GROUP in MUS: MUS[GROUP]()
    if GROUP == 'all': [f() for f in MUS.values()]
    print('ok', GROUP)
