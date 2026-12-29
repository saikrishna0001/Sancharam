"""Builds Sancharam's vehicle sounds as Ogg Vorbis files: engine loops per RPM band (on and
off throttle), engine start, gear shift, rushing air, tyre squeal and scrub, suspension
bottom-out, impacts and horns.

Run with Blender's Python (it ships numpy and audaspace, which writes Ogg):
    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
        --python source_art/audio/build_vehicle_audio.py

Own synthesis from a fixed seed, like the ambience (D-30): no licence risk, and loops repeat
exactly. An engine loop holds a whole number of engine cycles (two crank turns, one firing
per cylinder) and each cycle is a whole number of samples, so pitch and seam line up; the
RPM a loop was made at is printed for the AudioSet (`engine_rpm`). All filtering is done in
the frequency domain over the whole loop (circular), so nothing breaks at the seam. After
writing, each loop is read back and its seam is checked against its own sample-to-sample
steps.
"""

import os

import aud
import numpy as np

RATE = 44100
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SHARED_DIR = os.path.join(ROOT, "shared", "audio", "vehicles")
rng = np.random.default_rng(2707)

# Engines. firing: (crank angle in the 720 deg cycle, level, exhaust bank).
ENGINES = {
    "bike": {
        "dir": os.path.join(ROOT, "vehicles", "bike", "audio"),
        # Parallel twin with a 270 deg crank: uneven gaps (270 / 450 deg), a lumpy beat.
        "firing": [(0.0, 1.0, 0), (270.0, 0.94, 0)],
        "pipes": [0.95],  # m, two-into-one
        "pipe_q": 3.0, "pipe_gain": 1.6,
        "body": [(150.0, 1.4, 0.8)],
        "bands": [1300.0, 2500.0, 4200.0, 6600.0, 9800.0],
        "lowpass": (3400.0, 1100.0),  # Hz on / off throttle
        "pulse_ms": (0.20, 0.45),
        "rasp": (0.35, 0.08),
        "jitter": 0.012, "level_var": 0.10, "off_level": 0.45, "mech": 0.035,
        "start_crank_rpm": 320.0,
    },
    "pickup": {
        "dir": os.path.join(ROOT, "vehicles", "pickup", "audio"),
        # Cross-plane V8, firing order 1-8-4-3-6-5-7-2: each bank fires unevenly (burble).
        "firing": [(0.0, 1.0, 0), (90.0, 0.97, 1), (180.0, 1.02, 1), (270.0, 0.99, 0),
                   (360.0, 1.0, 1), (450.0, 0.96, 0), (540.0, 1.03, 0), (630.0, 0.98, 1)],
        "pipes": [1.7, 1.86],
        "pipe_q": 3.0, "pipe_gain": 1.8,
        "body": [(85.0, 1.3, 1.3)],
        "bands": [850.0, 1600.0, 2700.0, 4000.0, 5800.0],
        "lowpass": (2100.0, 750.0),
        "pulse_ms": (0.30, 0.60),
        "rasp": (0.25, 0.06),
        "jitter": 0.010, "level_var": 0.08, "off_level": 0.45, "mech": 0.025,
        "start_crank_rpm": 220.0,
    },
}
LOOP_SECONDS = 2.0
TARGET_RMS_DB = -20.0


# ---------------------------------------------------------------- helpers

def t_axis(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * RATE)) / RATE


def add_wrapped(buf: np.ndarray, sig: np.ndarray, start: int) -> None:
    """Adds sig into a looping buffer, wrapping what falls past either end."""
    n = len(buf)
    start %= n
    end = start + len(sig)
    if end <= n:
        buf[start:end] += sig
    else:
        cut = n - start
        buf[start:] += sig[:cut]
        add_wrapped(buf, sig[cut:], 0)


def freq_filter(x: np.ndarray, gain) -> np.ndarray:
    """Circular filter: multiplies the spectrum by gain(f)."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    return np.fft.irfft(spec * gain(f), len(x))


def padded_filter(x: np.ndarray, gain) -> np.ndarray:
    """Same filter for a one-shot: padded first so its tail does not wrap to the start."""
    pad = len(x) + RATE // 2
    return freq_filter(np.concatenate([x, np.zeros(pad)]), gain)[:len(x)]


def lowpass(f: np.ndarray, fc: float, order: int = 2) -> np.ndarray:
    return 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def highpass(f: np.ndarray, fc: float, order: int = 2) -> np.ndarray:
    return 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** (2 * order))


def peak(f: np.ndarray, f0: float, q: float, gain: float) -> np.ndarray:
    return 1.0 + gain / (1.0 + ((f - f0) / (f0 / q)) ** 2)


def bandpass(f: np.ndarray, lo: float, hi: float) -> np.ndarray:
    return highpass(f, lo) * lowpass(f, hi)


def shaped_noise(n: int, lo: float, hi: float, slope: float) -> np.ndarray:
    """Periodic noise band-limited to lo..hi with a 1/f^slope tilt; its end joins its start."""
    spec = rng.normal(size=n // 2 + 1) + 1j * rng.normal(size=n // 2 + 1)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    f[0] = 1.0
    out = np.fft.irfft(spec * f ** (-slope / 2.0) * bandpass(f, lo, hi), n)
    return out / (np.max(np.abs(out)) + 1e-9)


def periodic_wave(n: int, cycles: list) -> np.ndarray:
    """Smooth modulation in -1..1 with whole cycles per loop."""
    t = np.arange(n) / n
    out = np.zeros(n)
    for c in cycles:
        out += np.sin(2 * np.pi * c * t + rng.uniform(0, 2 * np.pi))
    return out / len(cycles)


def looped_tone(n: int, freq: float, wobble: np.ndarray, harmonics: list) -> np.ndarray:
    """Tone whose frequency follows freq * (1 + wobble), nudged so its phase closes the loop."""
    inst = freq * (1.0 + wobble)
    total = np.sum(inst) / RATE
    inst *= max(1.0, np.round(total)) / total
    phase = 2 * np.pi * np.cumsum(inst) / RATE
    out = np.zeros(n)
    for k, level in harmonics:
        out += level * np.sin(k * phase)
    return out


def pulse(length: int, frac: float, width_ms: float, rasp: float) -> np.ndarray:
    """One exhaust pulse: a sharp pressure bump plus a burst of combustion noise."""
    t = np.maximum((np.arange(length) - frac) / RATE, 0.0)
    a = width_ms / 1000.0
    out = (t / a) * np.exp(1.0 - t / a)
    if rasp > 0.0:
        out += rasp * rng.normal(size=length) * np.exp(-t / 0.0016) * (t > 0)
    return out


def decay(seconds: float, tau: float) -> np.ndarray:
    return np.exp(-t_axis(seconds) / tau)


def partials(seconds: float, freqs: list, tau: float) -> np.ndarray:
    """Inharmonic ringing (metal): each partial decays faster the higher it is."""
    t = t_axis(seconds)
    out = np.zeros_like(t)
    for i, fr in enumerate(freqs):
        out += np.sin(2 * np.pi * fr * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau / (1 + 0.4 * i))) / (1 + i)
    return out


def clicks(seconds: float, rate_hz: float, lo: float, hi: float, length_s: float = None) -> np.ndarray:
    """Random small impulses (gravel, crunch, debris), band-passed."""
    n = int(seconds * RATE)
    buf = np.zeros(n)
    count = int(rate_hz * (length_s if length_s else seconds))
    span = int((length_s if length_s else seconds) * RATE)
    for _ in range(count):
        buf[rng.integers(0, span)] += rng.exponential(1.0) * rng.choice([-1.0, 1.0])
    return padded_filter(buf, lambda f: bandpass(f, lo, hi))


def fade(x: np.ndarray, attack: float, release: float) -> np.ndarray:
    a = max(1, int(attack * RATE))
    r = max(1, int(release * RATE))
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-r:] *= np.linspace(1, 0, r) ** 2
    return x


def rms_db(x: np.ndarray) -> float:
    return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)


def to_rms(x: np.ndarray, db: float) -> np.ndarray:
    return x * 10 ** ((db - rms_db(x)) / 20)


def normalise(x: np.ndarray, peak_db: float) -> np.ndarray:
    return x * (10 ** (peak_db / 20) / (np.max(np.abs(x)) + 1e-9))


def write_ogg(path: str, data: np.ndarray, kbps: int = 96) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak_db = 20 * np.log10(np.max(np.abs(data)) + 1e-12)
    if peak_db > -0.5:
        raise ValueError("%s would clip (peak %.1f dB)" % (path, peak_db))
    snd = aud.Sound.buffer(np.ascontiguousarray(data.reshape(-1, 1), dtype=np.float32), RATE)
    snd.write(path, rate=RATE, channels=aud.CHANNELS_MONO, container=aud.CONTAINER_OGG,
              codec=aud.CODEC_VORBIS, bitrate=kbps * 1000)


def check_seam(path: str, data: np.ndarray) -> str:
    """Seam checks. The loop itself: the bend (second difference) across its seam is no bigger
    than its biggest bend elsewhere. The Ogg: decoded near the seam, it strays from the exact
    data no more than it does elsewhere (Vorbis does not know the file loops)."""
    bends = np.abs(data - 2 * np.roll(data, 1) + np.roll(data, 2))
    loop_ok = max(bends[0], bends[1]) <= np.max(bends[2:])
    back = aud.Sound(path).data()[:, 0].astype(np.float64)
    if len(back) != len(data):
        return "LENGTH %d/%d" % (len(back), len(data))
    err = np.abs(back - data)
    edge = 256
    seam_err = max(np.max(err[:edge]), np.max(err[-edge:]))
    body_err = float(np.max(err[edge:-edge]))
    ok = loop_ok and seam_err <= body_err
    return "%s (seam bend %s, Ogg error at seam %.4f, elsewhere up to %.4f)" % (
        "ok" if ok else "SEAM", "ok" if loop_ok else "HIGH", seam_err, body_err)


def write_loop(path: str, data: np.ndarray, kbps: int = 96) -> None:
    write_ogg(path, data, kbps)
    crest = 20 * np.log10(np.max(np.abs(data))) - rms_db(data)
    print("  %-40s rms %5.1f crest %4.1f  %s" % (os.path.relpath(path, ROOT), rms_db(data), crest, check_seam(path, data)))


# ---------------------------------------------------------------- engines

def engine_gain(spec: dict, bank: int, on_load: bool):
    fc = spec["lowpass"][0 if on_load else 1]
    pipe_len = spec["pipes"][bank]

    def gain(f: np.ndarray) -> np.ndarray:
        g = highpass(f, 28.0) * lowpass(f, fc, 2)
        f0 = 343.0 / (2.0 * pipe_len)
        for k in range(1, 8):
            g *= peak(f, k * f0, spec["pipe_q"], spec["pipe_gain"] / np.sqrt(k))
        for fr, q, level in spec["body"]:
            g *= peak(f, fr, q, level)
        return g
    return gain


def engine_loop(spec: dict, rpm_target: float, on_load: bool) -> tuple:
    cycle = int(round(120.0 * RATE / rpm_target))
    rpm = 120.0 * RATE / cycle
    cycles = max(2, int(round(LOOP_SECONDS * RATE / cycle)))
    n = cycle * cycles
    banks = [np.zeros(n) for _ in spec["pipes"]]
    length = int(0.010 * RATE)
    gap = cycle / len(spec["firing"])
    width = spec["pulse_ms"][0 if on_load else 1]
    rasp = spec["rasp"][0 if on_load else 1]
    level = 1.0 if on_load else spec["off_level"]
    # Idle is lumpier than high revs (combustion varies more at low speed).
    var = spec["level_var"] * float(np.interp(rpm, [spec["bands"][0], spec["bands"][-1]], [1.6, 0.6]))
    for c in range(cycles):
        for angle, amp, bank in spec["firing"]:
            pos = c * cycle + angle / 720.0 * cycle + 0.5 * gap + rng.normal() * spec["jitter"] * gap
            start = int(np.floor(pos))
            a = level * amp * (1.0 + rng.normal() * var)
            add_wrapped(banks[bank], a * pulse(length, pos - start, width, rasp), start)
    out = np.zeros(n)
    for b in range(len(banks)):
        out += freq_filter(banks[b], engine_gain(spec, b, on_load))
    mech = shaped_noise(n, 1500.0, 7000.0, 0.5)
    out = to_rms(out, TARGET_RMS_DB) + mech * 10 ** (TARGET_RMS_DB / 20) * spec["mech"] * 8.0
    # Gentle saturation rounds off the rare tallest pulses (idle is spiky) so loops share one RMS.
    out = to_rms(out, TARGET_RMS_DB)
    return 0.8 * np.tanh(out / 0.8), rpm


def engine_start(spec: dict) -> np.ndarray:
    """Starter cranking (whine pulsing with compression), then the engine catches and settles."""
    crank_s, catch_s = 0.55, 0.65
    n = int((crank_s + catch_s) * RATE)
    t = np.arange(n) / RATE
    cranking = t < crank_s
    cyl = len(spec["firing"])
    comp_hz = spec["start_crank_rpm"] / 60.0 * cyl / 2.0
    whine_f = 170.0 + 40.0 * np.minimum(t / crank_s, 1.0)
    whine = np.sin(2 * np.pi * np.cumsum(whine_f) / RATE) + 0.4 * np.sin(4 * np.pi * np.cumsum(whine_f) / RATE)
    lump = 0.55 + 0.45 * np.abs(np.sin(np.pi * comp_hz * t))
    out = 0.25 * whine * lump * cranking * np.minimum(t / 0.03, 1.0)
    out += 0.12 * padded_filter(rng.normal(size=n), lambda f: bandpass(f, 300, 2500)) * lump * cranking
    # Firing: rpm rises from cranking to 1.5x idle, then settles to idle.
    idle = spec["bands"][0]
    tc = np.clip((t - crank_s) / catch_s, 0.0, 1.0)
    rpm = np.where(cranking, spec["start_crank_rpm"], idle * (1.0 + 0.5 * np.sin(np.pi * np.minimum(tc * 1.6, 1.0))))
    banks = [np.zeros(n) for _ in spec["pipes"]]
    length = int(0.010 * RATE)
    angle_pos = 0.0  # crank angle in degrees
    fired = set()
    for i in range(int(crank_s * RATE) - int(0.08 * RATE), n):
        angle_pos += rpm[i] / 60.0 * 360.0 / RATE
        cycle_no = int(angle_pos // 720.0)
        within = angle_pos % 720.0
        for k, (angle, amp, bank) in enumerate(spec["firing"]):
            key = (cycle_no, k)
            if within >= angle and key not in fired:
                fired.add(key)
                if i + length < n:
                    banks[bank][i:i + length] += amp * (1.0 + 0.2 * rng.normal()) * pulse(length, 0.0, spec["pulse_ms"][0], spec["rasp"][0])
    eng = np.zeros(n)
    for b in range(len(banks)):
        eng += padded_filter(banks[b], engine_gain(spec, b, True))
    eng = to_rms(eng[int(crank_s * RATE):], TARGET_RMS_DB)
    out[int(crank_s * RATE):] += eng * np.minimum((t[int(crank_s * RATE):] - crank_s) / 0.02, 1.0)
    return fade(out, 0.005, 0.12)


def horn(freqs: list, buzz: float, seconds: float = 1.0) -> np.ndarray:
    """Electric horn: a buzzy tone (integer Hz, so a 1 s loop closes) through a horn resonance."""
    n = int(seconds * RATE)
    out = np.zeros(n)
    for fr in freqs:
        harm = [(k, (1.0 / k) * (buzz if k % 2 == 0 else 1.0)) for k in range(1, 14) if k * fr < 9000]
        out += looped_tone(n, fr, np.zeros(n), harm)
    return freq_filter(out, lambda f: peak(f, 2400.0, 2.0, 2.5) * highpass(f, 250.0) * lowpass(f, 5000.0))


# ---------------------------------------------------------------- shared sounds

def build_shared() -> None:
    print("shared:")
    # Rushing air: pink-ish band noise with slow gusts and low buffeting.
    n = 4 * RATE
    air = shaped_noise(n, 180.0, 6000.0, 1.0) * (0.8 + 0.2 * periodic_wave(n, [1, 2, 3]))
    air += 0.6 * shaped_noise(n, 30.0, 140.0, 0.5) * (0.6 + 0.4 * periodic_wave(n, [3, 5, 8]))
    write_loop(os.path.join(SHARED_DIR, "air_rush_loop.ogg"), normalise(air, -3.0))

    # Tyre squeal: a wavering tone near 900 Hz with harmonics, rough chatter and a noisy edge.
    n = 3 * RATE
    wobble = 0.025 * periodic_wave(n, [2, 5, 11]) + 0.008 * periodic_wave(n, [37, 61, 97])
    sq = looped_tone(n, 880.0, wobble, [(1, 1.0), (2, 0.35), (3, 0.18), (4, 0.06)])
    sq *= 0.75 + 0.25 * periodic_wave(n, [41, 67, 83])
    sq += 0.35 * shaped_noise(n, 900.0, 4500.0, 0.3) * (0.7 + 0.3 * periodic_wave(n, [7, 13]))
    write_loop(os.path.join(SHARED_DIR, "tyre_squeal_loop.ogg"), normalise(sq, -3.0))

    # Scrub on loose ground: gravel and dirt crackle over a soft rumble.
    n = 3 * RATE
    grit = np.zeros(n)
    for _ in range(int(3 * 420)):
        add_wrapped(grit, rng.exponential(1.0) * rng.choice([-1.0, 1.0]) * np.exp(-np.arange(90) / 14.0), int(rng.integers(0, n)))
    grit = freq_filter(grit, lambda f: bandpass(f, 450.0, 4500.0))
    scrub = grit / np.max(np.abs(grit)) + 0.5 * shaped_noise(n, 60.0, 600.0, 1.0)
    write_loop(os.path.join(SHARED_DIR, "tyre_scrub_loop.ogg"), normalise(scrub, -3.0))

    # Gear shift: a soft driveline thump with a short mechanical clack.
    s = 0.25
    t = t_axis(s)
    shift = 0.8 * np.sin(2 * np.pi * 70.0 * t) * decay(s, 0.035)
    shift += 0.35 * partials(s, [1450.0, 2300.0, 3900.0], 0.018)
    shift += 0.25 * padded_filter(rng.normal(size=len(t)), lambda f: bandpass(f, 800, 5000)) * decay(s, 0.004)
    write_ogg(os.path.join(SHARED_DIR, "gear_shift.ogg"), normalise(fade(shift, 0.001, 0.05), -3.0))
    print("  shared/audio/vehicles/gear_shift.ogg")

    # Suspension bottom-out: a dull thud with a metal clunk.
    s = 0.4
    t = t_axis(s)
    bottom = np.sin(2 * np.pi * 55.0 * t * (1.0 - 0.2 * t / s)) * decay(s, 0.06)
    bottom += 0.45 * partials(s, [310.0, 740.0, 1210.0, 1990.0], 0.08)
    bottom += 0.3 * padded_filter(rng.normal(size=len(t)), lambda f: bandpass(f, 200, 3000)) * decay(s, 0.012)
    write_ogg(os.path.join(SHARED_DIR, "bottom_out.ogg"), normalise(fade(bottom, 0.001, 0.08), -3.0))
    print("  shared/audio/vehicles/bottom_out.ogg")

    # Light impact: a knock with a short ring.
    s = 0.6
    t = t_axis(s)
    light = 0.9 * np.sin(2 * np.pi * 95.0 * t) * decay(s, 0.045)
    light += 0.5 * partials(s, [520.0, 1340.0, 2210.0, 3170.0], 0.14)
    light += 0.6 * padded_filter(rng.normal(size=len(t)), lambda f: bandpass(f, 300, 5000)) * decay(s, 0.02)
    write_ogg(os.path.join(SHARED_DIR, "impact_light.ogg"), normalise(fade(light, 0.001, 0.15), -2.0))
    print("  shared/audio/vehicles/impact_light.ogg")

    # Heavy impact: a deep boom, crunching metal, a long ring and falling bits.
    s = 1.3
    t = t_axis(s)
    heavy = np.sin(2 * np.pi * 45.0 * t * (1.0 - 0.25 * np.minimum(t / 0.4, 1.0))) * decay(s, 0.12)
    heavy += 0.7 * clicks(s, 900.0, 400.0, 6000.0, 0.18) * np.minimum(decay(s, 0.09) * 3.0, 1.0)
    heavy += 0.45 * partials(s, [410.0, 980.0, 1630.0, 2470.0, 3390.0], 0.4)
    heavy += 0.25 * clicks(s, 25.0, 2500.0, 8000.0) * (t > 0.25)
    heavy += 0.5 * padded_filter(rng.normal(size=len(t)), lambda f: bandpass(f, 150, 4000)) * decay(s, 0.05)
    write_ogg(os.path.join(SHARED_DIR, "impact_heavy.ogg"), normalise(fade(heavy, 0.001, 0.3), -1.5))
    print("  shared/audio/vehicles/impact_heavy.ogg")


def build_engine(name: str, spec: dict) -> None:
    print("%s:" % name)
    rpms = []
    for i, target in enumerate(spec["bands"]):
        for on_load in (True, False):
            data, rpm = engine_loop(spec, target, on_load)
            tag = "on" if on_load else "off"
            write_loop(os.path.join(spec["dir"], "engine_%s_%d.ogg" % (tag, i)), data)
        rpms.append(rpm)
    start = engine_start(spec)
    write_ogg(os.path.join(spec["dir"], "engine_start.ogg"), normalise(start, -3.0))
    print("  engine_rpm = PackedFloat32Array(%s)" % ", ".join("%.2f" % r for r in rpms))


def main() -> None:
    build_shared()
    for name, spec in ENGINES.items():
        build_engine(name, spec)
    print("horns:")
    write_loop(os.path.join(ENGINES["pickup"]["dir"], "horn_loop.ogg"), normalise(horn([415.0, 520.0], 0.6), -3.0))
    write_loop(os.path.join(ENGINES["bike"]["dir"], "horn_loop.ogg"), normalise(horn([490.0], 0.9), -3.0))


main()
