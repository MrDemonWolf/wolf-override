#!/usr/bin/env python3
"""Synthesize the opening's original Foley, room beds and studio ident as mono PCM.
Usage: python3 scripts/generate_opening_audio.py. No external packages or environment variables.
The paired hum, short contact and low thud build on the original SfxBank at b4d15656.
"""

from array import array
from math import cos, exp, pi, sin, tau
from pathlib import Path
import random
import sys
import wave

RATE = 22050
AUDIO = Path(__file__).resolve().parents[1] / "apps/game/assets/audio"


def tone(hz, t):
    """Return one sine oscillator at the supplied frequency in Hz and time in seconds."""
    return sin(tau * hz * t)


def decay(t, attack, release):
    """An exponential strike envelope, silent before the contact time."""
    return (1 - exp(-t / attack)) * exp(-t / release) if t > 0 else 0


def noise_band(count, low_hz, high_hz, seed):
    """Deterministic band-limited noise. Running the tail through first closes the loop seam."""
    rng = random.Random(seed)
    white = [rng.uniform(-1, 1) for _ in range(count)]
    low_rate = 1 - exp(-tau * low_hz / RATE)
    high_rate = 1 - exp(-tau * high_hz / RATE)
    low = high = 0.0
    band = []
    for value in white[-RATE // 4:] + white:
        high += high_rate * (value - high)
        low += low_rate * (high - low)
        band.append(high - low)
    return band[-count:]


def write(name, seconds, peak_db, recipe, band, seed, loop=False):
    """Write a 16-bit WAV at the authored peak; one-shot tails reach digital silence."""
    count = round(RATE * seconds)
    air = noise_band(count, *band, seed)
    samples = []
    for i, noise in enumerate(air):
        t = i / RATE
        taper = 1.0 if loop else min(t / 0.0015, 1) * min((count - 1 - i) / (RATE * 0.025), 1)
        samples.append(taper * recipe(t, noise))
    gain = 32767 * 10 ** (peak_db / 20) / max(abs(value) for value in samples)
    pcm = array("h", (round(value * gain) for value in samples))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(AUDIO / (name + ".wav")), "wb") as stream:
        stream.setparams((1, 2, RATE, count, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


def bay(t, n):
    """Recirculation fan with the winding's 110/113 Hz beat; all periods divide six seconds."""
    winding = 0.34 * tone(110, t) + 0.19 * tone(113, t) + 0.09 * tone(220, t)
    return winding + n * (0.95 + 0.12 * tone(2 / 3, t))


def workshop(t, n):
    """Ventilation beyond a closed wall, mostly warm air with a distant bearing."""
    breeze = 0.85 + 0.18 * tone(1 / 6, t) + 0.06 * tone(2 / 3, t)
    return n * breeze + 0.12 * tone(84, t) + 0.045 * tone(168, t)


def cutoff(t, n):
    """Opening the contact gives a sharp switch tick and a dead receiver's short discharge."""
    click = decay(t, 0.001, 0.018) * (n + 0.37 * tone(1120, t))
    spring = decay(t - 0.026, 0.001, 0.038) * (0.35 * tone(420, t) + 0.23 * n)
    return click + spring


def door_drive(t, n):
    """Motor picks up the weight, rail wheels traverse three seams, then a buffer catches it."""
    travel = min(t / 0.90, 1)
    speed = sin(pi * travel)
    phase = tau * 112 * (t + 0.48 * (1 - cos(pi * travel)) / pi)
    # Harmonics follow the same accelerating wheel. They carry its motion on small speakers.
    gears = 0.32 * sin(phase) + 0.31 * sin(3 * phase) + 0.11 * sin(6 * phase)
    wheel = speed * (gears + n * (0.56 + 0.13 * tone(19, t)))
    seams = sum(decay(t - at, 0.002, 0.026) for at in (0.22, 0.47, 0.69))
    rail = seams * (0.20 * tone(623, t) + 0.21 * n)
    pickup = decay(t, 0.002, 0.038) * (0.39 * tone(143, t) + 0.46 * tone(408, t) + n)
    buffer = decay(t - 0.89, 0.003, 0.070) * (0.66 * tone(112, t) + 0.32 * tone(299, t) + 0.4 * n)
    return pickup + wheel + rail + buffer


def boot(t, n):
    """A weighted heel lands first. The rubber sole rolls onto a shorter, brighter toe."""
    heel = decay(t, 0.002, 0.044)
    tread = decay(t - 0.047, 0.006, 0.036)
    return heel * (0.54 * tone(116, t) + 0.48 * tone(386, t) + 0.28 * tone(615, t) + 1.25 * n) + tread * (0.17 * tone(486, t) + 1.55 * n)


def paw(t, n):
    """Two padded toes touch before the quiet load on a metal joint, without a human heel."""
    pad = decay(t, 0.003, 0.035) * (0.45 * tone(215, t) + 0.26 * tone(555, t) + n)
    pin = decay(t - 0.021, 0.0015, 0.023) * (0.32 * tone(1083, t) + 0.22 * n)
    return pad + pin


def clasp(t, n):
    """A dry spring lifts, the keyed collar rasps out, and the retaining finger clicks clear."""
    spring = decay(t, 0.0008, 0.022) * (0.54 * tone(1670, t) + 0.21 * tone(2810, t) + n)
    withdrawal = decay(t - 0.055, 0.028, 0.063) * n * (1 + 0.47 * tone(79, t))
    clear = decay(t - 0.154, 0.001, 0.021) * (0.25 * tone(970, t) + n)
    return spring + 0.97 * withdrawal + 0.49 * clear


def drop(t, n):
    """One hollow connector shell hits steel, bounces on its rim, then tips flat."""
    body = decay(t, 0.0015, 0.082) * (0.45 * tone(207, t) + 0.56 * tone(481, t) + 0.27 * tone(762, t))
    rim = decay(t, 0.001, 0.16) * (0.27 * tone(1131, t) + 0.18 * tone(1864, t))
    bounce = decay(t - 0.098, 0.001, 0.046) + 0.26 * decay(t - 0.169, 0.002, 0.043)
    return body + rim + 0.72 * decay(t, 0.001, 0.019) * n + bounce * (0.19 * tone(712, t) + 0.19 * tone(1437, t) + 0.42 * n)


def drag(t, n):
    """Cable jacket on a painted deck. Slow irregular friction and shallow ribs repeat in 2 s."""
    pressure = 0.55 + 0.21 * tone(1.5, t) + 0.11 * tone(3.5, t) + 0.08 * tone(7, t)
    ribs = max(0.0, sin(tau * 13 * t + 0.75 * tone(1.5, t))) ** 3
    return n * pressure * (0.76 + 0.44 * ribs) + 0.08 * ribs * pressure * tone(603, t)


def settle(t, n):
    """A quiet shift of joint load and pad on the floor, with no musical reward cue."""
    return decay(t, 0.05, 0.072) * (n + 0.28 * tone(152, t)) + 0.5 * decay(t - 0.13, 0.025, 0.067) * n


def ident(t, n):
    """One three-note glass-and-steel signature, rising a fifth and resting on the octave."""
    sound = 0
    for onset, hz, strength in [(0.0, 196, 0.65), (0.24, 294, 0.72), (0.51, 392, 0.84)]:
        age = t - onset
        body = tone(hz, age) + 0.26 * tone(2 * hz, age) + 0.085 * tone(3.01 * hz, age)
        sound += strength * decay(age, 0.018, 0.24) * body
        sound += 0.07 * strength * decay(age - 0.11, 0.02, 0.20) * tone(2 * hz, age - 0.11)
    return sound + 0.1 * decay(t, 0.023, 0.10) * n


def title_theme(t, _noise):
    """Sixteen-second D-minor synth phrase with a sequenced pulse, in seconds."""
    bass = (73.416, 58.270, 87.307, 65.406)[int(t // 4) % 4]
    age = t % 4
    bed = sin(pi * age / 4) ** 2 * (tone(bass, age) + 0.42 * tone(2 * bass, age))
    melody = 0.0
    for onset, hz in ((0.5, 293.665), (2, 349.228), (3, 329.628), (5, 220),
                      (7, 261.626), (8.5, 349.228), (10, 440), (12, 392), (14, 293.665)):
        note = (t - onset) % 16
        melody += decay(note, 0.018, 0.82) * (tone(hz, note) + 0.24 * tone(2.002 * hz, note))
    step = int(t / 0.25)
    pulse_age = t % 0.25
    ratio = (2, 3, 4, 3, 2, 4, 3, 6)[step % 8]
    pulse_hz = bass * ratio
    pulse = decay(pulse_age, 0.014, 0.10) * (
        tone(pulse_hz, pulse_age) + 0.24 * tone(pulse_hz * 2, pulse_age)
    )
    return 0.42 * bed + 0.58 * melody + 0.32 * pulse


if __name__ == "__main__":
    write("title-theme", 16, -17, title_theme, (100, 800), 5012, loop=True)
    write("bay-bed", 6, -27, bay, (60, 1000), 5001, loop=True)
    write("workshop-bed", 6, -33, workshop, (95, 630), 5002, loop=True)
    write("cutoff", 0.24, -12, cutoff, (320, 5200), 5003)
    write("door-drive", 1.17, -13, door_drive, (240, 2300), 5004)
    write("engineer-boot", 0.28, -14.5, boot, (270, 2600), 5005)
    write("lead-clasp", 0.32, -12, clasp, (820, 5600), 5006)
    write("lead-drop", 0.52, -10.5, drop, (440, 4700), 5007)
    write("settle", 0.51, -25, settle, (110, 830), 5008)
    write("wolf-paw", 0.22, -22, paw, (330, 1900), 5010)
    write("cable-drag", 2, -22, drag, (380, 2340), 5011, loop=True)
    write("studio-ident", 1.82, -14, ident, (160, 1380), 5009)
