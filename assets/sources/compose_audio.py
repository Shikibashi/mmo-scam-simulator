"""Synthesize the commissioned-for-game score and interface tones offline."""
from array import array
import math
from pathlib import Path
import random
import subprocess
import sys
import tempfile
import wave

OUT = Path(__file__).resolve().parents[1] / "audio"
RATE = 44100
TAU = math.tau
BAR = 3.0  # quarter-note tempo of 80 BPM, in 4/4


def frequency(midi):
    return 440 * 2**((midi - 69) / 12)


def write_wave(path, frames, channels):
    pcm = array("h", (round(max(-1, min(1, sample)) * 32767) for sample in frames))
    if sys.byteorder != "little":
        pcm.byteswap()
    with wave.open(str(path), "wb") as stream:
        stream.setparams((channels, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


def synth_piece(note, duration, voice, level):
    pitch = frequency(note)
    phase_step = TAU * pitch / RATE
    sine = math.sin
    for frame in range(round(RATE * duration)):
        t = frame / RATE
        phase = frame * phase_step
        if voice == "pad":
            envelope = min(1, t / .45, (duration-t) / .65)
            value = (sine(phase) + .25 * sine(phase * 2.003) + .12 * sine(phase * 3.006))
            value *= .89 + .11 * sine(TAU * (.49 * t))
        elif voice == "relay":
            envelope = min(1, t / .016, (duration-t) / .13) * math.exp(-6.15 * t)
            value = sine(phase) + .20 * sine(phase * 2) + .10 * sine(phase * 5.01)
        elif voice == "pluck":
            envelope = min(1, t / .021, (duration-t) / .10) * math.exp(-2.5 * t)
            value = sine(phase) + .27 * sine(phase * 2.006) + .14 * sine(phase * 3)
        else:
            envelope = min(1, t / .026, (duration-t) / .08)
            vibrato = .032 * sine(TAU * 4.6 * t)
            value = sine(phase+vibrato) + .23 * sine(2 * phase+vibrato)
        yield level * envelope * value


def add_synth(left, right, when, note, duration, voice, level, pan):
    start = round(when * RATE)
    left_level, right_level = 1 - .45 * pan, .55 + .45 * pan
    for frame, sample in enumerate(synth_piece(note, duration, voice, level)):
        index = (start + frame) % len(left)
        left[index] += sample * left_level
        right[index] += sample * right_level


def score():
    bars = [
        ((46, 58, 61, 65, 72), (65, 60, 61)),
        ((46, 58, 61, 65, 72), (60, None, 68)),
        ((42, 54, 58, 61, 65), (65, 63, 61)),
        ((42, 54, 58, 61, 65), (70, None, 65)),
        ((49, 56, 60, 63, 68), (68, 65, 63)),
        ((49, 56, 60, 63, 68), (60, 65, None)),
        ((44, 56, 59, 63, 66), (66, 63, 59)),
        ((44, 56, 59, 63, 66), (63, None, 61)),
        ((46, 58, 61, 65, 72), (72, 68, 65)),
        ((46, 58, 61, 65, 72), (61, None, 60)),
        ((42, 54, 58, 61, 65), (65, 63, 70)),
        ((42, 54, 58, 61, 65), (73, 70, 65)),
        ((47, 54, 58, 61, 66), (66, 61, 58)),
        ((47, 54, 58, 61, 66), (61, 66, None)),
        ((44, 56, 59, 63, 66), (63, 66, 59)),
        ((45, 57, 60, 64, 70), (64, 60, None)),
    ]
    frames = round(len(bars) * BAR * RATE)
    left, right = array("f", [0]) * frames, array("f", [0]) * frames
    rng = random.Random(3704)
    for index, (chord, melody) in enumerate(bars):
        start = index * BAR
        for step, note in enumerate(chord):
            add_synth(left, right, start-.2+step*.08, note, 3.15, "pad", .024, .21+step*.16)
        add_synth(left, right, start+.04, chord[0]-12, .81, "pluck", .081, .48)
        add_synth(left, right, start+1.56, chord[0]-12, .46, "pluck", .045, .54)
        for when, note in zip((.38, 1.16, 2.23), melody):
            if note is None:
                continue
            offset = when + rng.uniform(-.01, .01)
            add_synth(left, right, start+offset, note+12, .64, "pluck", .057, .34)
            add_synth(left, right, start+offset+.19, note+12, .58, "pluck", .016, .76)
        for step in range(8):
            if step % 2 or index % 4 == 3:
                note = chord[1+step%4] + (24 if step > 4 else 12)
                add_synth(left, right, start+step*.375, note, .14, "relay", .016, .25+(.5 if step % 4 else 0))
    for pair in zip(left, right):
        yield from pair


def effect(notes):
    duration = max(offset + length for offset, _, length, _ in notes)
    frames = array("f", [0]) * (int(duration * RATE) + 8)
    for offset, note, length, level in notes:
        start = int(offset * RATE)
        for index, sample in enumerate(synth_piece(note, length, "relay", level)):
            frames[start + index] += sample
    return frames


def main():
    OUT.mkdir(exist_ok=True)
    for name, notes in {
        "click": [(0, 76, .070, .16), (.007, 61, .045, .05)],
        "notice": [(0, 69, .20, .12), (.105, 76, .26, .12)],
        "advance": [(0, 61, .22, .14), (.095, 65, .23, .12), (.18, 72, .28, .13)],
        "crisis": [(0, 51, .29, .11), (.045, 57, .26, .10), (.29, 50, .32, .12)],
    }.items():
        write_wave(OUT / f"{name}.wav", effect(notes), 1)
    with tempfile.TemporaryDirectory() as temp:
        master = Path(temp) / "after_hours.wav"
        write_wave(master, score(), 2)
        subprocess.run(
            ["ffmpeg", "-loglevel", "error", "-y", "-i", str(master), "-c:a", "libvorbis",
             "-q:a", "4", "-metadata", "title=After Hours at the Founding Office", str(OUT / "after_hours.ogg")],
            check=True,
        )


if __name__ == "__main__":
    main()
