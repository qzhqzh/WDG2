"""Generate WDG2's first-party music and sound-effect library.

The renderer intentionally uses only oscillators and deterministic noise.  No
third-party recordings or samples are embedded, which keeps the prototype's
audio easy to redistribute and replace as the production score develops.
"""

from __future__ import annotations

import math
import wave
from pathlib import Path

import numpy as np


SAMPLE_RATE = 32_000
PROJECT_ROOT = Path(__file__).resolve().parents[2]
AUDIO_ROOT = PROJECT_ROOT / "assets" / "audio"
RNG = np.random.default_rng(20_260_823)


def seconds(value: float) -> int:
    return max(1, int(round(value * SAMPLE_RATE)))


def time_axis(duration: float) -> np.ndarray:
    return np.arange(seconds(duration), dtype=np.float64) / SAMPLE_RATE


def smooth_box(values: np.ndarray, width: int) -> np.ndarray:
    width = max(1, min(width, len(values)))
    if width == 1:
        return values.copy()
    left = width // 2
    right = width - 1 - left
    padded = np.pad(values, (left, right), mode="reflect")
    summed = np.cumsum(np.concatenate((np.zeros(1), padded)))
    return (summed[width:] - summed[:-width]) / width


def envelope(length: int, attack: float = 0.01, release: float = 0.08) -> np.ndarray:
    result = np.ones(length, dtype=np.float64)
    attack_samples = min(length, seconds(attack))
    release_samples = min(length, seconds(release))
    if attack_samples > 1:
        result[:attack_samples] = np.sin(np.linspace(0.0, math.pi * 0.5, attack_samples)) ** 2
    if release_samples > 1:
        result[-release_samples:] *= np.cos(np.linspace(0.0, math.pi * 0.5, release_samples)) ** 2
    return result


def pitch_sweep(start_hz: float, end_hz: float, duration: float) -> np.ndarray:
    count = seconds(duration)
    frequencies = np.geomspace(max(start_hz, 1.0), max(end_hz, 1.0), count)
    phase = np.cumsum(frequencies) * (math.tau / SAMPLE_RATE)
    return np.sin(phase)


def pluck(frequency: float, duration: float, brightness: float = 1.0) -> np.ndarray:
    t = time_axis(duration)
    result = np.zeros_like(t)
    harmonic_count = 9
    for harmonic in range(1, harmonic_count + 1):
        strength = (1.0 / harmonic**1.18) * math.exp(-0.12 * harmonic / max(brightness, 0.2))
        decay = np.exp(-t * (1.8 + harmonic * 0.72))
        phase = RNG.uniform(-0.12, 0.12)
        result += strength * decay * np.sin(math.tau * frequency * harmonic * t + phase)
    attack_noise = smooth_box(RNG.normal(0.0, 1.0, len(t)), 5)
    result += attack_noise * np.exp(-t * 65.0) * 0.16 * brightness
    result *= (1.0 - np.exp(-t * 115.0)) * np.exp(-t * 0.42)
    return result


def flute(frequency: float, duration: float, breath: float = 0.08) -> np.ndarray:
    t = time_axis(duration)
    vibrato = 1.0 + 0.0042 * np.sin(math.tau * 5.1 * t) + 0.0015 * np.sin(math.tau * 3.0 * t)
    phase = np.cumsum(frequency * vibrato) * (math.tau / SAMPLE_RATE)
    body = np.sin(phase) + 0.23 * np.sin(phase * 2.0 + 0.25) + 0.08 * np.sin(phase * 3.0)
    air = smooth_box(RNG.normal(0.0, 1.0, len(t)), 11) * breath
    return (body * 0.72 + air) * envelope(len(t), 0.22, 0.35)


def low_drone(frequency: float, duration: float, phase_offset: float = 0.0) -> np.ndarray:
    t = time_axis(duration)
    wobble = 0.08 * np.sin(math.tau * 0.071 * t + phase_offset)
    body = (
        np.sin(math.tau * frequency * t + wobble)
        + 0.31 * np.sin(math.tau * frequency * 2.0 * t + 0.7)
        + 0.13 * np.sin(math.tau * frequency * 3.0 * t + 1.4)
    )
    return body * envelope(len(t), 1.6, 1.6) * 0.48


def frame_drum(duration: float = 0.72, weight: float = 1.0) -> np.ndarray:
    t = time_axis(duration)
    shell = pitch_sweep(118.0 * weight, 48.0, duration)
    overtone = pitch_sweep(235.0, 82.0, duration)
    skin_noise = smooth_box(RNG.normal(0.0, 1.0, len(t)), 13)
    return (
        shell * np.exp(-t * 6.0) * 0.9
        + overtone * np.exp(-t * 13.0) * 0.21
        + skin_noise * np.exp(-t * 19.0) * 0.34
    ) * envelope(len(t), 0.002, 0.08)


def gong(duration: float = 3.2, root: float = 118.0) -> np.ndarray:
    t = time_axis(duration)
    result = np.zeros_like(t)
    ratios = (1.0, 1.51, 2.07, 2.73, 3.91, 5.18)
    for index, ratio in enumerate(ratios):
        result += (
            np.sin(math.tau * root * ratio * t + RNG.uniform(0.0, math.tau))
            * np.exp(-t * (0.72 + index * 0.37))
            / (1.0 + index * 0.42)
        )
    strike = smooth_box(RNG.normal(0.0, 1.0, len(t)), 7) * np.exp(-t * 38.0) * 0.34
    return (result * 0.27 + strike) * envelope(len(t), 0.006, 0.45)


def wood_knock(duration: float = 0.18, pitch: float = 1.0) -> np.ndarray:
    t = time_axis(duration)
    noise = smooth_box(RNG.normal(0.0, 1.0, len(t)), 3)
    resonances = (
        np.sin(math.tau * 430.0 * pitch * t)
        + 0.58 * np.sin(math.tau * 790.0 * pitch * t + 0.4)
        + 0.24 * np.sin(math.tau * 1_360.0 * pitch * t + 1.2)
    )
    return (resonances * 0.42 + noise * 0.22) * np.exp(-t * 30.0) * envelope(len(t), 0.001, 0.025)


def noise_burst(duration: float, smooth: int = 1, decay: float = 9.0) -> np.ndarray:
    t = time_axis(duration)
    noise = RNG.normal(0.0, 1.0, len(t))
    if smooth > 1:
        noise = smooth_box(noise, smooth)
    return noise * np.exp(-t * decay) * envelope(len(t), 0.002, min(0.08, duration * 0.3))


def add_mono(
    target: np.ndarray,
    sound: np.ndarray,
    start: float,
    gain: float = 1.0,
    pan: float = 0.0,
) -> None:
    start_sample = max(0, seconds(start))
    if start_sample >= len(target):
        return
    usable = min(len(sound), len(target) - start_sample)
    if usable <= 0:
        return
    angle = (max(-1.0, min(1.0, pan)) + 1.0) * math.pi * 0.25
    target[start_sample : start_sample + usable, 0] += sound[:usable] * math.cos(angle) * gain
    target[start_sample : start_sample + usable, 1] += sound[:usable] * math.sin(angle) * gain


def add_reverb(stereo: np.ndarray, amount: float = 0.18) -> np.ndarray:
    dry = stereo.copy()
    wet = stereo.copy()
    for delay_seconds, gain in ((0.071, 0.26), (0.127, 0.19), (0.211, 0.13), (0.331, 0.08)):
        delay = seconds(delay_seconds)
        wet[delay:, 0] += dry[:-delay, 1] * gain * amount
        wet[delay:, 1] += dry[:-delay, 0] * gain * amount
    return wet


def finish_audio(values: np.ndarray, peak: float = 0.88, edge_fade: float = 0.012) -> np.ndarray:
    values = np.nan_to_num(values)
    values = np.tanh(values * 0.92)
    if edge_fade > 0.0:
        fade = min(seconds(edge_fade), len(values) // 2)
        if fade > 1:
            shape = np.sin(np.linspace(0.0, math.pi * 0.5, fade)) ** 2
            values[:fade] *= shape[:, None] if values.ndim == 2 else shape
            values[-fade:] *= shape[::-1, None] if values.ndim == 2 else shape[::-1]
    maximum = float(np.max(np.abs(values)))
    if maximum > 1e-9:
        values = values * (peak / maximum)
    return values


def write_wav(relative_path: str, values: np.ndarray, peak: float = 0.88, edge_fade: float = 0.012) -> None:
    path = AUDIO_ROOT / relative_path
    path.parent.mkdir(parents=True, exist_ok=True)
    processed = finish_audio(values, peak=peak, edge_fade=edge_fade)
    if processed.ndim == 1:
        channels = 1
    else:
        channels = processed.shape[1]
    pcm = np.clip(processed * 32_767.0, -32_768.0, 32_767.0).astype("<i2")
    with wave.open(str(path), "wb") as output:
        output.setnchannels(channels)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(pcm.tobytes())
    print(f"wrote {relative_path:<42} {len(processed) / SAMPLE_RATE:6.2f}s")


def build_menu_music() -> np.ndarray:
    tempo = 72.0
    beat = 60.0 / tempo
    bars = 16
    duration = bars * 4.0 * beat
    track = np.zeros((seconds(duration), 2), dtype=np.float64)

    # A low, almost archaeological bed: first fire, wind, and distant bronze.
    add_mono(track, low_drone(73.42, duration), 0.0, 0.34, -0.24)
    add_mono(track, low_drone(110.0, duration, 1.2), 0.0, 0.20, 0.28)
    long_noise = RNG.normal(0.0, 1.0, len(track))
    wind = smooth_box(long_noise, 420) * (0.55 + 0.45 * np.sin(math.tau * np.arange(len(track)) / SAMPLE_RATE / 8.0))
    add_mono(track, wind, 0.0, 0.055, 0.0)

    scale = [146.83, 164.81, 185.00, 220.00, 246.94, 293.66, 329.63, 370.00]
    patterns = (
        (0, 3, 4, 2, 1),
        (0, 2, 3, 5, 4),
        (1, 4, 3, 2, 0),
        (0, 3, 5, 4, 2),
    )
    beat_offsets = (0.0, 1.25, 2.0, 2.75, 3.5)
    for bar in range(bars):
        pattern = patterns[bar % len(patterns)]
        for note_index, beat_offset in zip(pattern, beat_offsets):
            note = scale[note_index]
            add_mono(
                track,
                pluck(note, beat * 1.65, 0.82),
                (bar * 4.0 + beat_offset) * beat,
                0.20 if beat_offset else 0.27,
                -0.42 + 0.14 * (note_index % 3),
            )

    phrase_specs = (
        (2.0, ((293.66, 1.65), (329.63, 0.8), (370.0, 2.1))),
        (6.0, ((246.94, 1.4), (293.66, 1.0), (329.63, 2.0))),
        (10.0, ((370.0, 1.1), (329.63, 1.0), (293.66, 2.2))),
        (14.0, ((246.94, 0.9), (293.66, 0.9), (220.0, 1.6))),
    )
    for bar, phrase in phrase_specs:
        cursor = bar * 4.0 * beat
        for frequency, length_beats in phrase:
            add_mono(track, flute(frequency, length_beats * beat), cursor, 0.13, 0.32)
            cursor += length_beats * beat

    for bar in (0, 8):
        add_mono(track, gong(4.4, 105.0 if bar == 0 else 118.0), bar * 4.0 * beat, 0.16, -0.1)
    for bar in (4, 12):
        add_mono(track, frame_drum(1.1, 0.82), bar * 4.0 * beat, 0.15, -0.28)

    return add_reverb(track, 0.72)


def build_battle_music() -> np.ndarray:
    tempo = 112.0
    beat = 60.0 / tempo
    bars = 16
    duration = bars * 4.0 * beat
    track = np.zeros((seconds(duration), 2), dtype=np.float64)

    add_mono(track, low_drone(73.42, duration), 0.0, 0.25, -0.2)
    add_mono(track, low_drone(110.0, duration, 0.8), 0.0, 0.13, 0.22)

    patterns = (
        (146.83, 220.0, 185.0, 246.94, 220.0, 185.0, 164.81, 220.0),
        (146.83, 246.94, 220.0, 293.66, 246.94, 220.0, 185.0, 246.94),
        (164.81, 246.94, 220.0, 293.66, 246.94, 220.0, 185.0, 220.0),
        (146.83, 220.0, 246.94, 293.66, 329.63, 293.66, 246.94, 220.0),
    )
    for bar in range(bars):
        pattern = patterns[bar % 4]
        energy = 0.17 + 0.035 * (bar // 4)
        for step, frequency in enumerate(pattern):
            start = (bar * 4.0 + step * 0.5) * beat
            add_mono(track, pluck(frequency, beat * 0.82, 1.25), start, energy, -0.36 + 0.10 * (step % 3))

        for pulse in range(4):
            start = (bar * 4.0 + pulse) * beat
            strong = pulse in (0, 2)
            add_mono(track, frame_drum(0.62, 1.04 if strong else 0.86), start, 0.33 if strong else 0.19, 0.22 if pulse % 2 else -0.18)
            if pulse in (1, 3):
                shaker = noise_burst(0.18, smooth=2, decay=24.0)
                shaker -= smooth_box(shaker, 21)
                add_mono(track, shaker, start + beat * 0.5, 0.075, 0.48)

        if bar % 4 == 3:
            for substep in range(4):
                add_mono(track, frame_drum(0.32, 0.76), (bar * 4.0 + 3.0 + substep * 0.25) * beat, 0.12 + substep * 0.025, -0.25)

    for bar, notes in ((4, (293.66, 329.63, 370.0)), (8, (370.0, 440.0, 370.0)), (12, (329.63, 370.0, 493.88))):
        cursor = bar * 4.0 * beat
        for frequency in notes:
            add_mono(track, flute(frequency, beat * 1.1, 0.045), cursor, 0.105, 0.34)
            cursor += beat * 1.25

    add_mono(track, gong(3.0, 92.0), 0.0, 0.12, 0.0)
    return add_reverb(track, 0.42)


def build_ambience() -> np.ndarray:
    duration = 16.0
    count = seconds(duration)
    t = np.arange(count) / SAMPLE_RATE
    stereo = np.zeros((count, 2), dtype=np.float64)
    for channel, phase in ((0, 0.0), (1, 2.1)):
        raw = RNG.normal(0.0, 1.0, count)
        wind = smooth_box(raw, 510) * (0.72 + 0.24 * np.sin(math.tau * 0.11 * t + phase))
        fire = raw - smooth_box(raw, 35)
        crackle_mask = (RNG.random(count) > 0.9991).astype(np.float64)
        crackle = smooth_box(crackle_mask, 4) * 7.5
        stereo[:, channel] = wind * 0.78 + fire * 0.022 + crackle
    return stereo


def combine(duration: float, events: list[tuple[float, np.ndarray, float, float]]) -> np.ndarray:
    track = np.zeros((seconds(duration), 2), dtype=np.float64)
    for start, sound, gain, pan in events:
        add_mono(track, sound, start, gain, pan)
    return add_reverb(track, 0.28)


def make_sfx() -> dict[str, np.ndarray]:
    assets: dict[str, np.ndarray] = {}

    assets["ui_hover.wav"] = combine(0.10, [(0.0, wood_knock(0.09, 1.85), 0.55, 0.0)])
    assets["ui_confirm.wav"] = combine(0.32, [
        (0.0, pluck(587.33, 0.28, 1.2), 0.44, -0.16),
        (0.075, pluck(880.0, 0.24, 1.1), 0.34, 0.18),
    ])
    assets["ui_back.wav"] = combine(0.25, [(0.0, pitch_sweep(420.0, 215.0, 0.22) * envelope(seconds(0.22), 0.004, 0.12), 0.35, 0.0)])
    assets["ui_error.wav"] = combine(0.34, [
        (0.0, wood_knock(0.18, 0.72), 0.48, -0.1),
        (0.11, wood_knock(0.18, 0.62), 0.42, 0.1),
    ])
    paper = noise_burst(0.72, smooth=9, decay=2.8)
    paper -= smooth_box(paper, 80)
    assets["choice_reveal.wav"] = combine(1.25, [
        (0.0, paper, 0.25, -0.28),
        (0.18, pluck(440.0, 0.75, 0.85), 0.28, -0.2),
        (0.34, pluck(554.37, 0.72, 0.8), 0.26, 0.0),
        (0.50, pluck(659.25, 0.70, 0.75), 0.24, 0.2),
    ])
    assets["choice_select.wav"] = combine(1.35, [
        (0.0, gong(1.3, 176.0), 0.25, 0.0),
        (0.04, pluck(659.25, 0.82, 1.0), 0.32, -0.14),
        (0.14, pluck(880.0, 0.74, 0.9), 0.27, 0.18),
    ])

    assets["wave_start.wav"] = combine(2.05, [
        (0.0, frame_drum(0.9, 1.12), 0.72, -0.18),
        (0.42, frame_drum(0.9, 1.05), 0.66, 0.18),
        (0.84, frame_drum(1.05, 1.22), 0.80, 0.0),
        (0.72, flute(196.0, 1.15, 0.035), 0.18, 0.32),
    ])
    assets["wave_complete.wav"] = combine(1.8, [
        (0.0, pluck(293.66, 1.0, 0.9), 0.31, -0.22),
        (0.20, pluck(370.0, 1.0, 0.9), 0.31, 0.0),
        (0.42, pluck(493.88, 1.15, 0.85), 0.34, 0.22),
        (0.10, gong(1.7, 146.83), 0.12, 0.0),
    ])

    earth = smooth_box(noise_burst(0.50, smooth=18, decay=7.0), 5)
    assets["build_place.wav"] = combine(0.72, [
        (0.0, frame_drum(0.48, 0.66), 0.33, 0.0),
        (0.04, earth, 0.55, 0.0),
        (0.18, wood_knock(0.22, 0.82), 0.62, -0.18),
        (0.27, wood_knock(0.22, 1.04), 0.54, 0.18),
    ])

    for index, pitch in enumerate((0.78, 0.94, 1.11), 1):
        crack = noise_burst(0.24, smooth=2, decay=15.0)
        assets[f"wood_impact_{index:02d}.wav"] = combine(0.38, [
            (0.0, wood_knock(0.22, pitch), 0.68, 0.0),
            (0.012, crack, 0.23, 0.12 if index % 2 else -0.12),
        ])
    assets["build_destroy.wav"] = combine(1.12, [
        (0.0, noise_burst(0.92, smooth=3, decay=5.2), 0.38, 0.0),
        (0.0, wood_knock(0.34, 0.58), 0.70, -0.2),
        (0.16, wood_knock(0.32, 0.87), 0.54, 0.18),
        (0.33, wood_knock(0.30, 0.71), 0.46, -0.08),
    ])

    for index, pitch in enumerate((0.92, 1.08), 1):
        twang = pitch_sweep(248.0 * pitch, 82.0 * pitch, 0.26) * envelope(seconds(0.26), 0.002, 0.16)
        hiss = noise_burst(0.22, smooth=2, decay=16.0)
        hiss -= smooth_box(hiss, 26)
        assets[f"arrow_release_{index:02d}.wav"] = combine(0.34, [(0.0, twang, 0.46, -0.08), (0.015, hiss, 0.19, 0.18)])
    for index, pitch in enumerate((0.88, 1.0, 1.14), 1):
        assets[f"arrow_impact_{index:02d}.wav"] = combine(0.31, [
            (0.0, wood_knock(0.18, 1.55 * pitch), 0.49, 0.0),
            (0.005, noise_burst(0.16, smooth=2, decay=22.0), 0.18, 0.0),
        ])

    for index, pitch in enumerate((0.88, 1.04), 1):
        rope = noise_burst(0.34, smooth=12, decay=5.5)
        launch = frame_drum(0.46, 0.72 * pitch)
        assets[f"stone_launch_{index:02d}.wav"] = combine(0.58, [(0.0, rope, 0.24, -0.2), (0.08, launch, 0.48, 0.1)])
    for index, pitch in enumerate((0.76, 0.91, 1.06), 1):
        debris = noise_burst(0.66, smooth=5, decay=7.0)
        assets[f"stone_impact_{index:02d}.wav"] = combine(0.84, [
            (0.0, frame_drum(0.68, pitch), 0.72, 0.0),
            (0.015, debris, 0.46, 0.08),
            (0.12, wood_knock(0.24, 0.52 + index * 0.08), 0.25, -0.18),
        ])

    for index, root in enumerate((105.0, 122.0, 139.0), 1):
        duration = 0.38
        voice = pitch_sweep(root * 1.28, root * 0.86, duration)
        voice += smooth_box(RNG.normal(0.0, 1.0, len(voice)), 8) * 0.28
        voice *= envelope(len(voice), 0.012, 0.20)
        assets[f"enemy_hit_{index:02d}.wav"] = combine(0.46, [(0.0, voice, 0.42, 0.0)])
    for index, root in enumerate((112.0, 96.0, 126.0), 1):
        duration = 0.82
        voice = pitch_sweep(root, root * 0.44, duration)
        voice += pitch_sweep(root * 1.51, root * 0.60, duration) * 0.24
        voice += smooth_box(RNG.normal(0.0, 1.0, len(voice)), 12) * 0.18
        voice *= envelope(len(voice), 0.015, 0.34)
        assets[f"enemy_death_{index:02d}.wav"] = combine(0.96, [(0.0, voice, 0.48, 0.0)])

    assets["core_hit.wav"] = combine(1.18, [
        (0.0, gong(1.1, 82.0), 0.48, 0.0),
        (0.0, frame_drum(0.72, 0.62), 0.42, 0.0),
    ])
    assets["victory.wav"] = combine(3.25, [
        (0.0, gong(3.0, 146.83), 0.18, 0.0),
        (0.06, pluck(293.66, 1.35, 0.8), 0.30, -0.28),
        (0.42, pluck(370.0, 1.35, 0.8), 0.31, -0.08),
        (0.82, pluck(493.88, 1.55, 0.75), 0.34, 0.14),
        (1.22, flute(587.33, 1.72, 0.04), 0.15, 0.30),
    ])
    assets["defeat.wav"] = combine(3.05, [
        (0.0, gong(2.8, 73.42), 0.34, 0.0),
        (0.08, frame_drum(1.1, 0.56), 0.38, -0.1),
        (0.52, pitch_sweep(164.81, 73.42, 1.8) * envelope(seconds(1.8), 0.08, 0.72), 0.18, 0.16),
    ])
    return assets


def main() -> None:
    write_wav("music/history_in_the_river.wav", build_menu_music(), peak=0.82, edge_fade=0.045)
    write_wav("music/first_fire_defense.wav", build_battle_music(), peak=0.86, edge_fade=0.035)
    write_wav("ambience/scroll_wind_and_embers.wav", build_ambience(), peak=0.56, edge_fade=0.045)
    for name, values in make_sfx().items():
        write_wav(f"sfx/{name}", values, peak=0.86, edge_fade=0.008)


if __name__ == "__main__":
    main()
