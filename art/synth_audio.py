"""Original procedural sound for 失重快递. Run with Python 3 and NumPy.

All pitches, room responses and noise beds are synthesized here. There is no
sample input. The ship's periodic score loops over the entire WAV, from frame 0.
"""
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "game" / "audio"
RNG = np.random.default_rng(42501)
TAU = 2 * np.pi


def note(p):
    return 440 * 2 ** ((p - 69) / 12)


def noise(n, sr, lo, hi):
    # Band-limited air with gentle filter slopes. FFT synthesis is periodic.
    f = np.fft.rfftfreq(n, 1 / sr)
    s = np.fft.rfft(RNG.standard_normal(n))
    s *= (1 - np.exp(-(f / lo) ** 2)) / (1 + (f / hi) ** 4)
    a = np.fft.irfft(s, n=n)
    return a / np.std(a)


def save(name, sound, sr, target_db, ceiling_db=-2, loop=False):
    x = np.asarray(sound).copy()
    if x.ndim == 1:
        x = x[:, None]
    x -= x.mean(axis=0)
    if not loop:
        edge = np.sin(np.linspace(0, np.pi / 2, int(sr * .0012))) ** 2
        tail = np.sin(np.linspace(np.pi / 2, 0, int(sr * .022))) ** 2
        x[:len(edge)] *= edge[:, None]
        x[-len(tail):] *= tail[:, None]
    x *= min(10 ** (target_db / 20) / np.sqrt(np.mean(x*x)),
             10 ** (ceiling_db / 20) / np.max(np.abs(x)))
    pcm = np.rint(x * 32767).astype("<i2")
    with wave.open(str(OUT / (name + ".wav")), "wb") as out:
        out.setparams((pcm.shape[1], 2, sr, len(pcm), "NONE", ""))
        out.writeframes(pcm.tobytes())
    with wave.open(str(OUT / (name + ".wav")), "rb") as check:
        assert check.getnframes() == len(x) and check.getframerate() == sr
        raw = check.readframes(check.getnframes())
        assert raw == pcm.tobytes()
    rms = 10 * np.log10(np.mean(x*x))
    pk = 20 * np.log10(np.abs(x).max())
    print(f"{name:8} {len(x)/sr:6.3f}s   peak {pk:5.1f} dB   RMS {rms:5.1f} dB")
    assert pk < -1 and rms > -38
    if loop:
        step = abs(x[0] - x[-1])
        ref = np.std(np.diff(x, axis=0), axis=0)
        print("  Seam step in standard deviations", (step / ref).round(2))
        assert (step < 4 * ref).all()
    else:
        assert not pcm[0].any() and not pcm[-1].any()


def room(x, sr, seconds, wet, loop=False):
    """Diffuse reflections from a small resonant, panelled cargo hold."""
    n = round(seconds * sr)
    t = np.arange(n) / sr
    h = noise(n, sr, 220, 4700) * np.exp(-6.5 * t / seconds)
    h[:round(.019 * sr)] = 0
    h /= np.linalg.norm(h)
    for delay, gain in ((.014, .55), (.029, -.42), (.043, .34), (.071, .18)):
        h[round(sr * delay)] += gain
    fft_n = len(x) if loop else 1 << (len(x) + n - 2).bit_length()
    echo = np.fft.irfft(np.fft.rfft(x, fft_n) * np.fft.rfft(h, fft_n), fft_n)[:len(x)]
    return x + echo * wet


def ambience():
    sr, length = 24000, 48
    n = sr * length
    t = np.arange(n) / sr

    def wave_at(hz, phase=0):
        return np.sin(TAU * round(length * hz) * t / length + phase)

    # Cabin ventilation, distant turbine and shielded motor harmonics.
    motor = (.32 * wave_at(55, .9) + .24 * wave_at(110, 1.8)
             + .13 * wave_at(165, .7) + .09 * wave_at(220, .2))
    air = (.28 * noise(n, sr, 50, 180) + .075 * noise(n, sr, 230, 640)
           + .017 * noise(n, sr, 900, 3400))
    mono = (motor + air) * (.92 + .08 * wave_at(1/12) + .04 * wave_at(1/8))
    bed = np.column_stack([mono, mono])
    for ch in (0, 1):
        bed[:, ch] += .09 * noise(n, sr, 120, 390) + .014 * noise(n, sr, 410, 3200)

    # One sustained voicing every six seconds. Each voice overlaps its neighbours
    # across the seam. The equal-power stereo spread stays mono compatible.
    music = np.zeros((n, 2))

    def voice(start, duration, pitch, gain, pan, bell=False):
        i = np.arange(round(sr * duration))
        u = i / len(i)
        p = i / sr * TAU * note(pitch)
        if bell:
            env = (1 - np.exp(-150*u)) * np.exp(-5.8*u) * np.cos(u*np.pi/2)**2
            layer = np.sin(p) + .26*np.sin(2.003*p) + .12*np.sin(3.012*p)
        else:
            env = np.sin(np.pi*u)**2
            trem = .18*np.sin(4*np.pi*u)
            layer = (.7*np.sin(p + trem) + .42*np.sin(1.0015*p + .2)
                     + .20*np.sin(2*p - trem) + .055*np.sin(3*p))
        idx = (round(start*sr) + i) % n
        music[idx] += (env * gain * layer)[:, None] * np.sqrt([1-pan, 1+pan])

    chords = [(38, 57, 61, 64, 66), (42, 57, 61, 64, 69),
              (43, 59, 62, 66, 69), (47, 54, 62, 64, 69),
              (40, 55, 59, 62, 66), (45, 57, 59, 64, 66),
              (42, 57, 62, 66, 71), (45, 55, 59, 62, 64)]
    for k, chord in enumerate(chords):
        for j, pitch in enumerate(chord):
            pos = (0, -.45, .52, -.25, .37)[j] * (-1 if k % 2 else 1)
            voice(k*6 + j*.11 - 3.0, 11.8, pitch, (.69,.36,.31,.27,.20)[j], pos)
    for start, key, amp, pan in ((2,78,.26,-.24), (3.5,81,.21,.15), (6,76,.25,.32),
                                 (14,73,.26,-.43), (15.5,74,.28,.11), (19,69,.25,.14),
                                 (26,78,.24,-.2), (27.5,81,.21,.22), (30,83,.23,.37),
                                 (38,81,.23,-.11), (40,76,.24,.38), (43.5,74,.25,-.35)):
        voice(start, 5.6, key, amp, pan, True)
        voice(start + .75, 4.2, key, amp*.21, -pan, True)
    for ch in (0, 1):
        bed[:, ch] += room(music[:, ch], sr, 3.2, .30, True)
    save("ambient", bed, sr, -25, -7, True)


class Cue:
    sr = 32000

    def __init__(self, seconds):
        self.x = np.zeros(round(self.sr * seconds))

    def layer(self, start, amp, decay, freq, delta=0, sweep=.045, attack=.0015):
        """A struck resonator (Hz), or a pneumatic transient (Hz pair)."""
        out = self.x[round(start * self.sr):]
        t = np.arange(len(out)) / self.sr
        envelope = -np.expm1(-t/attack) * np.exp(-t/decay)
        if isinstance(freq, tuple):
            src = noise(len(t), self.sr, *freq)
        else:
            src = np.sin(TAU * (freq*t - delta*sweep*np.expm1(-t/sweep)))
        out += amp * envelope * src

    def clack(self, at, key, gain):
        self.layer(at, gain*.25, .014, (750, 7600))
        self.layer(at, gain*.47, .032, key*.39, key*.20, .009)
        for ratio, level, decay in ((1,.50,.053),(2.71,.23,.037),
                                    (4.16,.13,.024),(5.91,.10,.02)):
            self.layer(at, gain*level, decay, key*ratio)

    def chime(self, at, pitch, gain, decay=.12):
        for ratio, volume, sustain in ((1,1,1), (2.004,.28,.72), (3.02,.09,.36)):
            self.layer(at, gain*volume, decay*sustain, note(pitch)*ratio, attack=.006)

    def finish(self, name, level=-18, wet=.13, stereo=False):
        x = np.tanh(self.x * 1.75)
        if stereo:
            x = np.column_stack([room(x, self.sr, 1.7, wet) for _ in range(2)])
        else:
            x = room(x, self.sr, .48, wet)
        save(name, x, self.sr, level)


def cues():
    c = Cue(.42)
    c.clack(.002, 730, .67)
    c.layer(.008, .39, .06, (140, 780))
    c.clack(.044, 342, 1.17)
    c.layer(.044, .75, .07, 86, 100, .025)
    c.finish("grab", -17)

    c = Cue(.97)
    c.clack(.001, 564, .56)
    c.layer(.008, .37, .15, (790, 5200), attack=.012)
    c.layer(.026, .70, .21, (105, 990), attack=.043)
    c.layer(.038, .46, .24, 81, 90, .13, .029)
    c.layer(.064, .13, .18, 493, -364, .23, .052)
    c.finish("launch", -18)

    c = Cue(.76)
    c.clack(.001, 425, .84)
    c.layer(.029, .22, .065, (630, 1700))
    c.clack(.091, 565, 1)
    c.layer(.09, .74, .076, 110, 54, .028)
    c.chime(.122, 69, .54)
    c.chime(.205, 76, .42)
    c.finish("pick")

    c = Cue(.66)
    c.clack(.001, 525, .66)
    c.layer(.015, .31, .094, (410, 2260), attack=.014)
    c.layer(.051, .44, .11, 135, 276, .087, .014)
    c.chime(.052, 71, .38, .074)
    c.chime(.141, 66, .36, .095)
    c.finish("drop", -20)

    c = Cue(1.28)
    c.layer(.001, 1.38, .17, 53, 150, .026)
    c.layer(.001, .92, .11, (80, 840))
    c.layer(.006, .47, .057, (1480, 9200))
    for j in range(9):
        c.clack(.012 + .004*j*j, RNG.uniform(535, 1330), .87 / (j+1)**.65)
    for t in (.23, .475):
        c.layer(t, .51, .122, 622, 42, .048, .009)
        c.layer(t, .26, .115, 659, 43, .047, .008)
        c.layer(t, .17, .076, 1244, 78, .042, .010)
    c.finish("impact", -15)

    c = Cue(1.44)
    c.layer(.01, .53, .25, (270, 3200), attack=.10)
    c.layer(.012, .40, .27, 330, -275, .24, .13)
    for j, key in enumerate((62, 66, 69, 74)):
        c.chime(.085+j*.118, key, .39, .21)
    c.clack(.54, 545, .65)
    c.finish("mend", -19, .23)

    c = Cue(.29)
    c.clack(.002, 875, .34)
    c.layer(.01, .27, .047, 880, -317, .027)
    c.layer(.023, .18, .045, 1320, attack=.007)
    c.finish("align", -22, .08)

    c = Cue(1.13)
    c.layer(.006, .26, .115, (490, 2810), attack=.017)
    c.layer(.005, .28, .143, 289, -202, .097, .033)
    c.clack(.068, 622, .62)
    c.clack(.173, 376, 1.31)
    c.clack(.226, 468, 1.13)
    c.layer(.224, .98, .128, 73, 99, .043)
    c.layer(.23, .35, .14, (100, 530))
    c.layer(.241, .27, .18, 1100)
    c.layer(.245, .17, .15, 1650)
    c.finish("lock", -16, .18)

    c = Cue(3.82)
    for start, key, gain in ((0,62,.34),(.105,69,.31),(.21,74,.32),(.42,78,.31),
                              (.79,76,.27),(1.03,81,.3),(1.43,86,.25)):
        c.chime(start, key, gain, .48)
    for start, keys in ((0, (38,50,57,62,66)), (1.01, (43,55,59,62,69)),
                        (1.40, (38,54,57,62,64,69))):
        for key in keys:
            c.layer(start, .30 if key < 50 else .18, .54, note(key), attack=.062)
    c.layer(1.36, .065, .37, (2200, 7600), attack=.09)
    c.finish("win", -19, .27, True)

    c = Cue(.67)
    c.chime(.001, 78, .39, .108)
    c.chime(.084, 81, .18, .138)
    c.finish("ping", -22, .19)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True, parents=True)
    cues()
    ambience()
