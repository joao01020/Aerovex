import math
import random
import wave
import sys

from array import array
from pathlib import Path

# ==========================================
# CONFIGURATION
# ==========================================

SAMPLE_RATE = 32000
DURATION = 48
BPM = 80

BEAT_DURATION = 60.0 / BPM

TOTAL_SAMPLES = SAMPLE_RATE * DURATION
TOTAL_BEATS = int(DURATION / BEAT_DURATION)

rng = random.Random(2026)

mix = [0.0] * TOTAL_SAMPLES

# Standard guitar tuning: E A D G B E.

TUNING = [40, 45, 50, 55, 59, 64]

CHORDS = {

    "Em":  [0, 2, 2, 0, 0, 0],

    "G6":  [3, 2, 0, 0, 0, 0],

    "G":   [3, 2, 0, 0, 0, 3],

    "Em7": [0, 2, 0, 0, 0, 0]

}

PROGRESSION = [
    "Em",
    "G6",
    "G",
    "Em7",
    "Em",
    "G6",
    "G",
    "Em7"
]

PROGRESSION = PROGRESSION * 2

events = [[] for _ in range(6)]


def frequency(midi):

    return 440.0 * (
        2.0 ** ((midi - 69) / 12.0)
    )


# ==========================================
# MATCH DANIEL'S STRUMMING PATTERN
# ==========================================

for beat in range(TOTAL_BEATS):
    if beat < TOTAL_BEATS // 2:

        chord_name = PROGRESSION[beat // 4]

        frets = CHORDS[chord_name]

        accent = (
            1.0 if beat % 4 == 0
            else 0.80
        )

        # Downstroke: bass to treble.

        start = (
            beat + 0.045
        ) * BEAT_DURATION

        for string in range(6):

            time = start + string * 0.027

            note = TUNING[string] + frets[string]

            strength = (
                0.14
                * accent
                * rng.uniform(0.85, 1.10)
            )

            events[string].append((
                time, note, strength
            ))

        # Audible upstrokes on alternating beats.

        # Other upward movements in the
        # animation are silent recovery strokes.

        if beat % 4 in [1, 3]:

            start = (
                beat + 0.53
            ) * BEAT_DURATION

            for order, string in enumerate(
                reversed(range(6))
            ):

                time = start + order * 0.024

                note = TUNING[string] + frets[string]

                strength = (
                    0.085
                    * rng.uniform(0.85, 1.05)
                )

                events[string].append((
                    time, note, strength
                ))


        continue

    # SECOND RHYTHM: alternate bass and syncopated strumming.

    chord_name = PROGRESSION[beat // 4]
    frets = CHORDS[chord_name]

    beat_in_bar = beat % 4

    accent = [1.0, 0.65, 0.90, 0.72][beat_in_bar]

    start = (beat + 0.045) * BEAT_DURATION

    bass_string = 0

    if beat_in_bar == 2:
        bass_string = (
            2 if chord_name in ("G6", "G")
            else 1
        )

    # Downstroke synchronized with the existing animation.

    for string in range(6):

        time = start + string * 0.027

        note = TUNING[string] + frets[string]

        if beat_in_bar in (0, 2):

            if string == bass_string:
                weight = 1.15

            elif string < 3:
                weight = 0.35

            else:
                weight = 0.65

        else:

            weight = (
                0.30 if string < 3
                else 0.95
            )

        strength = (
            0.14
            * accent
            * weight
            * rng.uniform(0.90, 1.08)
        )

        events[string].append((
            time, note, strength
        ))

    # Audible return strokes on different beats.
    # The motion already exists in Daniel's animation.

    if beat_in_bar in (0, 2, 3):

        start = (
            beat + 0.53
        ) * BEAT_DURATION

        for order, string in enumerate(
            reversed(range(6))
        ):

            time = start + order * 0.024

            note = TUNING[string] + frets[string]

            weight = (
                0.90 if string >= 3
                else 0.30
            )

            strength = (
                0.085
                * weight
                * rng.uniform(0.90, 1.08)
            )

            events[string].append((
                time, note, strength
            ))


# ==========================================
# PLUCKED STRING SYNTHESIS
# ==========================================

def render_string(
    start_time,
    midi,
    strength,
    duration,
    string_index
):

    freq = frequency(midi)

    period = max(
        8,
        round(SAMPLE_RATE / freq - 0.5)
    )

    # Noise excitation simulates a plucked string.

    excitation = [
        rng.uniform(-1.0, 1.0)
        for _ in range(period)
    ]

    pluck_position = max(
        1, int(period * 0.22)
    )

    delay = [

        (
            excitation[i]
            - excitation[
                (i + pluck_position) % period
            ]
        ) * 0.5

        for i in range(period)
    ]

    decay_time = (
        0.75 - string_index * 0.035
    )

    decay = math.exp(
        -period / (SAMPLE_RATE * decay_time)
    )

    count = int(
        duration * SAMPLE_RATE
    )

    start = int(
        start_time * SAMPLE_RATE
    )

    attack = int(SAMPLE_RATE * 0.002)

    release = int(SAMPLE_RATE * 0.025)

    cursor = 0

    for i in range(count):

        next_cursor = (
            cursor + 1
        ) % period

        sample = delay[cursor]

        delay[cursor] = (
            decay
            * 0.5
            * (
                delay[cursor]
                + delay[next_cursor]
            )
        )

        cursor = next_cursor

        envelope = min(
            1.0,
            i / max(1, attack),
            (count - i) / max(1, release)
        )

        # Wrap the final string decays into
        # the beginning of the loop.

        index = (
            start + i
        ) % TOTAL_SAMPLES

        mix[index] += (
            sample * strength * envelope
        )


# ==========================================
# RENDER ALL GUITAR STRINGS
# ==========================================

for string, notes in enumerate(events):

    notes.sort()

    for index, event in enumerate(notes):

        start, midi, strength = event

        if index + 1 < len(notes):

            next_time = notes[index + 1][0]

        else:

            next_time = (
                notes[0][0] + DURATION
            )

        duration = min(
            1.9,
            next_time - start + 0.025
        )

        render_string(
            start,
            midi,
            strength,
            duration,
            string
        )

    print("[STRING RENDERED]", string + 1)


# ==========================================
# ACOUSTIC BODY RESONANCE
# ==========================================

def add_resonance(freq, quality, gain):

    omega = (
        2.0 * math.pi * freq / SAMPLE_RATE
    )

    alpha = (
        math.sin(omega) / (2.0 * quality)
    )

    a0 = 1.0 + alpha

    b0 = alpha / a0
    b2 = -alpha / a0

    a1 = -2.0 * math.cos(omega) / a0
    a2 = (1.0 - alpha) / a0

    x1 = x2 = 0.0
    y1 = y2 = 0.0

    # First pass warms the filter state.
    # Second pass produces the circular loop.

    for pass_index in range(2):

        for i in range(TOTAL_SAMPLES):

            x = mix[i]

            y = (
                b0 * x
                + b2 * x2
                - a1 * y1
                - a2 * y2
            )

            x2, x1 = x1, x
            y2, y1 = y1, y

            if pass_index == 1:

                mix[i] += y * gain


add_resonance(105.0, 2.0, 0.22)
add_resonance(220.0, 2.5, 0.15)
add_resonance(420.0, 2.0, 0.08)

# ==========================================
# NORMALIZATION
# ==========================================

mean = sum(mix) / TOTAL_SAMPLES

peak = max(
    abs(value - mean)
    for value in mix
)

gain = 0.65 / max(peak, 0.000001)

pcm = array("h", (
    int(
        max(-1.0, min(1.0, (v - mean) * gain))
        * 32767
    )
    for v in mix
))

if sys.byteorder != "little":
    pcm.byteswap()

output = Path(
    "assets/audio/npcs/daniel/guitar_rhythm_variations.wav"
)

output.parent.mkdir(
    parents=True,
    exist_ok=True
)

with wave.open(str(output), "wb") as wav:

    wav.setnchannels(1)
    wav.setsampwidth(2)
    wav.setframerate(SAMPLE_RATE)

    wav.writeframes(pcm.tobytes())

print("===================================")
print("DANIEL GUITAR AUDIO GENERATED")
print("===================================")
print("Duration:", DURATION, "seconds")
print("BPM:", BPM)
print("Sample rate:", SAMPLE_RATE)
print("Channels: Mono")
print("Loop samples:", TOTAL_SAMPLES)
print("File:", output)

