"""Render the flight deck controls. Python 3, no external instruments or samples."""
from array import array
from math import cos, exp, pi, sin, tanh, tau
from pathlib import Path
from random import Random
import sys
import wave

RATE = 44100
TARGET = Path(__file__).resolve().parents[1] / 'assets' / 'audio' / 'sfx'


class Resonator:
    def __init__(self, seconds):
        self.audio = [0.] * round(seconds * RATE)
        self.rng = Random(82733)

    def ring(self, offset, hz, gain, decay, attack=.0016, bend=0., drift=0.):
        """An exponentially relaxing pitch transient on a resonant mode."""
        first = round(offset * RATE)
        last = min(len(self.audio), first + round(decay * 10 * RATE))
        for i in range(first, last):
            t = (i - first) / RATE
            freq_time = t + bend * .013 * (1 - exp(-t / .013)) + drift * t * t
            env = (1 - exp(-t / attack)) * exp(-t / decay)
            self.audio[i] += gain * sin(tau * hz * freq_time) * env

    def metal(self, offset, base, gain, decay, bite=1.0):
        for ratio, amp, sustain in ((1, .80, 1), (1.004, .17, .93), (2.69, .30, .43),
                                    (4.82, .15, .18), (6.35, .065, .10)):
            self.ring(offset, base * ratio, gain * amp, sustain * decay, .00048, bite * .035)

    def scrape(self, offset, gain, seconds, low, high, rise=.018):
        # Moving filtered noise: keys leave a narrow rasp. The airlock
        # has the same texture an octave lower and a much longer release.
        slow = fast = 0.
        start = round(offset * RATE)
        n = round(seconds * RATE)
        fast_a = 1 - exp(-tau * high / RATE)
        slow_a = 1 - exp(-tau * low / RATE)
        for i in range(n):
            x = self.rng.uniform(-1, 1)
            slow += slow_a * (x - slow)
            fast += fast_a * (x - fast)
            f = i / n
            env = (1 - exp(-f / rise)) * (1 - f) ** 2 * (.81 + .19 * cos(33 * f))
            self.audio[start + i] += (fast - slow) * gain * env

    def key(self, offset, hz, gain=1.0):
        # Finger, spring and the softer return of a felt-backed metal key.
        self.ring(offset, hz * .34, gain, .014, .00077, .62)
        self.metal(offset, hz, .45 * gain, .022)
        self.scrape(offset, gain * .65, .033, 760, 4350, .008)
        self.ring(offset+.018, hz*.21, gain*.29, .015, .0011, .09)

    def export(self, name):
        audio = [tanh(y * .91) for y in self.audio]
        scale = 26200 / max(map(abs, audio))
        pcm = array('h', (round(y * scale * min(1., i / 14., (len(audio) - 1 - i) / 520.))
                          for i, y in enumerate(audio)))
        if sys.byteorder != 'little':
            pcm.byteswap()
        with wave.open(str(TARGET / ('ui_' + name + '.wav')), 'wb') as handle:
            handle.setparams((1, 2, RATE, len(audio), 'NONE', ''))
            handle.writeframes(pcm.tobytes())


def render():
    dial = Resonator(.095)
    dial.key(0., 880.)
    dial.export('detent')

    leaf = Resonator(.235)
    leaf.scrape(0., .67, .16, 540, 3900, .19)
    leaf.scrape(.041, .54, .16, 184, 1704, .19)
    leaf.key(0., 887., .29)
    leaf.key(.067, 513., .4)
    leaf.metal(.073, 1309., .15, .056)
    leaf.export('page')

    catch = Resonator(.27)
    catch.key(.0, 538.)
    catch.scrape(.003, .8, .082, 420, 4900)
    catch.key(.064, 329.63, .84)
    catch.ring(.065, 146.83, .54, .055, .001, .37)
    catch.metal(.066, 1567.98, .37, .064)
    catch.export('clasp')

    drum = Resonator(.319)
    for j, time in enumerate((0., .045, .079, .109, .143, .201)):
        drum.key(time, 392 + j * 39, .48 if j < 5 else 1.)
    drum.ring(.203, 146.83, .68, .031, .004, .42)
    drum.scrape(.012, .88, .254, 440, 3200, .16)
    drum.export('ratchet')

    mint = Resonator(.435)
    for j, hz in enumerate((1318.51, 1174.66, 783.99)):
        mint.key(.049 * j, hz * .50, .42)
        mint.metal(.049 * j, hz, .38, .050 + j * .017)
        mint.ring(.049*j, hz*.25, .32, .053)
    mint.export('refund')

    prize = Resonator(1.12)
    for j, hz in enumerate((293.66, 440., 587.33, 880.)):
        prize.metal(.068 * j, hz, .48, .205, .3)
        prize.ring(.068 * j, hz * 2.001, .19, .234, attack=.013)
    prize.ring(0., 98., .89, .18, bend=1.24)
    prize.ring(.189, 146.83, .42, .224, .032)
    prize.scrape(.025, .56, .56, 740, 6300, .23)
    prize.export('discovery')

    chart = Resonator(.955)
    chart.key(0., 440.)
    chart.ring(.056, 220., .37, .184, .034, -.13)
    chart.ring(0., 73.416, .97, .217, .004, 1.75)
    chart.ring(.016, 146.83, .52, .234, .075, .16)
    for j, hz in enumerate((587.33, 880., 1174.66)):
        chart.metal(.05 + .076 * j, hz, .34, .142, .22)
    chart.scrape(.001, 1.05, .685, 210, 2850, .17)
    chart.export('chart')

    jet = Resonator(.775)
    jet.key(0., 232.)
    jet.ring(.006, 100, .82, .205, .004, .68, -.34)
    jet.scrape(.071, 1.76, .58, 129, 2340, .085)
    jet.ring(.133, 87.31, .65, .163, .039, .16, .05)
    for k in (1., 1.008, 2.01, 3.01):
        jet.ring(.014, 174.61 * k, .32 / k, .162, .029, .37, .64)
    jet.scrape(.004, .96, .37, 1440, 7600, .19)
    jet.export('launch')


if __name__ == '__main__':
    render()
