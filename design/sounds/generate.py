#!/usr/bin/env python3
"""Makes Superset's rest timer sounds.

Run from the repo root (macOS):  python3 design/sounds/generate.py

Clean, short beeps: one pure tone each, at full strength from start to end. Overtones make
a beep buzzy, and a slow fade makes it soft.
"""
import array
import math
import pathlib
import subprocess
import tempfile
import wave

OUT = pathlib.Path("Superset/DesignSystem/Sounds")
RATE = 44_100
LOW, HIGH = 932.33, 1864.66  # B flat, and the one an octave higher
EDGE = 0.004  # seconds to come in and go; any harder would click

# (start in seconds, pitch, length, loudness)
TICKS = [(second, LOW, 0.11, 0.72) for second in (0, 1, 2)]
OVER = [(0, HIGH, 0.14, 0.82)]


def render(notes, length):
    samples = [0.0] * int(length * RATE)
    for start, pitch, held, loudness in notes:
        first = int(start * RATE)
        for i in range(int(held * RATE)):
            t = i / RATE
            edge = min(t / EDGE, (held - t) / EDGE, 1)
            smooth = (1 - math.cos(math.pi * edge)) / 2
            samples[first + i] = loudness * smooth * math.sin(2 * math.pi * pitch * t)
    return samples


def save(name, samples):
    with tempfile.TemporaryDirectory() as folder:
        wav = pathlib.Path(folder) / "sound.wav"
        with wave.open(str(wav), "wb") as file:
            file.setnchannels(1)
            file.setsampwidth(2)
            file.setframerate(RATE)
            file.writeframes(array.array("h", (round(s * 32767) for s in samples)).tobytes())
        # Not compressed: on a pure tone you would hear the noise that adds.
        subprocess.run(["afconvert", "-f", "caff", "-d", "LEI16", wav, OUT / f"{name}.caf"], check=True)


OUT.mkdir(parents=True, exist_ok=True)
# One file for the whole countdown: the seconds between the notes can't drift.
save("rest-countdown", render(TICKS + [(3 + start, *rest) for start, *rest in OVER], 3.3))
save("rest-over", render(OVER, 0.3))
# For alerts that should only buzz: without any sound, iOS doesn't buzz either.
save("silence", [0.0] * (RATE // 4))
print("Made", ", ".join(sorted(file.name for file in OUT.glob("*.caf"))))
