"""v1.4: ambiente espacial y sonidos para audio 3D (pensado para audífonos).
Todo es síntesis propia. Los loops son perfectos (todas las frecuencias completan ciclos enteros).
Uso: python3 tools/gen_sounds_v14.py sounds/
- amb_space / amb_station / amb_omega: fondos estéreo (anchos, sin saturar)
- amb_*: sonidos sueltos que el juego coloca en 3D alrededor del jugador (crujidos, sonar, radio...)
- bolt_loop: zumbido de un disparo enemigo (con efecto Doppler al pasar junto a ti)
- enemy_hum: motor de los drones enemigos (para oír dónde están)"""
import os, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt

OUT = sys.argv[1]
SR = 44100
rng = np.random.default_rng(1404)


def N(d):
    return int(round(SR * d))


def T(d):
    return np.arange(N(d)) / SR


def save(name, x, gain=0.7, loop=False):
    x = np.asarray(x, float)
    if x.ndim == 1:
        x = x[:, None]
    x = x - x.mean(axis=0)
    peak = np.max(np.abs(x)) or 1.0
    x = np.clip(x / peak * gain, -1, 1)
    if not loop:
        f = min(len(x), int(SR * 0.01))
        x[-f:] *= np.linspace(1, 0, f)[:, None]
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(x.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], btype="band", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, btype="low", fs=SR, output="sos"), x)


def circ_noise(n, lo, hi, tilt=0.0):
    """Ruido periódico (loop perfecto) filtrado por FFT; tilt < 0 = más grave (tipo rosa/café)."""
    spec = np.fft.rfft(rng.normal(0, 1, n))
    f = np.fft.rfftfreq(n, 1 / SR)
    mask = (f >= lo) & (f <= hi)
    spec[~mask] = 0
    f[0] = 1
    spec *= f ** tilt
    x = np.fft.irfft(spec, n)
    return x / (np.max(np.abs(x)) or 1)


def lfo(t, period, phase=0.0):
    return np.sin(2 * np.pi * t / period + phase)


def env(n, a=0.01, tau=0.3):
    t = np.arange(n) / SR
    return np.clip(t / max(a, 1e-4), 0, 1) * np.exp(-t / tau)


# ------------------------------------------------------------------ FONDOS (estéreo, loop)
def space_bed(dur, base, dark=False):
    t = T(dur)
    n = len(t)
    L = np.zeros(n)
    R = np.zeros(n)
    # dron grave con batimiento lento (frecuencias con ciclos enteros en el loop)
    for k, (f, amp) in enumerate([(base, 1.0), (base * 1.5, 0.5), (base * 2.0, 0.35), (base * 3.0, 0.12)]):
        f = round(f * dur) / dur
        detune = 1.0 / dur * (2 + k)
        L += amp * np.sin(2 * np.pi * f * t) * (0.7 + 0.3 * lfo(t, dur / 2, k))
        R += amp * np.sin(2 * np.pi * (f + detune) * t + k) * (0.7 + 0.3 * lfo(t, dur / 2, k + 1.5))
    # "aire" del espacio: ruido grave que respira, distinto en cada oído
    air_l = circ_noise(n, 60, 500, -0.8) * (0.6 + 0.4 * lfo(t, dur / 3))
    air_r = circ_noise(n, 60, 500, -0.8) * (0.6 + 0.4 * lfo(t, dur / 3, 2.0))
    # brillo lejano (estrellas): agudos muy suaves que se mueven de un lado a otro
    shimmer = circ_noise(n, 2500, 7000, -0.3)
    pan = 0.5 + 0.5 * lfo(t, dur / 2, 0.7)
    sh_amp = 0.08 * (0.5 + 0.5 * lfo(t, dur / 5, 1.0)) ** 2
    L += air_l * 0.55 + shimmer * sh_amp * (1 - pan)
    R += air_r * 0.55 + shimmer * sh_amp * pan
    if dark:
        sub = np.sin(2 * np.pi * (round(base * 0.5 * dur) / dur) * t) * (0.5 + 0.5 * lfo(t, dur / 6)) ** 3
        L += sub * 0.6
        R += sub * 0.6
    return np.stack([L, R], axis=1)


def station_bed(dur):
    t = T(dur)
    n = len(t)
    hum = np.zeros(n)
    for h, a in [(1, 1.0), (2, 0.5), (3, 0.3), (4, 0.15), (6, 0.08)]:
        f = round(50 * h * dur) / dur
        hum += a * np.sin(2 * np.pi * f * t)
    vent_l = circ_noise(n, 150, 2500, -1.0) * (0.8 + 0.2 * lfo(t, dur / 4))
    vent_r = circ_noise(n, 150, 2500, -1.0) * (0.8 + 0.2 * lfo(t, dur / 4, 1.3))
    tick = np.zeros(n)
    L = hum * 0.25 + vent_l * 0.7 + tick
    R = hum * 0.25 + vent_r * 0.7
    return np.stack([L, R], axis=1)


save("amb_space", space_bed(30.0, 41.0), 0.55, loop=True)
save("amb_station", station_bed(20.0), 0.5, loop=True)
save("amb_omega", space_bed(30.0, 36.0, dark=True), 0.6, loop=True)


# ------------------------------------------------------------------ SONIDOS SUELTOS (mono, para 3D)
def creak():
    d = 1.6
    t = T(d)
    f = 70 + 40 * np.sin(2 * np.pi * 0.7 * t) + 15 * rng.normal(0, 1, len(t)).cumsum() / np.sqrt(np.arange(1, len(t) + 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sign(np.sin(ph)) * 0.4 + np.sin(ph * 3.1) * 0.3
    x = band(x, 120, 2500) * env(len(t), 0.2, 0.6)
    return x


def ping():
    d = 3.0
    t = T(d)
    x = sum(np.sin(2 * np.pi * f * t) * a for f, a in [(1180, 1.0), (2360, 0.25), (1770, 0.15)])
    x *= env(len(t), 0.004, 0.7)
    echo = np.zeros_like(x)
    for k, delay in enumerate([0.35, 0.7, 1.05]):
        s = N(delay)
        echo[s:] += x[:-s] * (0.45 ** (k + 1))
    return x + echo


def radio(seed):
    r = np.random.default_rng(seed)
    d = r.uniform(1.2, 2.2)
    t = T(d)
    n = len(t)
    static = band(r.normal(0, 1, n), 800, 3500) * 0.35
    # "voz" ininteligible: formantes que cambian rápido
    voice = np.zeros(n)
    pos = 0
    while pos < n - N(0.1):
        ln = N(r.uniform(0.06, 0.18))
        f0 = r.uniform(110, 170)
        seg_t = np.arange(ln) / SR
        src = np.sign(np.sin(2 * np.pi * f0 * seg_t))
        f1, f2 = r.uniform(400, 800), r.uniform(1000, 2200)
        seg = band(src, f1 * 0.8, f1 * 1.2) + band(src, f2 * 0.85, f2 * 1.15) * 0.6
        seg *= np.hanning(ln)
        voice[pos:pos + ln] += seg[:n - pos]
        pos += ln + N(r.uniform(0.0, 0.08))
    beeps = np.zeros(n)
    for s in [0, n - N(0.12)]:
        b = np.sin(2 * np.pi * 1400 * np.arange(N(0.09)) / SR) * np.hanning(N(0.09))
        beeps[s:s + len(b)] += b[:n - s]
    x = band(voice, 300, 3200) * 0.8 + static + beeps * 0.5
    return x * np.clip(np.minimum(t / 0.05, (d - t) / 0.08), 0, 1)


def whale():
    d = 4.5
    t = T(d)
    f = 180 * (1 + 0.6 * np.sin(np.pi * t / d)) * (1 - 0.25 * t / d)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.4 * np.sin(2.01 * ph) + 0.2 * np.sin(3.02 * ph)
    x *= np.sin(np.pi * t / d) ** 2 * (0.8 + 0.2 * np.sin(2 * np.pi * 5 * t))
    return lp(x, 1800)


def rumble():
    d = 3.5
    t = T(d)
    x = lp(rng.normal(0, 1, len(t)), 180, 4) * env(len(t), 0.05, 0.9)
    x += np.sin(2 * np.pi * 38 * t) * env(len(t), 0.02, 0.7) * 0.5
    return x


def beacon():
    d = 1.4
    x = np.zeros(N(d))
    for k in range(3):
        s = N(0.35 * k)
        tt = np.arange(N(0.25)) / SR
        b = np.sin(2 * np.pi * 880 * tt) * env(len(tt), 0.003, 0.08)
        x[s:s + len(b)] += b
    return x


save("amb_creak", creak(), 0.6)
save("amb_ping", ping(), 0.55)
for i in range(3):
    save("amb_radio%d" % (i + 1), radio(77 + i), 0.55)
save("amb_whale", whale(), 0.5)
save("amb_rumble", rumble(), 0.7)
save("amb_beacon", beacon(), 0.45)

# ------------------------------------------------------------------ LOOPS 3D
d = 1.0
t = T(d)
ph = 2 * np.pi * 180 * t
bolt = np.sin(ph) + 0.6 * np.sign(np.sin(2 * ph)) * 0.4 + 0.3 * np.sin(3 * ph)
bolt *= 0.8 + 0.2 * np.sin(2 * np.pi * 30 * t)
bolt += circ_noise(len(t), 1500, 6000, -0.2) * 0.25
save("bolt_loop", bolt, 0.6, loop=True)

d = 2.0
t = T(d)
ph = 2 * np.pi * 110 * t
hum = np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph + 1)
hum *= 0.7 + 0.3 * np.sin(2 * np.pi * 12 * t)      # rotores
hum += circ_noise(len(t), 400, 3000, -0.6) * 0.35
save("enemy_hum", hum, 0.55, loop=True)
print("ok v14 sounds")
