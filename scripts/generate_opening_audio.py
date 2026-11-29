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
    """Rolling leaf and drive gearing coast into a rubber stop after 0.90 s of travel."""
    travel = min(t / 0.9, 1)
    speed = sin(pi * travel)
    # Integrated sinusoidal speed varies pitch continuously without oscillator phase jumps.
    teeth = tone(122, t + 0.45 * (1 - cos(pi * travel)) / pi)
    wheel = speed * (0.38 * teeth + n * (0.7 + 0.2 * tone(23, t)))
    pickup = decay(t, 0.002, 0.037) * (tone(86, t) + n)
    stop = decay(t - 0.89, 0.003, 0.062) * (0.8 * tone(74, t) + 0.39 * n)
    return pickup + wheel + stop


def boot(t, n):
    """A boot heel loads the steel deck, then its rubber toe scuffs a few milliseconds later."""
    impact = decay(t, 0.0018, 0.043) * (tone(79, t) + 0.48 * tone(166, t) + 1.4 * n)
    sole = decay(t - 0.041, 0.012, 0.032) * n
    return impact + sole


def clasp(t, n):
    """A small catch lifts against its spring; the second contact is lighter."""
    return decay(t, 0.0009, 0.026) * (0.62 * tone(1320, t) + 0.27 * tone(2110, t) + n) + decay(t - 0.028, 0.001, 0.016) * n


def drop(t, n):
    """Two diminishing impacts excite the plug shell and the lower deck mode."""
    body = 0.35 * tone(218, t) + 0.55 * tone(837, t) + 0.21 * tone(1763, t)
    contact = decay(t, 0.001, 0.068) + 0.3 * decay(t - 0.078, 0.001, 0.043)
    return contact * body + n * (decay(t, 0.001, 0.022) + 0.17 * decay(t - 0.13, 0.006, 0.038))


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


if __name__ == "__main__":
    write("bay-bed", 6, -27, bay, (60, 1000), 5001, loop=True)
    write("workshop-bed", 6, -33, workshop, (95, 630), 5002, loop=True)
    write("cutoff", 0.24, -12, cutoff, (320, 5200), 5003)
    write("door-drive", 1.17, -14, door_drive, (120, 1750), 5004)
    write("engineer-boot", 0.28, -16, boot, (120, 1950), 5005)
    write("lead-clasp", 0.19, -13, clasp, (650, 6200), 5006)
    write("lead-drop", 0.39, -14, drop, (370, 5100), 5007)
    write("settle", 0.51, -25, settle, (110, 830), 5008)
    write("studio-ident", 1.82, -12, ident, (160, 1380), 5009)
