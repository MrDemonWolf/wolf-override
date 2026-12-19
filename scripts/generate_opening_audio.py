#!/usr/bin/env python3
"""Synthesize the opening's original score, Foley, room beds and studio ident as mono PCM.
Usage: python3 scripts/generate_opening_audio.py. No external packages or environment variables.
The paired hum, short contact and low thud build on the original SfxBank at b4d15656.
"""

from array import array
from functools import partial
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


def menu_hover(t, n):
    """A light contact for arriving on a menu row, softer than the confirm click."""
    return decay(t, 0.001, 0.016) * (0.22 * tone(1760, t) + 0.35 * n)


def menu_select(t, n):
    """A short switch click for confirming a menu row."""
    tick = decay(t, 0.001, 0.022) * (0.42 * tone(880, t) + 0.18 * tone(1760, t) + 0.4 * n)
    return tick + decay(t - 0.018, 0.001, 0.03) * (0.16 * tone(520, t) + 0.2 * n)


def cutoff(t, n):
    """Opening the contact gives a sharp switch tick and a dead receiver's short discharge."""
    click = decay(t, 0.001, 0.018) * (n + 0.37 * tone(1120, t))
    spring = decay(t - 0.026, 0.001, 0.038) * (0.35 * tone(420, t) + 0.23 * n)
    return click + spring


def door_drive(t, n, *, seconds=0.90, hz=112, seams=(0.22, 0.47, 0.69), seat_at=0.89):
    """Synthesize a motor driven by elapsed seconds, passing each seam and seating at seat_at."""
    travel = min(t / seconds, 1)
    speed = sin(pi * travel)
    phase = tau * hz * (t + 0.48 * (1 - cos(pi * travel)) / pi)
    # Harmonics follow the same accelerating wheel. They carry its motion on small speakers.
    gears = 0.32 * sin(phase) + 0.31 * sin(3 * phase) + 0.11 * sin(6 * phase)
    wheel = speed * (gears + n * (0.56 + 0.13 * tone(19, t)))
    contact = sum(decay(t - at, 0.002, 0.026) for at in seams)
    rail = contact * (0.20 * tone(623 * hz / 112, t) + 0.21 * n)
    pickup = decay(t, 0.002, 0.038) * (0.39 * tone(143, t) + 0.46 * tone(408, t) + n)
    buffer = decay(t - seat_at, 0.003, 0.070) * (0.66 * tone(hz, t) + 0.32 * tone(299 * hz / 112, t) + 0.4 * n)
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


def gate_latch(t, n):
    """A spring releases at zero and the collar clicks clear 0.75 s later, as drawn."""
    spring = decay(t, 0.0015, 0.030) * (0.54 * tone(1550, t) + 0.18 * tone(2640, t) + n)
    stroke = sin(pi * min(t / 0.75, 1)) ** 2
    withdrawal = stroke * n * (0.52 + 0.27 * tone(47, t))
    clear = decay(t - 0.75, 0.002, 0.046) * (0.34 * tone(410, t) + 0.25 * tone(970, t) + n)
    return spring + withdrawal + 0.80 * clear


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
    """Arrange the title motif over overlapping D-minor pads and a restrained pulse."""
    # Four 4 s bars retain the original loop length. Pads overlap the bar lines, including the loop point.
    chords = (
        (73.416, 220.000, 261.626, 349.228),
        (58.270, 174.614, 220.000, 293.665),
        (87.307, 174.614, 261.626, 329.628),
        (65.406, 164.814, 220.000, 293.665),
    )
    bed = 0.0
    for bar, (bass, low, mid, high) in enumerate(chords):
        age = (t - 4 * bar + 0.8) % 16
        if age >= 5.6:
            continue
        shape = sin(pi * age / 5.6) ** 2
        strings = 0.46 * tone(low, age) + 0.32 * tone(mid, age) + 0.24 * tone(high * 1.002, age)
        bed += shape * (tone(bass, age) + 0.30 * tone(2 * bass, age) + strings)

    melody = 0.0
    for onset, hz in ((0.5, 293.665), (2, 349.228), (3, 329.628), (5, 220),
                      (7, 261.626), (8.5, 349.228), (10, 440), (12, 392), (14, 293.665)):
        note = (t - onset) % 16
        echo = (note - 0.36) % 16
        body = decay(note, 0.026, 0.65) * tone(hz, note)
        strike = decay(note, 0.008, 0.19) * (0.30 * tone(2.002 * hz, note) + 0.15 * tone(3.01 * hz, note))
        melody += body + strike + 0.18 * decay(echo, 0.022, 0.57) * tone(hz, echo)

    # Leave a beat of air between short pulses so the motif can lead the menu.
    bar = int(t // 4)
    step = int(t % 4 / 0.5)
    pulse_age = t % 0.5
    bass = chords[bar][0]
    ratios = (2, 0, 3, 4, 2, 0, 3, 0)
    pulse = decay(pulse_age, 0.014, 0.075) * tone(bass * ratios[step], pulse_age)
    return 0.45 * bed + 0.61 * melody + 0.17 * pulse


if __name__ == "__main__":
    # Seeds 5007 and 5011 belonged to the retired tether's lead-drop and cable-drag cues. The
    # other cues keep their seed numbers, so every file below regenerates byte for byte.
    write("title-theme", 16, -17, title_theme, (100, 800), 5012, loop=True)
    write("bay-bed", 6, -27, bay, (60, 1000), 5001, loop=True)
    write("workshop-bed", 6, -33, workshop, (95, 630), 5002, loop=True)
    write("cutoff", 0.24, -12, cutoff, (320, 5200), 5003)
    write("door-drive", 1.17, -13, door_drive, (240, 2300), 5004)
    write("engineer-boot", 0.28, -14.5, boot, (270, 2600), 5005)
    write("lead-clasp", 0.96, -14, gate_latch, (540, 4600), 5006)
    # Match the grille's 2.75 s lift and the workshop's 1.33 s seal. The lower shutter
    # motor stays under the PA, with audible midrange harmonics for phone speakers.
    grille = partial(door_drive, seconds=2.75, hz=106, seams=(0.64, 1.45, 2.15), seat_at=2.75)
    shutter = partial(door_drive, seconds=1.33, hz=82, seams=(0.34, 0.68, 1.04), seat_at=1.33)
    write("gate-drive", 3.02, -17, grille, (210, 2360), 5013)
    write("workshop-shutter", 1.60, -19, shutter, (150, 1850), 5014)
    write("settle", 0.51, -25, settle, (110, 830), 5008)
    write("wolf-paw", 0.22, -22, paw, (330, 1900), 5010)
    write("studio-ident", 1.82, -14, ident, (160, 1380), 5009)
    write("menu-hover", 0.12, -18, menu_hover, (1400, 5200), 5015)
    write("menu-select", 0.14, -12, menu_select, (400, 4200), 5016)
