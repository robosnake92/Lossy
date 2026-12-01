#!/usr/bin/env python3
"""Synthesises every game sound into assets/audio/ as 16-bit mono 44.1 kHz WAVs.

Standard library only. The output is deterministic (fixed seed). Each sound is
scaled to its RMS target in dBFS where the art direction gives one, then checked
against a -1 dBFS peak ceiling. Loops are made seamless by blending their tail
into their first sample.

    python3 tools/gen_audio.py [output_dir]
"""
import math
import os
import random
import struct
import sys
import wave

RATE = 44100
PEAK_CEILING_DB = -1.0
TAU = 2.0 * math.pi


def db_to_amp(db):
    return 10.0 ** (db / 20.0)


def rms_db(samples):
    mean_square = sum(s * s for s in samples) / len(samples)
    return 10.0 * math.log10(mean_square) if mean_square > 0 else -120.0


def peak_db(samples):
    return 20.0 * math.log10(max(abs(s) for s in samples))


def scale_to_rms(samples, target_db):
    gain = db_to_amp(target_db - rms_db(samples))
    return [s * gain for s in samples]


def limit_peak(samples):
    ceiling = db_to_amp(PEAK_CEILING_DB)
    peak = max(abs(s) for s in samples)
    if peak > ceiling:
        return [s * ceiling / peak for s in samples]
    return samples


def seamless(samples, blend=256):
    """Blends the last `blend` samples toward the first so the loop seam is continuous."""
    out = list(samples)
    n = len(out)
    for i in range(blend):
        w = (i + 1) / blend
        out[n - blend + i] = out[n - blend + i] * (1.0 - w) + out[0] * w
    return out


def fade(samples, attack=0.003, release=0.01):
    out = list(samples)
    a = max(1, int(attack * RATE))
    r = max(1, int(release * RATE))
    for i in range(min(a, len(out))):
        out[i] *= i / a
    for i in range(min(r, len(out))):
        out[len(out) - 1 - i] *= i / r
    return out


def sine(freq, n, phase=0.0):
    return [math.sin(TAU * freq * i / RATE + phase) for i in range(n)]


def square(freq, n):
    return [1.0 if math.sin(TAU * freq * i / RATE) >= 0 else -1.0 for i in range(n)]


def saw(freq, n):
    return [2.0 * ((freq * i / RATE) % 1.0) - 1.0 for i in range(n)]


def smooth_noise(rng, n, cutoff_hz):
    """One-pole low-passed white noise."""
    alpha = 1.0 - math.exp(-TAU * cutoff_hz / RATE)
    state = 0.0
    out = []
    for _ in range(n):
        state += alpha * (rng.uniform(-1.0, 1.0) - state)
        out.append(state)
    return out


def hum():
    n = RATE * 4
    out = []
    for i in range(n):
        t = i / RATE
        wobble = 1.0 + 0.15 * math.sin(TAU * 0.5 * t)
        v = math.sin(TAU * 50 * t) + 0.5 * math.sin(TAU * 100 * t) + 0.25 * math.sin(TAU * 150 * t)
        out.append(v * wobble)
    return seamless(scale_to_rms(out, -24.0), 64)


def seen_tick():
    n = int(0.030 * RATE)
    return fade(scale_to_rms(square(1200, n), -14.0), 0.001, 0.004)


def glitch():
    rng = random.Random(7)
    n = int(0.180 * RATE)
    out = []
    held = 0.0
    hold_for = 0
    rate = 3000
    for i in range(n):
        if hold_for <= 0:
            held = rng.uniform(-1.0, 1.0)
            rate = rng.choice((2000, 3000, 4000))
            hold_for = RATE // rate
        hold_for -= 1
        burst = 1.0 if (i // int(0.030 * RATE)) % 2 == 0 else 0.35
        out.append(held * burst)
    return fade(scale_to_rms(out, -12.0), 0.002, 0.01)


def alarm_fail():
    n = int(1.2 * RATE)
    out = []
    for i in range(n):
        freq = 660 if (i // int(0.15 * RATE)) % 2 == 0 else 880
        out.append(math.sin(TAU * freq * i / RATE))
    return fade(scale_to_rms(out, -10.0), 0.005, 0.05)


def caught():
    n = int(0.6 * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        freq = 400.0 + (120.0 - 400.0) * i / n
        phase += TAU * freq / RATE
        out.append(math.sin(phase) + 0.3 * math.sin(2 * phase))
    return fade(scale_to_rms(out, -12.0), 0.005, 0.08)


def sabotage_loop():
    rng = random.Random(11)
    n = RATE
    buzz = saw(120, n)
    hiss = smooth_noise(rng, n, 1500)
    out = []
    for i in range(n):
        out.append(buzz[i] * 0.6 + hiss[i] * (0.4 + 0.6 * i / n))
    return seamless(scale_to_rms(out, -16.0), 512)


def sabotage_done():
    n = int(0.3 * RATE)
    out = []
    phase = 0.0
    for i in range(n):
        freq = 900.0 - 600.0 * i / n
        phase += TAU * freq / RATE
        out.append(math.sin(phase))
    return fade(scale_to_rms(out, -12.0), 0.003, 0.06)


def tone_sequence(freqs, seconds_each, rms):
    out = []
    for f in freqs:
        out.extend(fade(sine(f, int(seconds_each * RATE)), 0.004, 0.02))
    return scale_to_rms(out, rms)


def hide():
    return tone_sequence([220, 165], 0.06, -14.0)


def clear():
    return fade(tone_sequence([392, 494, 587, 784], 0.1, -12.0), 0.004, 0.05)


def ui_move():
    return tone_sequence([660], 0.04, -18.0)


def ui_select():
    return tone_sequence([440, 660], 0.05, -14.0)


def drone():
    rng = random.Random(23)
    n = RATE * 16
    wash = smooth_noise(rng, n, 120)
    out = []
    for i in range(n):
        t = i / RATE
        v = math.sin(TAU * 55 * t) + 0.8 * math.sin(TAU * 55.25 * t) + 0.6 * math.sin(TAU * 82.5 * t)
        v += 0.5 * wash[i] * (0.6 + 0.4 * math.sin(TAU * t / 16.0))
        out.append(v)
    return seamless(scale_to_rms(out, -22.0), 2048)


SOUNDS = {
    "sfx_hum": hum,
    "sfx_seen_tick": seen_tick,
    "sfx_glitch": glitch,
    "sfx_alarm_fail": alarm_fail,
    "sfx_caught": caught,
    "sfx_sabotage_loop": sabotage_loop,
    "sfx_sabotage_done": sabotage_done,
    "sfx_hide": hide,
    "sfx_clear": clear,
    "sfx_ui_move": ui_move,
    "sfx_ui_select": ui_select,
    "mus_drone": drone,
}


def write_wav(path, samples):
    samples = limit_peak(samples)
    frames = b"".join(struct.pack("<h", max(-32768, min(32767, int(round(s * 32767))))) for s in samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(frames)


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
    os.makedirs(out_dir, exist_ok=True)
    for name, build in SOUNDS.items():
        samples = build()
        write_wav(os.path.join(out_dir, name + ".wav"), samples)
        print("%-20s %6.2fs  rms %6.1f dBFS  peak %6.1f dBFS" % (name, len(samples) / RATE, rms_db(samples), peak_db(samples)))


if __name__ == "__main__":
    main()
