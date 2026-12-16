#!/usr/bin/env python3
"""Synthesizes the game's sound effects into res://audio/ (original, made from code).

Every Sfx / UiKit.feedback event the game plays that has no file yet gets one here.
kick.wav, achievement.wav and trait_unlock.wav are the owner's own files and are
never touched. Re-run to rebuild; pass names to build only some:

    python3 tools/audio/make_sfx.py                 # all of them
    python3 tools/audio/make_sfx.py good miss       # just these
    python3 tools/audio/make_sfx.py --list

Swap any file for a recorded or bought sound with the same name (.ogg / .wav / .mp3;
Sfx tries .ogg first) whenever a better one exists. Output: 44.1 kHz, 16-bit, mono WAV.
Deterministic (fixed seeds), so a rebuild gives the same bytes.
"""
import os
import sys
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "audio")
SR = 44100
KEEP = {"kick", "achievement", "trait_unlock"}  # owner-supplied, never overwritten


# --- building blocks -------------------------------------------------------------------

def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def env_ad(n: int, attack: float, decay: float, curve: float = 4.0) -> np.ndarray:
    """Attack then exponential-ish decay over n samples (times in seconds)."""
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0.0, 1.0)
    d = np.exp(-curve * np.clip(t - attack, 0.0, None) / max(decay, 1e-4))
    return a * d


def env_adsr(n: int, a: float, d: float, s: float, r: float) -> np.ndarray:
    t = np.arange(n) / SR
    total = n / SR
    e = np.ones(n) * s
    e = np.where(t < a, t / max(a, 1e-4), e)
    e = np.where((t >= a) & (t < a + d), 1.0 - (1.0 - s) * (t - a) / max(d, 1e-4), e)
    rel_start = total - r
    e = np.where(t >= rel_start, e * np.clip((total - t) / max(r, 1e-4), 0.0, 1.0), e)
    return e


def onepole_lp(x: np.ndarray, cutoff) -> np.ndarray:
    """One-pole low-pass; cutoff may be a scalar or a per-sample array (Hz)."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    a = 1.0 - np.exp(-2.0 * np.pi * c / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def biquad_bp(x: np.ndarray, f0: float, q: float) -> np.ndarray:
    """Band-pass (RBJ cookbook, constant 0 dB peak)."""
    w0 = 2 * np.pi * f0 / SR
    alpha = np.sin(w0) / (2 * q)
    b0, b1, b2 = alpha, 0.0, -alpha
    a0, a1, a2 = 1 + alpha, -2 * np.cos(w0), 1 - alpha
    b0, b1, b2, a1, a2 = b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(x)):
        v = b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, x[i], y1, v
        y[i] = v
    return y


def hp(x: np.ndarray, cutoff: float) -> np.ndarray:
    return x - onepole_lp(x, cutoff)


def sine(freq, dur: float, phase: float = 0.0) -> np.ndarray:
    f = np.broadcast_to(np.asarray(freq, dtype=float), (int(dur * SR),))
    return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)


def saw(freq, dur: float, seed: int = 0) -> np.ndarray:
    f = np.broadcast_to(np.asarray(freq, dtype=float), (int(dur * SR),))
    ph = (np.cumsum(f) / SR + rng(seed).random()) % 1.0
    return 2.0 * ph - 1.0


def square(freq, dur: float) -> np.ndarray:
    return np.sign(sine(freq, dur)) * 0.8


def noise(dur: float, seed: int) -> np.ndarray:
    return rng(seed).uniform(-1.0, 1.0, int(dur * SR))


def note(name: str) -> float:
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    semi = names[name[0]] + (1 if "#" in name else -1 if name[1:2] == "b" else 0)
    octave = int(name[-1])
    return 440.0 * 2 ** ((semi + 12 * (octave - 4)) / 12.0)


def mix(length: float, *parts) -> np.ndarray:
    """parts: (start_seconds, signal) pairs summed into one buffer."""
    out = np.zeros(int(length * SR))
    for start, sig in parts:
        i = int(start * SR)
        j = min(len(out), i + len(sig))
        out[i:j] += sig[: j - i]
    return out


def brass(freq: float, dur: float, seed: int, bright: float = 2500.0) -> np.ndarray:
    """A warm, slightly detuned saw stack through a low-pass: a horn-ish chord voice."""
    n = int(dur * SR)
    v = np.zeros(n)
    for k, det in enumerate((-0.004, 0.0, 0.005)):
        v += saw(freq * (1 + det), dur, seed + k)
    e = env_adsr(n, 0.02, 0.15, 0.75, min(0.35, dur * 0.4))
    cut = 600.0 + bright * env_ad(n, 0.03, dur * 0.8, 2.0)
    return onepole_lp(onepole_lp(v / 3.0, cut), cut) * e


def bell(freq: float, dur: float, decay: float = 0.5) -> np.ndarray:
    n = int(dur * SR)
    v = sine(freq, dur) + 0.35 * sine(freq * 2.0, dur) + 0.12 * sine(freq * 3.01, dur)
    return v * env_ad(n, 0.003, decay, 5.0)


def thump(f_start: float, f_end: float, dur: float, decay: float) -> np.ndarray:
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = f_end + (f_start - f_end) * np.exp(-t / 0.03)
    return sine(f, dur) * env_ad(n, 0.003, decay, 5.0)


def crowd(dur: float, seed: int, center: float, spread: float, voices: int = 60) -> np.ndarray:
    """Many voices: each a band of noise with its own swell, summed (a stadium bed)."""
    n = int(dur * SR)
    r = rng(seed)
    out = np.zeros(n)
    base = noise(dur, seed + 1000)
    bed = biquad_bp(base, center, 0.7)
    out += bed * 0.6
    for v in range(voices):
        f = center * (1 + spread * (r.random() - 0.5))
        sig = biquad_bp(noise(dur, seed + v), f, 4.0 + 4.0 * r.random())
        start = r.random() * 0.25
        length = 0.4 + r.random() * (dur - 0.5)
        t = np.arange(n) / SR
        e = np.clip((t - start) / 0.12, 0.0, 1.0) * np.clip((start + length - t) / 0.3, 0.0, 1.0)
        wob = 1.0 + 0.3 * np.sin(2 * np.pi * (3 + 4 * r.random()) * t + r.random() * 6)
        out += sig * e * wob * (0.5 + r.random())
    return out


def finish(x: np.ndarray, peak: float, fade_in: float = 0.002, fade_out: float = 0.02) -> np.ndarray:
    """Remove DC, soft-clip, normalize to `peak`, short fades so nothing clicks."""
    x = x - np.mean(x)
    x = np.tanh(x / (np.max(np.abs(x)) + 1e-9) * 1.4)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n_in, n_out = int(fade_in * SR), int(fade_out * SR)
    if n_in:
        x[:n_in] *= np.linspace(0.0, 1.0, n_in)
    if n_out:
        x[-n_out:] *= np.linspace(1.0, 0.0, n_out)
    return x


# --- the sounds -----------------------------------------------------------------------
# Peaks are set by role: UI ticks are quiet (0.2-0.35), game moments mid (0.45-0.75),
# the big stingers loudest (0.85). kick.wav peaks at 0.55 for reference.

def snd_snap() -> np.ndarray:
    # Center snap: a leather slap and a short whoosh as the ball travels back.
    slap = biquad_bp(noise(0.06, 11), 1800, 1.2) * env_ad(int(0.06 * SR), 0.001, 0.03, 5)
    body = thump(220, 120, 0.12, 0.05) * 0.6
    n = int(0.28 * SR)
    whoosh = biquad_bp(noise(0.28, 12), 900, 0.8) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 0.35
    return finish(mix(0.32, (0.0, slap), (0.0, body), (0.03, whoosh)), 0.55)


def snd_catch() -> np.ndarray:
    # Holder's catch and spot: a soft pat, then the ball touching down.
    pat = onepole_lp(noise(0.05, 21), 2500) * env_ad(int(0.05 * SR), 0.001, 0.02, 5)
    body = thump(260, 150, 0.1, 0.04) * 0.7
    tap = thump(180, 110, 0.08, 0.03) * 0.4
    return finish(mix(0.22, (0.0, pat), (0.0, body), (0.09, tap)), 0.5)


def snd_block() -> np.ndarray:
    # Blocked kick: a hard smack off a hand/body, low and muffled, with a crack.
    crack = biquad_bp(noise(0.04, 31), 2500, 1.0) * env_ad(int(0.04 * SR), 0.0005, 0.015, 5)
    smack = onepole_lp(noise(0.25, 32), 900) * env_ad(int(0.25 * SR), 0.001, 0.08, 5)
    boom = thump(140, 55, 0.4, 0.18) * 1.2
    return finish(mix(0.45, (0.0, crack), (0.0, smack), (0.0, boom)), 0.75)


def snd_net() -> np.ndarray:
    # Warmup net: ball hits the net (dull thud) and the mesh rustles.
    hit = thump(170, 90, 0.2, 0.06)
    n = int(0.45 * SR)
    rustle = biquad_bp(noise(0.45, 41), 3200, 1.5) * env_ad(n, 0.01, 0.2, 4) * 0.5
    sway = onepole_lp(noise(0.45, 42), 600) * env_ad(n, 0.02, 0.25, 4) * 0.4
    return finish(mix(0.5, (0.0, hit), (0.005, rustle), (0.0, sway)), 0.55)


def snd_good() -> np.ndarray:
    # It's good: the crowd erupts, holds, and settles.
    dur = 2.6
    n = int(dur * SR)
    c = crowd(dur, 51, 1100, 1.2)
    t = np.arange(n) / SR
    e = np.clip(t / 0.18, 0, 1) ** 1.5 * np.exp(-np.clip(t - 0.9, 0, None) / 0.9)
    roar = onepole_lp(noise(dur, 52), 500) * 0.8 * e
    return finish(c * e + roar, 0.55, fade_out=0.3)


def snd_miss() -> np.ndarray:
    # No good: the crowd's groan, a falling "aww" over a murmur.
    dur = 2.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    r = rng(61)
    voices = np.zeros(n)
    for v in range(40):
        f0 = 170 + r.random() * 140
        f = f0 * (1.0 - 0.22 * np.clip(t / 1.4, 0, 1))
        vib = 1 + 0.01 * np.sin(2 * np.pi * (5 + r.random() * 2) * t)
        s = saw(f * vib, dur, 100 + v)
        start = r.random() * 0.12
        e = np.clip((t - start) / 0.15, 0, 1) * np.exp(-np.clip(t - 0.5, 0, None) / 0.6)
        voices += s * e * (0.5 + r.random())
    # Vowel-ish formants ("aw": ~700 Hz and ~1100 Hz).
    vowel = biquad_bp(voices, 700, 2.0) + 0.6 * biquad_bp(voices, 1100, 3.0) + 0.3 * onepole_lp(voices, 400)
    murmur = crowd(dur, 62, 600, 0.8, voices=20) * np.exp(-t / 1.0) * 0.5
    return finish(vowel + murmur, 0.5, fade_out=0.3)


def snd_ui_tap() -> np.ndarray:
    # A tight tick for ordinary buttons.
    n = int(0.045 * SR)
    tick = sine(1900, 0.045) * env_ad(n, 0.0008, 0.012, 5)
    click = hp(noise(0.045, 71), 3000) * env_ad(n, 0.0003, 0.004, 5) * 0.4
    return finish(tick + click, 0.32, fade_in=0.0, fade_out=0.005)


def snd_ui_confirm() -> np.ndarray:
    # Primary buttons: a quick rising two-note blip.
    a = bell(note("E6"), 0.09, 0.05)
    b = bell(note("B6"), 0.16, 0.09)
    return finish(mix(0.2, (0.0, a), (0.055, b)), 0.3, fade_out=0.01)


def snd_ui_locked() -> np.ndarray:
    # Locked choice: a short, low double buzz ("can't").
    n = int(0.09 * SR)
    buzz = onepole_lp(onepole_lp(square(150, 0.09), 700), 900) * env_adsr(n, 0.006, 0.02, 0.8, 0.03)
    return finish(mix(0.24, (0.0, buzz), (0.12, buzz)), 0.26, fade_out=0.01)


def snd_ui_transition() -> np.ndarray:
    # Screen change: a soft, short air whoosh.
    dur = 0.32
    n = int(dur * SR)
    cut = np.linspace(500, 3500, n) ** 1.0
    w = onepole_lp(noise(dur, 81), cut) * np.sin(np.linspace(0, np.pi, n)) ** 1.5
    return finish(hp(w, 150), 0.22, fade_out=0.03)


def snd_stat_up() -> np.ndarray:
    # A stat goes up: three quick rising notes.
    notes = ["C6", "E6", "G6"]
    parts = [(i * 0.06, bell(note(nm), 0.25, 0.12)) for i, nm in enumerate(notes)]
    return finish(mix(0.4, *parts), 0.35, fade_out=0.05)


def snd_week_result() -> np.ndarray:
    # Final score card: a drum hit and a broadcast chord stab.
    drum = thump(160, 60, 0.5, 0.2) + onepole_lp(noise(0.5, 91), 1800) * env_ad(int(0.5 * SR), 0.001, 0.06, 5) * 0.5
    chord = sum(brass(note(n), 0.7, 92 + i, 2000) for i, n in enumerate(["D3", "A3", "D4", "F#4"]))
    return finish(mix(0.85, (0.0, drum), (0.0, chord * 0.5)), 0.7, fade_out=0.15)


def snd_result_good() -> np.ndarray:
    # Kick result banner, good: a bright major stinger.
    hit = thump(180, 70, 0.4, 0.12) * 0.8
    chord = sum(brass(note(n), 1.0, 101 + i, 3500) for i, n in enumerate(["C4", "E4", "G4", "C5"]))
    sparkle = mix(1.0, (0.08, bell(note("G6"), 0.5, 0.25) * 0.25), (0.14, bell(note("C7"), 0.6, 0.3) * 0.2))
    return finish(mix(1.1, (0.0, hit), (0.0, chord * 0.45), (0.0, sparkle)), 0.72, fade_out=0.2)


def snd_result_miss() -> np.ndarray:
    # Kick result banner, miss: two falling low notes, minor and dull.
    a = brass(note("E3"), 0.35, 111, 900) + brass(note("G3"), 0.35, 112, 900)
    b = brass(note("C3"), 0.7, 113, 700) + brass(note("Eb3"), 0.7, 114, 700)
    return finish(mix(1.05, (0.0, a * 0.5), (0.28, b * 0.5)), 0.6, fade_out=0.2)


def snd_game_winner() -> np.ndarray:
    # Game winner: drum roll into a big rising fanfare and a held chord.
    roll = np.zeros(int(0.5 * SR))
    for i in range(10):
        s = thump(200, 120, 0.06, 0.03) * (0.3 + 0.07 * i)
        k = int(i * 0.045 * SR)
        roll[k:k + len(s)] += s[: len(roll) - k]
    boom = thump(150, 45, 0.9, 0.35) * 1.4
    run = [(0.5 + i * 0.09, brass(note(n), 0.3, 121 + i, 3000) * 0.5) for i, n in enumerate(["G4", "C5", "E5"])]
    chord = sum(brass(note(n), 1.9, 130 + i, 3800) for i, n in enumerate(["C4", "G4", "C5", "E5", "G5"]))
    sparkle = [(0.8 + i * 0.07, bell(note(n), 0.8, 0.35) * 0.18) for i, n in enumerate(["C7", "E7", "G7", "C8"])]
    return finish(mix(2.9, (0.0, roll), (0.5, boom), *run, (0.78, chord * 0.42), *sparkle), 0.85, fade_out=0.4)


def snd_run_over() -> np.ndarray:
    # Challenge over: the stadium horn.
    dur = 1.3
    n = int(dur * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t)
    horn = np.zeros(n)
    for i, f in enumerate([note("Bb2"), note("F3"), note("Bb3"), note("D4")]):
        horn += saw(f * vib, dur, 141 + i)
    horn = onepole_lp(onepole_lp(horn, 1400), 1600) * env_adsr(n, 0.04, 0.1, 0.85, 0.25)
    return finish(horn, 0.5, fade_out=0.15)


def snd_major_scene() -> np.ndarray:
    # A big career moment opens: a deep boom, a swell and a low held chord.
    dur = 1.8
    n = int(dur * SR)
    boom = thump(90, 38, dur, 0.6) * 1.3
    swell = onepole_lp(noise(dur, 151), 400) * env_ad(n, 0.02, 0.5, 4) * 0.5
    chord = sum(brass(note(x), dur, 152 + i, 1200) for i, x in enumerate(["D2", "A2", "D3", "F3"]))
    return finish(boom + swell + chord * 0.35, 0.75, fade_out=0.4)


SOUNDS = {
    "snap": snd_snap,
    "catch": snd_catch,
    "block": snd_block,
    "net": snd_net,
    "good": snd_good,
    "miss": snd_miss,
    "ui_tap": snd_ui_tap,
    "ui_confirm": snd_ui_confirm,
    "ui_locked": snd_ui_locked,
    "ui_transition": snd_ui_transition,
    "stat_up": snd_stat_up,
    "week_result": snd_week_result,
    "result_good": snd_result_good,
    "result_miss": snd_result_miss,
    "game_winner": snd_game_winner,
    "run_over": snd_run_over,
    "major_scene": snd_major_scene,
}


def write_wav(path: str, x: np.ndarray) -> None:
    pcm = np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main(argv: list) -> int:
    if "--list" in argv:
        print("\n".join(SOUNDS))
        return 0
    names = [a for a in argv if not a.startswith("-")] or list(SOUNDS)
    for name in names:
        if name in KEEP:
            print(f"{name}: owner's file, skipped")
            continue
        if name not in SOUNDS:
            print(f"{name}: unknown (see --list)")
            return 1
        x = SOUNDS[name]()
        path = os.path.join(OUT, name + ".wav")
        write_wav(path, x)
        print(f"audio/{name}.wav  {len(x) / SR:.2f} s  {os.path.getsize(path) // 1024} KB")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
