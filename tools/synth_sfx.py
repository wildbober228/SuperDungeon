"""Синтез звуков-заглушек боя (пока нет настоящих сэмплов). Нужен numpy — есть в Python из Blender:
  /home/wildbober/.local/share/Steam/steamapps/common/Blender/5.3/python/bin/python3.13 -I tools/synth_sfx.py
Пишет WAV (44.1 кГц, моно, 16 бит) в assets/sounds/synth/. Каждый звук — несколько вариантов.
"""
import os
import wave

import numpy as np

SR = 44100
OUT = "/home/wildbober/ForDanikProd/assets/sounds/synth"
rng = np.random.default_rng(7)


def t_axis(seconds):
    return np.arange(int(SR * seconds)) / SR


def noise(seconds):
    return rng.uniform(-1, 1, int(SR * seconds))


def one_pole_lowpass(x, cutoff):
    """cutoff — число или массив той же длины (Гц)."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    prev = 0.0
    for i in range(len(x)):
        prev = (1 - a[i]) * x[i] + a[i] * prev
        y[i] = prev
    return y


def bandpass(x, center, q):
    """Резонатор (biquad band-pass), center — число или массив."""
    center = np.broadcast_to(np.asarray(center, dtype=float), x.shape)
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(x)):
        w = 2 * np.pi * center[i] / SR
        alpha = np.sin(w) / (2 * q)
        b0, b2 = alpha, -alpha
        a0, a1, a2 = 1 + alpha, -2 * np.cos(w), 1 - alpha
        out = (b0 * x[i] + b2 * x2 - a1 * y1 - a2 * y2) / a0
        x2, x1 = x1, x[i]
        y2, y1 = y1, out
        y[i] = out
    return y


def env(t, attack, decay_time, curve=4.0):
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    d = np.exp(-curve * np.clip(t - attack, 0, None) / decay_time)
    return a * d


def save(name, x, gain=0.9):
    x = x / (np.max(np.abs(x)) + 1e-9) * gain
    fade = min(len(x), int(SR * 0.01))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("saved", name, f"{len(x) / SR:.2f}s")


def swing(i):
    d = 0.42
    t = t_axis(d)
    center = 500 + 1600 * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 2 * (0.85 + 0.1 * i)
    x = bandpass(noise(d), center, 1.4)
    x *= np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.6
    return x


def hit_flesh(i):
    d = 0.32
    t = t_axis(d)
    thump = np.sin(2 * np.pi * (70 + 12 * i) * t * (1 - 0.4 * t)) * env(t, 0.003, 0.08)
    squelch = one_pole_lowpass(noise(d), 900 + 300 * i) * env(t, 0.002, 0.06) * 2.5
    crack = bandpass(noise(d), 2400, 3) * env(t, 0.001, 0.015) * 0.8
    return thump * 1.3 + squelch + crack


def clang(i, base=430.0, length=0.9):
    t = t_axis(length)
    partials = [1.0, 2.76, 5.40, 8.93, 13.3]
    x = np.zeros_like(t)
    for k, p in enumerate(partials):
        f = base * (1 + 0.04 * i) * p * (1 + rng.uniform(-0.01, 0.01))
        x += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * env(t, 0.001, length / (1 + 0.8 * k)) / (1 + 0.6 * k)
    x += bandpass(noise(length), 3500, 2) * env(t, 0.0005, 0.02) * 1.5
    return x


def guard_break(i):
    d = 1.0
    t = t_axis(d)
    x = clang(i, 300, d) * 1.2
    thud = np.sin(2 * np.pi * 55 * t) * env(t, 0.003, 0.15) * 1.5
    rattle = bandpass(noise(d), 1800, 4) * env(t, 0.01, 0.25) * 0.6
    return x + thud + rattle


def footstep(i):
    d = 0.35
    t = t_axis(d)
    thud = one_pole_lowpass(noise(d), 260 + 40 * i) * env(t, 0.004, 0.05) * 3
    body = np.sin(2 * np.pi * (60 + 6 * i) * t) * env(t, 0.003, 0.05)
    jingle = np.zeros_like(t)
    for f in (2900, 4100, 5300):
        jingle += np.sin(2 * np.pi * f * (1 + 0.03 * i) * t) * env(t - 0.012, 0.001, 0.05)
    return thud + body + jingle * 0.12


def clinch_scrape(i):
    d = 0.22
    t = t_axis(d)
    x = bandpass(noise(d), 1500 + 400 * i, 6) * env(t, 0.01, 0.08)
    x += clang(i, 900, d) * 0.25
    return x


def zombie_voice(i, length, pitch, growl):
    t = t_axis(length)
    vib = 1 + 0.03 * np.sin(2 * np.pi * (5 + i) * t) + 0.05 * one_pole_lowpass(noise(length), 8) * 20
    f0 = pitch * vib * (1 - 0.15 * t / length)
    phase = 2 * np.pi * np.cumsum(f0) / SR
    src = (phase / np.pi % 2 - 1)  # пила: хрип связок
    src += growl * one_pole_lowpass(noise(length), 600) * 3
    # Форманты «оооа»: рот медленно раскрывается.
    open_mouth = np.clip(t / length * 1.5, 0, 1)
    f1 = 380 + 300 * open_mouth
    f2 = 800 + 400 * open_mouth
    x = bandpass(src, f1, 5) + 0.6 * bandpass(src, f2, 6) + 0.25 * bandpass(src, 2600, 8)
    amp = np.sin(np.pi * np.clip(t / length, 0, 1)) ** 0.7
    return x * amp


def main():
    os.makedirs(OUT, exist_ok=True)
    for i in range(3):
        save(f"sword_swing_{i + 1}", swing(i), 0.7)
        save(f"sword_hit_flesh_{i + 1}", hit_flesh(i))
        save(f"sword_block_{i + 1}", clang(i, 420 + 25 * i, 0.8))
        save(f"footstep_armor_{i + 1}", footstep(i), 0.6)
        save(f"clinch_scrape_{i + 1}", clinch_scrape(i), 0.5)
        save(f"zombie_groan_{i + 1}", zombie_voice(i, 1.3 + 0.3 * i, 85 + 12 * i, 0.4), 0.8)
        save(f"zombie_attack_{i + 1}", zombie_voice(i + 3, 0.55, 120 + 15 * i, 1.0), 0.9)
    save("sword_parry", clang(5, 700, 1.1), 0.8)
    save("guard_break", guard_break(0))


main()
