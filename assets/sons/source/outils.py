# Outils de synthèse sonore : bruit par bandes, résonances, balayages, écho, saturation. Tout est calculé, en 44,1 kHz.
import numpy as np, wave, struct, os
SR = 44100
R = np.random.default_rng(7)

def N(s): return int(round(s * SR))
def T(n): return np.arange(n) / SR

def bruit(n, f1, f2, pente=4):
    """bruit entre f1 et f2 (boucle parfaite : il est périodique), puissance 1"""
    f = np.fft.rfftfreq(n, 1 / SR) + 1e-6
    g = 1 / np.sqrt((1 + (f1 / f) ** (2 * pente)) * (1 + (f / f2) ** (2 * pente)))
    x = np.fft.irfft(g * np.exp(2j * np.pi * R.random(len(f))), n)
    return x / (x.std() + 1e-12)

def env(n, dec, att=.0004, debut=0.):
    t = T(n) - debut
    return np.where(t < 0, 0, np.minimum(1, np.maximum(t, 0) / att) * np.exp(-np.maximum(t, 0) / dec))

def couches(n, l, large=.5):
    """l : (f1, f2, niveau, durée[, attaque[, début]]) ; rendu stéréo, les aigus et le milieu s étalent sur les côtés"""
    o = np.zeros((n, 2))
    for c in l:
        f1, f2, a, d = c[:4]
        e = env(n, d, *(c[4:] or ()))
        w = large * min(1, f2 / 900)
        m = bruit(n, f1, f2); s = bruit(n, f1, f2)
        o[:, 0] += a * e * (m * np.sqrt(1 - w * w / 2) + s * w * .7)
        o[:, 1] += a * e * (m * np.sqrt(1 - w * w / 2) - s * w * .7)
    return o

def balaye(n, f0, f1, tau, dec, att=.001, debut=0.):
    t = np.maximum(T(n) - debut, 0)
    ph = 2 * np.pi * (f1 * t + (f0 - f1) * tau * (1 - np.exp(-t / tau)))
    return np.sin(ph) * env(n, dec, att, debut)

def modes(n, fs, decs, amps, debut=0.):
    """résonance d'une pièce de métal : sinus amortis aux fréquences non harmoniques"""
    t = np.maximum(T(n) - debut, 0); o = np.zeros(n)
    for f, d, a in zip(fs, decs, amps): o += a * np.sin(2 * np.pi * f * t + R.random() * 6) * np.exp(-t / d)
    return o * np.minimum(1, t / .0005)

def metal(n, f0, nb, dec, debut=0., brillant=.8):
    r = np.array([1, 1.58, 2.24, 2.92, 3.46, 4.18, 5.43, 6.79, 8.21, 9.6, 11.3, 13.1])[:nb]
    f = f0 * r * R.uniform(.96, 1.04, nb)
    return modes(n, f, dec / (1 + .35 * np.arange(nb)), brillant ** np.arange(nb), debut) / np.sqrt(nb / 3)

def scie(ph): return 2 * (ph % 1) - 1

def sat(x, g): return np.tanh(x * g) / np.tanh(g)

def filtre(x, f1=0, f2=1e9, pente=2):
    n = len(x); m = n + N(.1); f = np.fft.rfftfreq(m, 1 / SR) + 1e-6
    # coupe-haut causal (Butterworth à phase minimale approchée) : pas de pré-écho sur les attaques
    s = 1j * f
    h = (1 / (1 + s / f2)) ** pente * ((s / f1) / (1 + s / f1)) ** pente if f1 > 0 else (1 / (1 + s / f2)) ** pente
    X = np.fft.rfft(x, m, axis=0)
    return np.fft.irfft(X * (h[:, None] if x.ndim == 2 else h), m, axis=0)[:n]

def st(x): return x if x.ndim == 2 else np.repeat(x[:, None], 2, 1)

def allonge(x, s):
    x = st(x); n = N(s)
    return np.vstack([x, np.zeros((max(0, n - len(x)), 2))])[:n]

def _ir(s, bandes, echos, pre):
    n = N(s); o = np.zeros((n, 2)); t = T(n)
    for f1, f2, a, d in bandes:
        e = np.where(t < pre, 0, (1 - np.exp(-np.maximum(t - pre, 0) / .03)) * np.exp(-np.maximum(t - pre, 0) / d)) * a
        o[:, 0] += bruit(n, f1, f2) * e; o[:, 1] += bruit(n, f1, f2) * e
    o /= np.sqrt((o ** 2).sum() / 2)
    for k, (d, a) in enumerate(echos):          # parois du cratère : l onde revient, plus sourde à chaque fois
        m = N(.05 + .02 * k); b = np.zeros((n, 2)); i = N(d)
        g = st(bruit(m, 90, 1600 / (1 + k * .5)) * env(m, .010 + .005 * k, .003))
        b[i:i + m] = g[:max(0, n - i)]; b /= np.sqrt((b ** 2).sum() / 2)
        p = .75 if k % 2 else .25
        o += b * a * np.array([1 - p, p]) * 1.4
    return o

DEHORS = _ir(3.2, [(45, 240, 1.2, .85), (240, 900, .75, .48), (900, 2600, .22, .2)], [(.105, .5), (.19, .42), (.31, .3), (.47, .2)], .02)
VASTE = _ir(5.0, [(32, 180, 1.4, 1.5), (180, 700, .7, .9), (700, 2200, .16, .35)], [(.16, .45), (.33, .4), (.58, .28), (.9, .18)], .03)
SALLE = _ir(1.2, [(60, 320, 1, .24), (320, 1400, .7, .15), (1400, 4000, .16, .07)], [], .004)

def fort(x, w=.05):
    """niveau efficace des 50 ms les plus fortes"""
    c = np.concatenate([[0], np.cumsum((x ** 2).mean(1))]); k = N(w)
    return np.sqrt((c[k:] - c[:-k]).max() / k)

def echo(x, ir, a):
    """a = niveau de l écho par rapport au coup direct : l impact doit toujours dominer sa queue"""
    x = st(x); m = len(x) + len(ir)
    e = np.fft.irfft(np.fft.rfft(x, m, axis=0) * np.fft.rfft(ir, m, axis=0), m, axis=0)[:len(x)]
    return x + e * a * fort(x) / fort(e)

def dense(x, p=.3, w=.03):
    """remonte la queue du son par rapport à l attaque : c est ce qui donne l épaisseur"""
    e = (st(x) ** 2).mean(1); n = N(w); k = np.hanning(2 * n + 1); k /= k.sum()
    m = len(e) + len(k); e = np.sqrt(np.maximum(np.fft.irfft(np.fft.rfft(e, m) * np.fft.rfft(k, m), m)[n:n + len(x)], 0)) + 1e-9
    g = (np.maximum(e, e.max() * .004) / e.max()) ** -p
    return st(x) * g[:, None]

BORNES = (0, 120, 400, 2000, 6000, 22050)
def equilibre(x, cible, force=.85, borne=14):
    """rapproche la répartition grave / corps / médium / présence / air de la cible (parts d énergie), en courbe douce"""
    cible = np.array(cible, float) / np.sum(cible); m = min(len(x), N(.5)) if len(x) < N(6) else len(x)
    S = (np.abs(np.fft.rfft(x[:m], axis=0)) ** 2).sum(1); fr = np.fft.rfftfreq(m, 1 / SR)
    a = np.array([S[(fr >= BORNES[b]) & (fr < BORNES[b + 1])].sum() for b in range(5)]); a /= a.sum()
    g = np.clip(10 * np.log10((cible + 1e-6) / (a + 1e-6)) * force, -borne, borne)
    n = len(x) + N(.1); f = np.fft.rfftfreq(n, 1 / SR) + 1
    G = 10 ** (np.interp(np.log2(f), np.log2([60, 220, 900, 3500, 9000]), g) / 20)
    # phase minimale : l égalisation ne crée rien avant l attaque
    L = np.log(np.concatenate([G, G[-2:0:-1]] if n % 2 == 0 else [G, G[:0:-1]])); c = np.fft.ifft(L).real
    w = np.zeros(n); w[0] = 1; w[1:(n + 1) // 2] = 2
    if n % 2 == 0: w[n // 2] = 1
    H = np.exp(np.fft.fft(c * w))[:len(f)]
    return np.fft.irfft(np.fft.rfft(x, n, axis=0) * H[:, None], n, axis=0)[:len(x)]

TIR = (40, 36, 18, 5, 1.2)
def fini(x, crete=.95, gras=1.6, p=0, boucle=False, eq=TIR):
    x = st(x) / (np.abs(x).max() + 1e-9)
    if eq is not None and not boucle: x = equilibre(x, eq); x = equilibre(x, eq)
    if not boucle: x = dense(x, p)
    x = sat(x / np.abs(x).max(), gras)
    x = x - x.mean(0)
    if not boucle: n = N(.03 if len(x) < N(.6) else .12); x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
    return x / np.abs(x).max() * crete

def lire(f):
    w = wave.open(f); x = np.frombuffer(w.readframes(-1), '<i2').astype(float) / 32768
    return st(x.reshape(-1, w.getnchannels()).mean(1))

def ecrire(f, x, boucle=False, mono=False):
    if mono: x = x.mean(1, keepdims=True); pass
    d = (np.clip(x, -1, 1) * 32767).astype('<i2').tobytes(); c = x.shape[1]
    fmt = struct.pack('<4sIHHIIHH', b'fmt ', 16, 1, c, SR, SR * 2 * c, 2 * c, 16)
    smpl = struct.pack('<4sI15I', b'smpl', 60, 0, 0, 22675, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(x) - 1, 0, 0) if boucle else b''
    corps = b'WAVE' + fmt + struct.pack('<4sI', b'data', len(d)) + d + smpl
    open(f, 'wb').write(struct.pack('<4sI', b'RIFF', len(corps)) + corps)
