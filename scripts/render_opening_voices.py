#!/usr/bin/env python3
"""Render the opening's spoken lines with Kokoro and write the game WAVs.

Usage:
    .work/voices/venv/bin/python scripts/render_opening_voices.py

The virtualenv is Python 3.12 with kokoro-onnx 0.4.7. Model files stay in
.work/voices/models/ (kokoro-v1.0.onnx and voices-v1.0.bin) and are not committed.
ffmpeg must be on PATH. No environment variables.

Each repair exchange line and the radio order occupy a 4.4 s slot, matching
RADIO_CUE_SECONDS in scenes/charging_bay.gd. Workshop lines stay inside the
gaps already used by the captions. The first-repair review hint is written
beside its test scene. Output is 16-bit mono PCM at 22050 Hz, the rate the
Director's mouth reads.
"""

from __future__ import annotations

import subprocess
import wave
from array import array
from pathlib import Path

import numpy as np
from kokoro_onnx import Kokoro

ROOT = Path(__file__).resolve().parents[1]
AUDIO = ROOT / "apps" / "game" / "assets" / "audio"
MODELS = ROOT / ".work" / "voices" / "models"
SCRATCH = ROOT / ".work" / "voices"
RATE = 22050
SLOT = 4.4
ENGINEER = "am_adam"
DIRECTOR = "am_michael"
ANNOUNCER = "af_nicole"
# Repair exchange, in caption order. Director lines are the radio voice.
REPAIR = (
    ("engineer", "Okay. I'll wait."),
    ("engineer", "Ready?"),
    ("engineer", "There. Let's see what knocked it out."),
    ("director", "Close the log."),
    ("engineer", "You sent this to W.O.L.F?"),
    ("director", "Yes."),
    ("engineer", "Why her?"),
    ("director", "She has the votes to stop my appointment. Delete it."),
)


def resample(samples: np.ndarray, source_rate: int) -> np.ndarray:
    """Linear resample to RATE. Kokoro returns 24 kHz float audio."""
    if source_rate == RATE:
        return samples.astype(np.float32)
    count = int(round(len(samples) * RATE / source_rate))
    source_x = np.linspace(0.0, 1.0, len(samples), endpoint=False)
    target_x = np.linspace(0.0, 1.0, count, endpoint=False)
    return np.interp(target_x, source_x, samples).astype(np.float32)


def bandlimit(samples: np.ndarray) -> np.ndarray:
    """Keep 300–3400 Hz so a receiver stays a receiver. ffmpeg does the filter."""
    raw = SCRATCH / "voice-in.wav"
    filtered = SCRATCH / "voice-out.wav"
    write_pcm(raw, samples)
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", "-i", str(raw),
         "-af", "highpass=f=300,lowpass=f=3400", "-ac", "1", "-ar", str(RATE), str(filtered)],
        check=True)
    with wave.open(str(filtered)) as stream:
        frames = stream.readframes(stream.getnframes())
    return np.frombuffer(frames, dtype="<i2").astype(np.float32) / 32768.0


def shape(samples: np.ndarray) -> np.ndarray:
    """Fade the ends and leave the peak at -3 dBFS. Silence stays silence."""
    fade = int(0.012 * RATE)
    if len(samples) > fade * 2:
        ramp = np.linspace(0.0, 1.0, fade, dtype=np.float32)
        samples = samples.copy()
        samples[:fade] *= ramp
        samples[-fade:] *= ramp[::-1]
    peak = float(np.max(np.abs(samples)))
    if peak < 1e-4:
        raise SystemExit("A line rendered as silence.")
    return samples * (10 ** (-3 / 20) / peak)


def pad(samples: np.ndarray, seconds: float) -> np.ndarray:
    """Place speech at the start of a slot and fill the rest with zeros."""
    count = round(seconds * RATE)
    if len(samples) > count:
        raise SystemExit("A line is %.2fs and its slot is %.2fs." % (len(samples) / RATE, seconds))
    fitted = np.zeros(count, dtype=np.float32)
    fitted[:len(samples)] = samples
    return fitted


def write_pcm(path: Path, samples: np.ndarray) -> None:
    """Write 16-bit mono PCM at RATE. samples are floats in -1..1."""
    pcm = array("h", np.clip(np.rint(samples * 32767.0), -32767, 32767).astype(np.int16))
    if np.little_endian is False:
        pcm.byteswap()
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as stream:
        stream.setparams((1, 2, RATE, len(pcm), "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


def speak(kokoro: Kokoro, text: str, voice: str, limit: float, radio: bool, tail: float) -> tuple[np.ndarray, float]:
    """Render one line inside limit seconds. Raise the speed in 0.1 steps if it will not fit."""
    for speed in (1.0, 1.1, 1.2, 1.3):
        audio, source_rate = kokoro.create(text, voice=voice, speed=speed, lang="en-us")
        samples = resample(np.asarray(audio, dtype=np.float32), source_rate)
        if radio:
            samples = bandlimit(samples)
        samples = shape(samples)
        # tail is quiet time after the line. Director slots need it so his mouth can close.
        if len(samples) / RATE <= limit - tail:
            return samples, speed
    raise SystemExit("%r does not fit in %.2fs." % (text, limit))


def main() -> None:
    """Render the opening dialogue and the review hint to their game WAV paths."""
    kokoro = Kokoro(str(MODELS / "kokoro-v1.0.onnx"), str(MODELS / "voices-v1.0.bin"))
    repair = []
    for speaker, text in REPAIR:
        radio = speaker == "director"
        samples, speed = speak(kokoro, text, DIRECTOR if radio else ENGINEER, SLOT, radio, 0.45)
        repair.append(pad(samples, SLOT))
        print("%s  speed %.1f  %s" % (speaker, speed, text))
    write_pcm(AUDIO / "bay-engineer.wav", np.concatenate(repair))

    order, speed = speak(kokoro, "W.O.L.F. Kill the engineer.", DIRECTOR, SLOT, True, 0.45)
    write_pcm(AUDIO / "bay-radio.wav", pad(order, SLOT))
    print("director  speed %.1f  W.O.L.F. Kill the engineer." % speed)

    check, speed = speak(kokoro, "Are you hurt?", ENGINEER, 2.7, False, 0.08)
    write_pcm(AUDIO / "engineer-check.wav", pad(check, len(check) / RATE + 0.08))
    print("engineer  speed %.1f  Are you hurt?" % speed)

    call, speed = speak(kokoro, "Workshop to control. I need the council chair.", ENGINEER, 2.95, True, 0.08)
    write_pcm(AUDIO / "engineer-radio.wav", pad(call, len(call) / RATE + 0.08))
    print("engineer  speed %.1f  Workshop to control." % speed)

    notice, speed = speak(kokoro, "Facility lockdown.", ANNOUNCER, 2.1, True, 0.08)
    write_pcm(AUDIO / "lockdown.wav", pad(notice, len(notice) / RATE + 0.08))
    print("announcer speed %.1f  Facility lockdown." % speed)

    hint = "Maybe he needs some space."
    space, speed = speak(kokoro, hint, ENGINEER, SLOT, False, 0.08)
    write_pcm(ROOT / "apps" / "game" / "tests" / "repair" / "nate-space.wav", pad(space, len(space) / RATE + 0.08))
    print("engineer  speed %.1f  %s" % (speed, hint))


if __name__ == "__main__":
    main()
