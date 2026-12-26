"""Builds Sancharam's own ambience and placeholder music as Ogg Vorbis files.

Run with Blender's Python (it ships numpy and audaspace, which writes Ogg):
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
        --python source_art/audio/build_ambience.py

Everything is synthesised offline from a fixed seed, so the output is the same every run.
Loops are made periodic (noise shaped in the frequency domain, modulation with whole
cycles per loop, note tails wrapped to the start), so they repeat without a seam.
The game only plays these samples back (no runtime generators or effects, D-10 / P1-C).
"""

import os

import aud
import numpy as np

RATE = 44100
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AMBIENCE_DIR = os.path.join(ROOT, "world", "atmosphere", "audio")
MUSIC_DIR = os.path.join(ROOT, "shared", "audio", "music")
rng = np.random.default_rng(1707)


# ---------------------------------------------------------------- helpers

def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * RATE)) / RATE


def shaped_noise(n: int, lo: float, hi: float, slope: float) -> np.ndarray:
    """Periodic noise: white noise in the frequency domain, band-limited to lo..hi Hz with a
    1/f^slope tilt and soft band edges. Its end joins its start exactly."""
    spec = rng.normal(size=n // 2 + 1) + 1j * rng.normal(size=n // 2 + 1)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    f[0] = 1.0
    gain = f ** (-slope / 2.0)
    gain *= 1.0 / (1.0 + (lo / f) ** 4)  # high-pass edge
    gain *= 1.0 / (1.0 + (f / hi) ** 4)  # low-pass edge
    out = np.fft.irfft(spec * gain, n)
    return out / (np.max(np.abs(out)) + 1e-9)


def periodic_wave(t: np.ndarray, length: float, cycles: list, seed_phase: bool = True) -> np.ndarray:
    """Sum of sines with whole cycles per loop: smooth, looping modulation in -1..1."""
    out = np.zeros_like(t)
    for c in cycles:
        phase = rng.uniform(0, 2 * np.pi) if seed_phase else 0.0
        out += np.sin(2 * np.pi * c * t / length + phase)
    return out / len(cycles)


def adsr(n: int, attack: float, release: float) -> np.ndarray:
    env = np.ones(n)
    a = max(1, int(attack * RATE))
    r = max(1, int(release * RATE))
    env[:a] = np.linspace(0, 1, a) ** 2
    env[-r:] *= np.linspace(1, 0, r) ** 2
    return env


def add_wrapped(buf: np.ndarray, sig: np.ndarray, start: int) -> None:
    """Adds sig into a looping buffer, wrapping tails past the end to the start."""
    n = buf.shape[-1]
    idx = (start + np.arange(sig.shape[-1])) % n
    np.add.at(buf, (slice(None), idx) if buf.ndim == 2 else idx, sig)


def tail_reverb(x: np.ndarray, seconds: float, level: float) -> np.ndarray:
    """A small baked outdoor tail: convolution with decaying noise (offline only)."""
    n = int(seconds * RATE)
    ir = rng.normal(size=n) * np.exp(-np.linspace(0, 7, n))
    ir[0] = 0.0
    wet = np.convolve(x, ir)
    out = np.zeros(wet.size)
    out[: x.size] += x
    out += wet / (np.max(np.abs(wet)) + 1e-9) * np.max(np.abs(x)) * level
    return out


def normalise(x: np.ndarray, peak_db: float) -> np.ndarray:
    return x / (np.max(np.abs(x)) + 1e-9) * (10 ** (peak_db / 20.0))


def write_ogg(path: str, data: np.ndarray, quality_kbps: int = 112) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if data.ndim == 1:
        data = data[:, None]
    elif data.shape[0] in (1, 2) and data.shape[1] > 2:
        data = data.T
    snd = aud.Sound.buffer(np.ascontiguousarray(data, dtype=np.float32), RATE)
    channels = aud.CHANNELS_STEREO if data.shape[1] == 2 else aud.CHANNELS_MONO
    snd.write(path, rate=RATE, channels=channels, container=aud.CONTAINER_OGG,
              codec=aud.CODEC_VORBIS, bitrate=quality_kbps * 1000)
    print("wrote", os.path.relpath(path, ROOT), "%.1f s" % (data.shape[0] / RATE))


# ---------------------------------------------------------------- wind (day and night bed)

def build_wind() -> None:
    length = 32.0
    t = t_axis(length)
    n = t.size
    chans = []
    common_low = shaped_noise(n, 60, 700, 1.6)
    common_high = shaped_noise(n, 350, 2600, 1.2)
    gust = 0.5 + 0.5 * periodic_wave(t, length, [1, 2, 3, 5])
    gust = np.clip(gust, 0, 1) ** 1.6
    for _ch in range(2):
        low = 0.7 * common_low + 0.3 * shaped_noise(n, 60, 700, 1.6)
        high = 0.6 * common_high + 0.4 * shaped_noise(n, 350, 2600, 1.2)
        sway = 0.5 + 0.5 * periodic_wave(t, length, [4, 7])
        sig = low * (0.45 + 0.55 * gust) + high * (0.08 + 0.42 * gust * sway)
        chans.append(sig)
    write_ogg(os.path.join(AMBIENCE_DIR, "wind_loop.ogg"), normalise(np.array(chans), -6.0), 96)


# ---------------------------------------------------------------- crickets (night)

def build_crickets() -> None:
    length = 12.0
    t = t_axis(length)
    n = t.size
    out = np.zeros((2, n))
    # (carrier Hz, chirps per loop, pulses per chirp, level, pan -1..1)
    voices = [
        (4700, 16, 3, 1.0, -0.5), (4350, 20, 4, 0.8, 0.45), (5050, 15, 3, 0.55, 0.1),
        (4500, 24, 2, 0.4, -0.85), (4850, 18, 3, 0.35, 0.8), (4200, 12, 5, 0.3, -0.2),
    ]
    pulse_len = 0.016
    pulse_gap = 0.034
    for freq, chirps, pulses, level, pan in voices:
        period = length / chirps
        offset = rng.uniform(0, period)
        pn = int(pulse_len * RATE)
        pt = np.arange(pn) / RATE
        pulse = np.sin(2 * np.pi * freq * pt) + 0.15 * np.sin(2 * np.pi * 2 * freq * pt)
        pulse *= np.sin(np.pi * np.arange(pn) / pn) ** 2
        for c in range(chirps):
            amp = level * rng.uniform(0.6, 1.0)
            for p in range(pulses):
                start = int((offset + c * period + p * (pulse_len + pulse_gap)) * RATE)
                left = np.sqrt(0.5 * (1 - pan))
                right = np.sqrt(0.5 * (1 + pan))
                add_wrapped(out, np.array([pulse * amp * left, pulse * amp * right]), start)
    air = shaped_noise(n, 80, 900, 1.8) * 0.05
    out += air
    write_ogg(os.path.join(AMBIENCE_DIR, "crickets_loop.ogg"), normalise(out, -8.0), 96)


# ---------------------------------------------------------------- birds (day one-shots, mono for 3D)

def note(f0: float, f1: float, dur: float, vibrato: float = 0.0, vib_rate: float = 30.0) -> np.ndarray:
    tt = np.arange(int(dur * RATE)) / RATE
    k = tt / dur
    freq = f0 + (f1 - f0) * (k ** 0.7) + vibrato * np.sin(2 * np.pi * vib_rate * tt)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    sig = np.sin(phase) + 0.12 * np.sin(2 * phase)
    env = np.sin(np.pi * k) ** 1.5
    return sig * env


def sequence(parts: list) -> np.ndarray:
    """parts: list of (gap_before_seconds, signal)."""
    total = sum(int(g * RATE) + s.size for g, s in parts)
    out = np.zeros(total)
    pos = 0
    for gap, sig in parts:
        pos += int(gap * RATE)
        out[pos: pos + sig.size] += sig
        pos += sig.size
    return out


def build_birds() -> None:
    calls = []
    # 1: three rising tweets
    calls.append(sequence([(0.0, note(2600, 3900, 0.09)), (0.07, note(2700, 4000, 0.09)),
                           (0.07, note(2800, 4200, 0.11))]))
    # 2: a soft trill
    calls.append(note(3300, 3100, 0.75, vibrato=260, vib_rate=24))
    # 3: two-note whistle, high then low
    calls.append(sequence([(0.0, note(4100, 4000, 0.28)), (0.06, note(3250, 3150, 0.34))]))
    # 4: falling chirps that speed up
    parts = []
    for i in range(6):
        parts.append((0.11 - i * 0.012, note(4300 - i * 60, 2900 - i * 40, 0.06)))
    calls.append(sequence(parts))
    # 5: short warbled song
    parts = []
    for _i in range(7):
        a = rng.uniform(2600, 4300)
        b = a + rng.uniform(-700, 700)
        parts.append((rng.uniform(0.02, 0.07), note(a, b, rng.uniform(0.05, 0.12), vibrato=80, vib_rate=40)))
    calls.append(sequence(parts))
    # 6: single sweet "peep" pair
    calls.append(sequence([(0.0, note(3600, 3800, 0.12)), (0.18, note(3600, 3800, 0.12))]))
    for i, call in enumerate(calls):
        wet = tail_reverb(call, 0.45, 0.25)
        write_ogg(os.path.join(AMBIENCE_DIR, "birds", "bird_%02d.ogg" % (i + 1)), normalise(wet, -3.0), 80)


# ---------------------------------------------------------------- placeholder music (calm, looping)

def midi_hz(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12.0)


def pad_voice(freq: float, dur: float) -> np.ndarray:
    tt = np.arange(int(dur * RATE)) / RATE
    sig = np.zeros_like(tt)
    for detune, amp in ((-0.18, 0.5), (0.0, 0.7), (0.21, 0.5)):
        f = freq * 2 ** (detune / 12.0 / 8.0)
        sig += amp * (np.sin(2 * np.pi * f * tt) + 0.18 * np.sin(4 * np.pi * f * tt))
    return sig * adsr(tt.size, 2.2, 3.0)


def pluck(freq: float, dur: float) -> np.ndarray:
    tt = np.arange(int(dur * RATE)) / RATE
    env = np.exp(-tt * 3.2) * (1 - np.exp(-tt * 400))
    sig = np.sin(2 * np.pi * freq * tt) + 0.35 * np.sin(4 * np.pi * freq * tt) * np.exp(-tt * 6)
    return sig * env


def build_music() -> None:
    bar = 8.0  # seconds per chord
    # D major: Dmaj7, Bm7, Gmaj7, Asus4 then the same with a lighter top line.
    chords = [[50, 57, 61, 64, 66], [47, 54, 57, 62, 66], [43, 50, 54, 59, 62], [45, 52, 57, 62, 64]]
    length = bar * len(chords) * 2
    n = int(length * RATE)
    out = np.zeros((2, n))
    for rep in range(2):
        for ci, chord in enumerate(chords):
            start = int((rep * len(chords) + ci) * bar * RATE)
            for vi, m in enumerate(chord):
                v = pad_voice(midi_hz(m), bar + 3.0) * (0.22 if vi == 0 else 0.13)
                pan = -0.4 + 0.2 * vi
                add_wrapped(out, np.array([v * np.sqrt(0.5 * (1 - pan)), v * np.sqrt(0.5 * (1 + pan))]), start)
            # gentle arpeggio, one note per second, an octave up
            arp = chord[1:] + chord[-2:0:-1]
            for k in range(8):
                if rep == 0 and k % 2 == 1:
                    continue  # sparser first pass
                m = arp[k % len(arp)] + 12
                p = pluck(midi_hz(m), 2.5) * 0.16
                s = start + int(k * 1.0 * RATE)
                pan = rng.uniform(-0.5, 0.5)
                stereo = np.array([p * np.sqrt(0.5 * (1 - pan)), p * np.sqrt(0.5 * (1 + pan))])
                add_wrapped(out, stereo, s)
                # baked echo (offline): two quieter repeats
                add_wrapped(out, stereo[::-1] * 0.35, s + int(0.375 * RATE))
                add_wrapped(out, stereo * 0.15, s + int(0.75 * RATE))
    write_ogg(os.path.join(MUSIC_DIR, "valley_calm_loop.ogg"), normalise(out, -4.0), 128)


if __name__ == "__main__":
    build_wind()
    build_crickets()
    build_birds()
    build_music()
