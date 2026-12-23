"""v1.5: capas de ACCIÓN de la música (síntesis propia, sin copyright).
Cada capa dura exactamente lo mismo que su pista base y va al mismo tempo y en la misma armonía,
así el juego las reproduce juntas y solo sube el volumen de la capa cuando hay combate.
Uso: python3 tools/gen_music_v15.py sounds/
- music_action.wav        -> encima de music.wav (112 BPM, La menor: Am Am F F C C G G)
- music_omega_action.wav  -> encima de music_omega.wav (138 BPM, Re menor: Dm Dm C A ...)
Estéreo, 44.1 kHz, loop perfecto (las colas del final se doblan al inicio)."""
import os, sys, wave
import numpy as np
from scipy.signal import butter, sosfilt

OUT = sys.argv[1] if len(sys.argv) > 1 else "sounds"
SR = 44100
rng = np.random.default_rng(1505)


def frames_of(path):
    with wave.open(path) as w:
        return w.getnframes(), w.getframerate()


def hz(note):
    """'A2', 'C#3'... -> Hz"""
    names = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1,
             "A": 0, "A#": 1, "B": 2}
    n, o = note[:-1], int(note[-1])
    return 440.0 * 2 ** ((names[n] + 12 * (o - 4)) / 12)


def lp(x, f, order=2):
    return sosfilt(butter(order, f, btype="low", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, btype="high", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], btype="band", fs=SR, output="sos"), x)


def kick(d=0.32):
    t = np.arange(int(SR * d)) / SR
    f = 46 + 110 * np.exp(-t * 32)
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t * 9)
    click = hp(rng.normal(0, 1, len(t)), 2500) * np.exp(-t * 300) * 0.25
    return np.tanh((body + click) * 1.6)


def snare(d=0.25):
    t = np.arange(int(SR * d)) / SR
    tone = (np.sin(2 * np.pi * 190 * t) + 0.5 * np.sin(2 * np.pi * 330 * t)) * np.exp(-t * 28)
    noise = bp(rng.normal(0, 1, len(t)), 1200, 9000) * np.exp(-t * 18)
    return tone * 0.5 + noise * 0.8


def hat(d=0.06, open_=False):
    t = np.arange(int(SR * (0.22 if open_ else d))) / SR
    n = hp(rng.normal(0, 1, len(t)), 7000, 4)
    return n * np.exp(-t * (14 if open_ else 70))


def crash(d=1.6):
    t = np.arange(int(SR * d)) / SR
    n = hp(rng.normal(0, 1, len(t)), 4500, 2)
    return n * np.exp(-t * 2.6) * 0.5


def saw(f, n):
    t = np.arange(n) / SR
    # sierra con poca aliasing: suma de armónicos
    x = np.zeros(n)
    k = 1
    while k * f < SR / 2.5 and k < 40:
        x += np.sin(2 * np.pi * k * f * t) / k
        k += 1
    return x


def bass_note(f, d, cutoff=700):
    n = int(SR * d)
    t = np.arange(n) / SR
    x = saw(f, n) * 0.6 + np.sin(2 * np.pi * f * t) * 0.8
    env = np.minimum(1, t / 0.004) * np.exp(-t * 5.5)
    x = lp(x * env, cutoff, 2)
    return np.tanh(x * 1.4)


def pluck(f, d):
    n = int(SR * d)
    t = np.arange(n) / SR
    x = np.sign(np.sin(2 * np.pi * f * t)) * 0.35 + saw(f, n) * 0.4 + np.sin(2 * np.pi * 2 * f * t) * 0.15
    env = np.minimum(1, t / 0.003) * np.exp(-t * 13)
    return lp(x * env, 3800, 2)


def add(buf, sig, at, gain=1.0, pan=0.0):
    """Suma sig (mono) en buf estéreo; lo que se pasa del final da la vuelta al inicio (loop)."""
    n = len(buf)
    i = int(round(at)) % n
    l = np.cos((pan + 1) * np.pi / 4) * gain
    r = np.sin((pan + 1) * np.pi / 4) * gain
    end = i + len(sig)
    if end <= n:
        buf[i:end, 0] += sig * l
        buf[i:end, 1] += sig * r
    else:
        k = n - i
        buf[i:, 0] += sig[:k] * l
        buf[i:, 1] += sig[:k] * r
        buf[: len(sig) - k, 0] += sig[k:] * l
        buf[: len(sig) - k, 1] += sig[k:] * r


def build(total, bpm, bars, roots, chords, name, gains):
    buf = np.zeros((total, 2))
    beat = total / (len(bars) * 4)          # muestras por tiempo (exactas para que el loop cuadre)
    six = beat / 4
    K, S, H, HO = kick(), snare(), hat(), hat(open_=True)
    for b in range(len(bars)):
        b0 = b * 4 * beat
        last_of_phrase = b % 4 == 3
        # BATERÍA: bombo en negras, caja en 2 y 4, platillos en 16avos con acentos
        for q in range(4):
            add(buf, K, b0 + q * beat, gains["kick"])
            if q in (1, 3):
                add(buf, S, b0 + q * beat, gains["snare"], 0.05)
        if last_of_phrase:          # redoble al final de cada frase
            for k in range(4):
                add(buf, S, b0 + 3 * beat + k * six, gains["snare"] * (0.45 + 0.15 * k), -0.1 + 0.07 * k)
        for s16 in range(16):
            if s16 % 4 == 2:
                add(buf, HO, b0 + s16 * six, gains["hat"] * 0.7, 0.35)
            else:
                acc = 1.0 if s16 % 2 == 0 else 0.55
                add(buf, H * (0.9 + 0.2 * rng.random()), b0 + s16 * six, gains["hat"] * acc, 0.35)
        if b % 8 == 0:
            add(buf, crash(), b0, gains["crash"], -0.4)
        # BAJO: corcheas con octava (la nota "salta" en el contratiempo)
        root = hz(roots[b])
        for e in range(8):
            f = root * (2 if e % 2 == 1 else 1)
            add(buf, bass_note(f, beat * 0.48 / SR), b0 + e * beat / 2, gains["bass"])
        # ARPEGIO: 16avos sobre las notas del acorde, rebotando izquierda/derecha
        notes = [hz(n) for n in chords[b]]
        seq = notes + notes[-2:0:-1]
        for s16 in range(16):
            f = seq[s16 % len(seq)] * (2 if (s16 // 8) % 2 == 1 and b % 2 == 1 else 1)
            pan = -0.55 if s16 % 2 == 0 else 0.55
            add(buf, pluck(f, six * 1.6 / SR), b0 + s16 * six, gains["arp"], pan)
    # brillo + control de picos
    buf = np.tanh(buf * 1.1)
    peak = np.max(np.abs(buf)) or 1.0
    buf = buf / peak * 0.85
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((buf * 32767).astype(np.int16).tobytes())
    print(name, total / SR, "s")


if __name__ == "__main__":
    g = {"kick": 0.95, "snare": 0.55, "hat": 0.16, "crash": 0.35, "bass": 0.5, "arp": 0.18}
    # Pista de la academia: 112 BPM, 8 compases, Am Am F F C C G G
    n, sr = frames_of(os.path.join(OUT, "music.wav"))
    total = int(round(n / sr * SR))
    bars = list(range(8))
    build(total, 112, bars,
          ["A1", "A1", "F1", "F1", "C2", "C2", "G1", "G1"],
          [["A3", "C4", "E4"], ["A3", "C4", "E4"], ["F3", "A3", "C4"], ["F3", "A3", "C4"],
           ["C4", "E4", "G4"], ["C4", "E4", "G4"], ["G3", "B3", "D4"], ["G3", "B3", "D4"]],
          "music_action.wav", g)
    # Simulación Omega: 138 BPM, 8 compases, Dm Dm C A (x2), más agresiva
    n, sr = frames_of(os.path.join(OUT, "music_omega.wav"))
    total = int(round(n / sr * SR))
    go = dict(g, hat=0.2, bass=0.6, arp=0.15)
    build(total, 138, bars,
          ["D2", "D2", "D2", "A1", "D2", "D2", "D2", "A1"],
          [["D4", "F4", "A4"], ["D4", "F4", "A4"], ["C4", "E4", "G4"], ["A3", "C#4", "E4"],
           ["D4", "F4", "A4"], ["D4", "F4", "A4"], ["C4", "E4", "G4"], ["A3", "C#4", "E4"]],
          "music_omega_action.wav", go)
