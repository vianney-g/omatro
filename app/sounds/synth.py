#!/usr/bin/env python3
"""Writes the synthesized sound effects of app/sounds (the others come from
Kenney's CC0 packs). Run it from anywhere: python3 app/sounds/synth.py"""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
HERE = Path(__file__).parent


def write(name, samples):
    peak = max(1e-9, max(abs(s) for s in samples))
    scale = 0.7 / peak
    with wave.open(str(HERE / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(s * scale * 32767)) for s in samples))


def silence(seconds):
    return [0.0] * int(seconds * RATE)


def tone(freq, seconds, decay=8.0, wave_shape="sine", attack=0.004):
    out = []
    n = int(seconds * RATE)
    for i in range(n):
        t = i / RATE
        phase = 2 * math.pi * freq * t
        if wave_shape == "square":
            v = 1.0 if math.sin(phase) >= 0 else -1.0
        elif wave_shape == "bell":
            v = math.sin(phase) + 0.35 * math.sin(2 * phase) + 0.15 * math.sin(3 * phase)
        else:
            v = math.sin(phase)
        env = min(1.0, t / attack) * math.exp(-decay * t)
        out.append(v * env)
    return out


def sweep(f0, f1, seconds, decay=10.0):
    out, phase = [], 0.0
    n = int(seconds * RATE)
    for i in range(n):
        t = i / RATE
        f = f0 + (f1 - f0) * (i / n)
        phase += 2 * math.pi * f / RATE
        env = min(1.0, t / 0.003) * math.exp(-decay * t)
        out.append((math.sin(phase) + 0.25 * math.sin(2 * phase)) * env)
    return out


def mix(*parts):
    """Each part is (start in seconds, samples)."""
    length = max(int(start * RATE) + len(s) for start, s in parts)
    out = [0.0] * length
    for start, s in parts:
        o = int(start * RATE)
        for i, v in enumerate(s):
            out[o + i] += v
    return out


def note(n):
    """Frequency of a MIDI note."""
    return 440.0 * 2 ** ((n - 69) / 12)


# Chips: a pluck per step, climbing a pentatonic scale.
PENTATONIC = [0, 2, 4, 7, 9]
for k in range(12):
    n = 72 + 12 * (k // 5) + PENTATONIC[k % 5]
    write(f"chips-{k}", tone(note(n), 0.18, decay=22, wave_shape="bell"))

# Mult: a low bloop; ×mult: a punchier rising one.
write("mult", sweep(330, 220, 0.16, decay=16))
write("x-mult", mix((0, sweep(220, 660, 0.22, decay=9)), (0.0, tone(110, 0.22, decay=12))))

# Blind won: the soft two-note chime of a "[  OK  ]".
write("blind-won", mix((0, tone(note(76), 0.5, decay=6, wave_shape="bell")),
                       (0.11, tone(note(83), 0.7, decay=5, wave_shape="bell"))))

# Victory: a boot chime, a chord rolled up.
write("victory", mix(*[(0.09 * i, tone(note(n), 1.8, decay=2.2, wave_shape="bell"))
                       for i, n in enumerate([60, 64, 67, 72, 76])]))

# Game over: the PC speaker's POST error (one long, two short), then the
# crackle of a kernel panic.
random.seed(42)
crackle = [random.uniform(-1, 1) * math.exp(-5 * i / RATE) * 0.35 for i in range(int(0.45 * RATE))]
beep = lambda s: tone(880, s, decay=0.5, wave_shape="square", attack=0.002)
write("game-over", beep(0.42) + silence(0.12) + beep(0.11) + silence(0.09) + beep(0.11)
      + silence(0.1) + crackle)

# A card destroyed: glass cracking, a noise burst over a falling sweep.
random.seed(7)
shards = [random.uniform(-1, 1) * math.exp(-28 * i / RATE) for i in range(int(0.25 * RATE))]
write("card-break", mix((0, shards), (0, sweep(1800, 500, 0.25, decay=14)),
                        (0.03, tone(note(88), 0.2, decay=25, wave_shape="bell"))))

# A card changed or added: a quick rising shimmer.
write("card-change", mix((0, tone(note(79), 0.25, decay=14, wave_shape="bell")),
                         (0.05, tone(note(86), 0.3, decay=12, wave_shape="bell")),
                         (0.1, tone(note(91), 0.35, decay=10, wave_shape="bell"))))

# A hand far beyond the blind, with the screen shaking: a sub-bass boom,
# then the laptop's fan spinning up as it overheats. The bigger quake (3×
# the blind) booms twice, saturated, and the fan screams up to a thermal
# cut-off's clack.


def boom(seconds, f0=95.0, f1=38.0, drive=1.5):
    """A kick whose pitch falls, soft-clipped by `drive` like a speaker
    pushed too far, over a low rumble."""
    out, phase, rumble = [], 0.0, 0.0
    n = int(seconds * RATE)
    for i in range(n):
        t = i / RATE
        f = f1 + (f0 - f1) * math.exp(-t * 18)
        phase += 2 * math.pi * f / RATE
        rumble += 0.02 * (random.uniform(-1, 1) - rumble)  # low-passed noise
        v = math.sin(phase) * math.exp(-t * 5) + 3.0 * rumble * math.exp(-t * 7)
        out.append(math.tanh(drive * v * min(1.0, t / 0.002)))
    return out


def fan(seconds, f0, f1, rise=0.6):
    """Noise through a resonant band-pass whose centre climbs from f0 to f1,
    with the blades' whine an octave over it: swells, then dies away."""
    out, phase = [], 0.0
    low = band = 0.0
    n = int(seconds * RATE)
    for i in range(n):
        x = i / n
        f = f0 * (f1 / f0) ** min(1.0, x / rise)
        k = 2 * math.sin(math.pi * f / RATE)  # state-variable filter
        low += k * band
        band += k * (random.uniform(-1, 1) - low - 0.35 * band)
        phase += 2 * math.pi * 2 * f / RATE
        env = math.sin(math.pi * min(1.0, x / rise) / 2) * (1.0 if x < rise else math.exp(-(x - rise) * 9))
        out.append((band + 0.15 * math.sin(phase)) * env)
    peak = max(abs(v) for v in out)
    return [v / peak for v in out]


def clack():
    """A relay snapping open: a click and a short, dull knock."""
    knock = tone(140, 0.12, decay=40)
    click = [random.uniform(-1, 1) * math.exp(-160 * i / RATE) for i in range(int(0.03 * RATE))]
    return mix((0, click), (0, knock))


random.seed(11)
write("quake-1", mix((0, boom(0.7)), (0.05, [0.5 * v for v in fan(0.85, 300, 1100)])))
random.seed(12)
write("quake-2", mix((0, boom(0.5, drive=3.0)), (0.22, boom(0.9, f0=110, drive=3.5)),
                     (0.08, [0.7 * v for v in fan(1.25, 280, 2600, rise=0.75)]),
                     (1.05, [0.5 * v for v in clack()])))

# The score catches fire: not a campfire but a processor frying. A mains
# buzz, distorted, under the crackle of sparks; the hotter (heat 1 to 3),
# the louder the buzz, the denser the sparks, then the coil whine and, at
# the top, a capacitor popping.


def frying(seconds, heat):
    out = [0.0] * int(seconds * RATE)
    n = len(out)
    # The buzz: 100 Hz and its harmonics, clipped harder as it heats.
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.03) * (1 - i / n) ** 1.5
        wobble = 1 + 0.3 * math.sin(2 * math.pi * 7 * t)
        v = sum(math.sin(2 * math.pi * 100 * h * t) / h for h in (1, 2, 3, 5, 7))
        out[i] = 0.25 * math.tanh((1 + heat) * v) * env * wobble
    # The sparks: short bursts of bright noise, ever more of them.
    t = random.uniform(0.0, 0.03)
    while t < seconds * 0.9:
        length = int(random.uniform(0.002, 0.009) * RATE)
        amp = random.uniform(0.3, 1.0) * (1 - t / seconds) ** 0.5
        o, prev = int(t * RATE), 0.0
        for i in range(min(length, n - o)):
            x = random.uniform(-1, 1)
            out[o + i] += amp * (x - prev) * math.exp(-6 * i / length)  # high-passed
            prev = x
        t += random.expovariate(25 + 35 * heat)
    # The coil whine, high and thin, rising.
    if heat >= 2:
        phase = 0.0
        for i in range(n):
            f = 7000 + 1500 * i / n
            phase += 2 * math.pi * f / RATE
            out[i] += 0.04 * heat * math.sin(phase) * math.sin(math.pi * i / n)
    # A capacitor giving up.
    if heat >= 3:
        pop = mix((0, tone(180, 0.15, decay=30)),
                  (0, [random.uniform(-1, 1) * math.exp(-90 * i / RATE) for i in range(int(0.06 * RATE))]))
        o = int(seconds * 0.72 * RATE)
        for i, v in enumerate(pop[: n - o]):
            out[o + i] += 1.2 * v
    return out


for heat, seconds in ((1, 0.7), (2, 0.95), (3, 1.2)):
    random.seed(20 + heat)
    write(f"fire-{heat}", frying(seconds, heat))

# An Overclocked card gives up. First it overheats: the coil whine climbs
# and the crackle thickens. Then the magic smoke escapes: a component pops,
# the smoke hisses out in sputters, and the electronics power down.


def overheat(seconds):
    out = [0.0] * int(seconds * RATE)
    n = len(out)
    phase = 0.0
    for i in range(n):
        x = i / n
        f = 3000 * 3 ** x
        phase += 2 * math.pi * f / RATE
        out[i] = 0.3 * math.sin(phase) * x ** 1.5
    t = 0.0
    while t < seconds:
        x = t / seconds
        length = int(random.uniform(0.002, 0.006) * RATE)
        o, prev = int(t * RATE), 0.0
        for i in range(min(length, n - o)):
            v = random.uniform(-1, 1)
            out[o + i] += (0.2 + 0.8 * x) * (v - prev) * math.exp(-6 * i / length)
            prev = v
        t += random.expovariate(20 + 120 * x)
    return out


def magic_smoke(seconds):
    n = int(seconds * RATE)
    out = [0.0] * n
    # The pop: a crack over a thump, clipped.
    for i in range(int(0.15 * RATE)):
        t = i / RATE
        crack = random.uniform(-1, 1) * math.exp(-120 * t)
        thump = math.sin(2 * math.pi * (60 + 160 * math.exp(-t * 40)) * t) * math.exp(-t * 25)
        out[i] += math.tanh(2.5 * (crack + thump))
    # The hiss: bright noise, sputtering as it thins out.
    low = band = 0.0
    k = 2 * math.sin(math.pi * 5000 / RATE)
    sputter, start = 1.0, int(0.02 * RATE)
    for i in range(start, n):
        x = (i - start) / (n - start)
        if i % 600 == 0:
            sputter = random.uniform(0.3, 1.0)
        low += k * band
        band += k * (random.uniform(-1, 1) - low - 0.5 * band)
        out[i] += 0.45 * band * sputter * math.exp(-3.5 * x) * min(1.0, (i - start) / 800)
    # Powering down: a whine falling away.
    phase = 0.0
    for i in range(int(0.05 * RATE), n):
        x = i / n
        f = 1400 * 0.06 ** x
        phase += 2 * math.pi * f / RATE
        out[i] += 0.12 * math.sin(phase) * (1 - x) ** 2
    return out


random.seed(31)
write("overheat", overheat(0.5))
random.seed(32)
write("magic-smoke", magic_smoke(1.3))

# Bang Bang's retriggers: a cap gun's crack over a thump and a short room
# echo; the second shot, louder (its level, in Sounds.qml), ricochets.


def bang(seconds, drive):
    out = []
    room = 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        crack = random.uniform(-1, 1) * math.exp(-90 * t)
        thump = math.sin(2 * math.pi * (50 + 130 * math.exp(-t * 30)) * t) * math.exp(-t * 14)
        room += 0.08 * (random.uniform(-1, 1) - room)  # low-passed noise
        out.append(math.tanh(drive * (crack + thump)) + 1.5 * room * math.exp(-t * 9))
    return out


def ricochet(seconds):
    out, phase = [], 0.0
    n = int(seconds * RATE)
    for i in range(n):
        x = i / n
        f = 2900 * 0.5 ** x * (1 + 0.03 * math.sin(2 * math.pi * 30 * i / RATE))
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) * min(1.0, x * 20) * (1 - x) ** 2)
    return out


random.seed(41)
write("bang-1", bang(0.4, 2.0))
random.seed(42)
write("bang-2", mix((0, bang(0.5, 3.5)), (0.06, [0.35 * v for v in ricochet(0.45)])))

# Jokers' personalities: each joker that acts its own way (Main.jokerAct)
# has its sound, short enough for one that acts at every card.


def noise_band(seconds, f0, f1, q=0.3, env=None):
    """Noise through a band-pass sweeping from f0 to f1; `env(x)` shapes it."""
    out, low, band = [], 0.0, 0.0
    n = int(seconds * RATE)
    for i in range(n):
        x = i / n
        f = f0 * (f1 / f0) ** x
        k = 2 * math.sin(math.pi * min(f, RATE / 6) / RATE)
        low += k * band
        band += k * (random.uniform(-1, 1) - low - q * band)
        out.append(band * (env(x) if env else 1.0))
    peak = max(1e-9, max(abs(v) for v in out))
    return [v / peak for v in out]


def crushed(seconds, steps, hold=12, bits=3):
    """A square buzz jumping between pitches, sample-held and bit-crushed."""
    out, phase, held = [], 0.0, 0.0
    n = int(seconds * RATE)
    f = random.choice(steps)
    levels = 2 ** bits
    for i in range(n):
        if i % int(0.035 * RATE) == 0:
            f = random.choice(steps)
        phase += 2 * math.pi * f / RATE
        if i % hold == 0:
            v = 1.0 if math.sin(phase) >= 0 else -1.0
            v += 0.5 * math.sin(3 * phase)
            held = round(v * levels / 2) / (levels / 2)
        out.append(held * min(1.0, (n - i) / (0.02 * RATE)))
    return out


def thump(seconds, f0, f1, decay):
    out, phase = [], 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        f = f1 + (f0 - f1) * math.exp(-t * 30)
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) * min(1.0, t / 0.002) * math.exp(-decay * t))
    return out


def click(seconds=0.02, decay=300):
    return [random.uniform(-1, 1) * math.exp(-decay * i / RATE) for i in range(int(seconds * RATE))]


# Segfault: a glitch; at +0, the glitch then the process falling dead.
random.seed(51)
write("glitch", crushed(0.28, [220, 330, 880, 1760, 440, 2640]))
random.seed(52)
write("core-dumped", mix((0, crushed(0.2, [880, 1760, 2640])),
                         (0.2, [0.8 * v for v in sweep(400, 40, 0.35, decay=6)])))

# Rubber Duck: a squeak, up and down, nasal.
def squeak(seconds):
    out, phase = [], 0.0
    n = int(seconds * RATE)
    for i in range(n):
        x = i / n
        f = 950 + 650 * math.sin(math.pi * min(1.0, x * 1.4)) + 30 * math.sin(2 * math.pi * 40 * i / RATE)
        phase += 2 * math.pi * f / RATE
        v = math.sin(phase) + 0.5 * math.sin(2 * phase) + 0.3 * math.sin(3 * phase)
        out.append(math.tanh(1.5 * v) * math.sin(math.pi * x) ** 0.5)
    return out


random.seed(53)
write("squeak", squeak(0.24))

# Heartbleed: boom-boom.
write("heartbeat", mix((0, [0.7 * v for v in thump(0.2, 90, 45, 18)]), (0.17, thump(0.3, 100, 42, 12))))

# Friday Deploy: the on-call pager, three urgent double beeps.
pager = []
for k in range(3):
    pager.append((k * 0.16, tone(1950, 0.06, decay=4, wave_shape="square")))
    pager.append((k * 0.16 + 0.07, tone(1550, 0.06, decay=4, wave_shape="square")))
write("pager", mix(*pager))

# Stable Release: a soft, perfectly boring "ok".
write("stable", mix((0, tone(note(67), 0.35, decay=9)), (0.09, tone(note(72), 0.4, decay=8))))

# Quad Core: the fans spinning up.
random.seed(54)
write("fan", fan(0.45, 350, 1600, rise=0.5))

# Code Review: a rubber stamp, a dull knock on paper.
random.seed(55)
write("stamp", mix((0, thump(0.15, 220, 90, 30)), (0, [0.6 * v for v in click(0.05, 120)])))

# Git Bisect: good, bad, good… the pitches closing in, then found.
bisect = []
for k, (n, t) in enumerate([(84, 0), (72, 0.07), (81, 0.13), (75, 0.18), (79, 0.22), (77, 0.255)]):
    bisect.append((t, tone(note(n), 0.06, decay=30, wave_shape="square")))
bisect.append((0.3, tone(note(89), 0.2, decay=14, wave_shape="bell")))
write("bisect", mix(*[(t, [0.5 * v for v in s]) for t, s in bisect]))

# Integer Overflow: a counter ticking ever faster, then wrapping round.
random.seed(56)
overflow, t, gap = [], 0.0, 0.05
while t < 0.28:
    overflow.append((t, [0.6 * v for v in tone(1800 + 4000 * t, 0.015, decay=200, wave_shape="square")]))
    t += gap
    gap = max(0.012, gap * 0.8)
overflow.append((t, sweep(2600, 180, 0.18, decay=10)))
write("overflow", mix(*overflow))

# DHH: a bell, sure of itself.
write("ding", mix((0, tone(note(76), 0.5, decay=6, wave_shape="bell")),
                  (0.1, tone(note(83), 0.6, decay=5, wave_shape="bell"))))

# Espresso Shot: a quick sip.
random.seed(57)
write("sip", noise_band(0.3, 500, 1800, q=0.15,
                        env=lambda x: math.sin(math.pi * x) * (0.6 + 0.4 * math.sin(2 * math.pi * 14 * x))))

# Cron Job: tick, tock.
random.seed(58)
write("tick-tock", mix((0, tone(2600, 0.04, decay=120, wave_shape="bell")),
                       (0, [0.3 * v for v in click()]),
                       (0.2, tone(1700, 0.05, decay=100, wave_shape="bell")),
                       (0.2, [0.3 * v for v in click()])))

# ThePrimeagen: whoosh.
random.seed(59)
write("whoosh", noise_band(0.3, 300, 3500, q=0.4, env=lambda x: math.sin(math.pi * x) ** 2))

# Milestones: a single hand far beyond the blind, once a game each.

# 10×, thermal throttling: the fans scream up, then the clock is cut down:
# a whine falling, a relay's clack, the fans spinning down.
random.seed(61)
write("throttle", mix((0, fan(1.1, 400, 3400, rise=0.85)),
                      (0.95, [0.5 * v for v in sweep(2400, 300, 0.5, decay=3)]),
                      (0.95, [0.6 * v for v in clack()]),
                      (1.0, [0.35 * v for v in fan(0.9, 1400, 300, rise=0.05)])))

# 100×, the score overflows: a glitch climbing to the top, a drop to the
# bottom, a beat of silence, then it starts again with a chirp.
random.seed(62)
climb = crushed(0.5, [440, 660, 880, 1320, 1760, 2640, 3520], hold=8, bits=2)
climb = [v * (0.4 + 0.6 * i / len(climb)) for i, v in enumerate(climb)]
write("wraparound", mix((0, climb), (0.5, sweep(3000, 60, 0.3, decay=5)),
                        (0.95, [0.6 * v for v in sweep(300, 1800, 0.12, decay=8)])))

# 1000×, the kernel panic of joy: the BIOS beep, the disk seeking, then
# the boot chime as Omarchy's logo shows.
random.seed(63)
reboot = [(0, [0.5 * v for v in tone(1000, 0.18, decay=2, wave_shape="square")])]
t = 0.35
while t < 1.7:
    reboot.append((t, [0.5 * v for v in click(0.015, 400)]))
    t += random.uniform(0.03, 0.12)
for k, n in enumerate((60, 67, 72, 76, 79)):
    reboot.append((1.85 + 0.07 * k, [0.4 * v for v in tone(note(n), 1.2, decay=3, wave_shape="bell")]))
write("reboot", mix(*reboot))

# More jokers' personalities.

# Release Train: the steam whistle, two tones a third apart, breathy.
random.seed(71)
whistle = []
for f in (note(74), note(77), note(81)):
    whistle.append((0, [0.4 * v for v in tone(f, 0.55, decay=2.5, attack=0.03)]))
whistle.append((0, [0.25 * v for v in noise_band(0.55, 1800, 2400, q=0.2,
                                                   env=lambda x: math.sin(math.pi * x) ** 0.5)]))
write("train", mix(*whistle))

# Profile Picture: the shutter, click-clack.
random.seed(72)
write("shutter", mix((0, [0.8 * v for v in click(0.03, 250)]), (0, thump(0.05, 900, 400, 80)),
                     (0.07, [0.6 * v for v in click(0.04, 180)]), (0.07, [0.6 * v for v in thump(0.06, 700, 300, 60)])))

# Hotwire: an electric zap, a crackle over a buzz.
random.seed(73)
zap = [(0, [0.5 * v for v in tone(120, 0.3, decay=7, wave_shape="square")])]
t = 0.0
while t < 0.25:
    zap.append((t, [0.8 * v for v in click(0.012, 500)]))
    t += random.uniform(0.008, 0.03)
write("zap", mix(*zap))

# Low Battery: the charge draining, a soft falling tone, then two beeps,
# the second lower, as the gauge's last sliver blinks.
write("low-battery", mix((0, [0.35 * v for v in sweep(900, 300, 0.3, decay=4)]),
                         (0.3, tone(note(81), 0.1, decay=12)), (0.44, tone(note(74), 0.18, decay=9))))

# Error 404: a short, dull buzz falling.
write("not-found", mix((0, [0.6 * v for v in tone(note(57), 0.12, decay=12, wave_shape="square")]),
                       (0.1, [0.6 * v for v in tone(note(53), 0.16, decay=10, wave_shape="square")])))

# Off By One: a nudge, a little off.
random.seed(74)
write("nudge", mix((0, tone(1400, 0.04, decay=90, wave_shape="bell")), (0.045, tone(1480, 0.05, decay=80, wave_shape="bell"))))

# Recursion: a blip, then its echoes, each further in.
write("echo", mix(*[(0.07 * k, [0.8 ** k * v for v in tone(note(84 - 5 * k), 0.08, decay=40, wave_shape="bell")])
                    for k in range(4)]))

# Hash Collision: two things hitting, a metal clang.
random.seed(75)
write("clash", mix((0, thump(0.12, 300, 120, 25)), (0, [0.5 * v for v in click(0.03, 150)]),
                   (0, [0.35 * v for v in tone(1230, 0.35, decay=9, wave_shape="bell")]),
                   (0, [0.3 * v for v in tone(1710, 0.3, decay=11, wave_shape="bell")])))

# Split Brain: two bells, each sure it rings first.
write("split", mix((0, tone(note(79), 0.35, decay=8, wave_shape="bell")),
                   (0.045, tone(note(78), 0.35, decay=8, wave_shape="bell"))))

# Dark Mode: a light switch, off.
random.seed(81)
write("switch", mix((0, [0.7 * v for v in click(0.02, 400)]), (0, thump(0.05, 1500, 600, 90)),
                    (0.012, [0.5 * v for v in click(0.02, 300)])))

# Tiling Manager: a window snapping into its tile.
random.seed(82)
write("snap", mix((0, [0.6 * v for v in noise_band(0.07, 2500, 900, q=0.3)]), (0.06, thump(0.07, 600, 200, 60)),
                  (0.06, [0.5 * v for v in click(0.02, 350)])))

# systemd: a unit started, [  OK  ].
write("service", mix((0, [0.5 * v for v in tone(note(72), 0.06, decay=25, wave_shape="square")]),
                     (0.07, [0.5 * v for v in tone(note(79), 0.12, decay=18, wave_shape="square")])))

# Super Key, Two Spaces: a mechanical key, pressed.
random.seed(83)
write("keypress", mix((0, [0.8 * v for v in click(0.015, 500)]), (0.004, thump(0.04, 900, 350, 110))))

# Energy Drink: a can cracked open, pssht.
random.seed(84)
write("can", mix((0, [0.8 * v for v in click(0.012, 600)]), (0, thump(0.03, 1800, 900, 150)),
                 (0.01, noise_band(0.35, 6000, 3000, q=0.5, env=lambda x: (1 - x) ** 1.5))))

# Hype Cycle: up, up, up… and down.
write("hype", mix((0, [0.8 * v for v in sweep(300, 1600, 0.22, decay=1)]),
                  (0.22, [0.8 * v for v in sweep(1600, 350, 0.3, decay=5)])))

# Bit Twiddling: bits flipping.
write("bitflip", mix(*[(0.035 * k, [0.5 * v for v in tone(f, 0.03, decay=60, wave_shape="square")])
                       for k, f in enumerate((1760, 880, 1760, 2640))]))

# Jokers leaving the row (Main.jokerExit).


def trombone(n, seconds, vibrato=0.0):
    """A muted brass note: a few odd harmonics, a soft attack, a wobble."""
    out, phase = [], 0.0
    count = int(seconds * RATE)
    for i in range(count):
        t = i / RATE
        f = note(n) * (1 + vibrato * math.sin(2 * math.pi * 5.5 * t) * min(1.0, t / 0.25))
        phase += 2 * math.pi * f / RATE
        v = math.sin(phase) + 0.45 * math.sin(3 * phase) + 0.2 * math.sin(5 * phase)
        env = min(1.0, t / 0.03) * min(1.0, (count - i) / (0.06 * RATE))
        out.append(v * env)
    return out


# Btrfs Snapshot: a tape rewinding, chirps rushing backwards over the hiss.
random.seed(91)
rewind = [(0, [0.3 * v for v in noise_band(1.0, 4000, 2500, q=0.4, env=lambda x: math.sin(math.pi * x))])]
t = 0.0
while t < 0.9:
    f = random.uniform(1500, 3200)
    rewind.append((t, [0.45 * v for v in sweep(f, f * 0.6, 0.05, decay=30)]))
    t += 0.035 + 0.04 * (1 - t / 0.9)
write("rewind", mix(*rewind))

# Stable Release breaking: a long glass shatter over a deep boom, the
# pieces tinkling down.
random.seed(92)
glass = [random.uniform(-1, 1) * math.exp(-6 * i / RATE) for i in range(int(0.8 * RATE))]
write("shatter", mix((0, [0.6 * v for v in glass]), (0, boom(1.2, f0=80, f1=30, drive=2.5)),
                     *[(0.1 + 0.09 * k + random.uniform(0, 0.04),
                        [0.25 * v for v in tone(random.uniform(2500, 4200), 0.25, decay=18, wave_shape="bell")])
                       for k in range(8)]))

# Beta Release breaking: the sad trombone, wah wah wah waaah.
write("beta-ended", mix((0, trombone(55, 0.3)), (0.32, trombone(54, 0.3)), (0.64, trombone(53, 0.3)),
                        (0.96, trombone(52, 0.9, vibrato=0.02))))

# rm -rf node_modules: a vacuum sucking it in, then a pop.
random.seed(93)
write("slurp", mix((0, noise_band(0.7, 300, 3500, q=0.25, env=lambda x: x ** 1.5)),
                   (0.68, thump(0.1, 700, 200, 40))))

# Distro Hopping: a disk formatting, the heads chattering over a hum.
random.seed(94)
chatter = [(0, [0.15 * v for v in tone(120, 1.1, decay=1)])]
t = 0.0
while t < 1.0:
    chatter.append((t, [0.6 * v for v in click(0.012, 500)]))
    t += random.choice((0.02, 0.03, 0.05, 0.08))
write("format", mix(*chatter))
