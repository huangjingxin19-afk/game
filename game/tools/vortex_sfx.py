"""Rebuild the single ocean vortex cue. Run from game/tools with NumPy."""
from pathlib import Path
import numpy as np

from forest_sfx import SR, band, env_decay, finalize, grain, noise, place, samples, write_wav


def vortex(rng):
    # Cue starts 100 ms into the 900 ms turn. Ejection starts at 550 ms.
    n = samples(765)
    t = np.arange(n) * 1000 / SR

    def swell(center, width):
        return np.exp(-0.5 * ((t - center) / width) ** 2)

    def wash(lo, hi, rate):
        body = band(noise(n, rng, "pink"), lo, hi)
        return body * grain(n, rate, .65, rng)

    # Turbulent low water, two off-centre eddies, then a wider spray.
    buf = wash(115, 375, 24) * (.59*swell(215, 126) + .38*swell(465, 91))
    buf += wash(310, 940, 39) * (.58*swell(112, 70) + .64*swell(353, 98))
    buf += wash(650, 2020, 53) * (.31*swell(212, 72) + .64*swell(506, 70))
    buf += wash(1550, 5300, 88) * (.17*swell(89, 42) + .38*swell(548, 74))

    # Many short, overlapping resonances, never one sustained pitch glide.
    for at in rng.uniform(0, 651, 740):
        f = np.exp(rng.uniform(np.log(310), np.log(3200)))
        life = rng.uniform(2, 8) * (850/f)**.48
        u = np.arange(samples(5*life)) / SR
        ring = np.sin(2*np.pi*f*u*(1 + .025*u*1000/life))
        weight = np.interp(at, [0, 105, 270, 402, 498, 651], [.06, .85, .48, 1, .72, .05])
        place(buf, ring * env_decay(len(u), .55, life), at, rng.uniform(.022, .18)*weight)

    # A few pockets of air break free near the rim, with staggered attacks.
    for center in (74, 252, 418, 555):
        for _ in range(17):
            at = center + rng.uniform(-31, 32)
            f = rng.uniform(510, 2040)
            u = np.arange(samples(34)) / SR
            pulse = np.sin(2*np.pi*f*u*(1+8*u))
            pulse += .34 * band(noise(len(u), rng), 1400, 5200)
            place(buf, pulse * env_decay(len(u), .65, 4.6), at, rng.uniform(.07, .31))

    buf *= np.interp(t, [0, 36, 610, 765], [0, 1, 1, 0])
    return finalize(np.tanh(buf * 1.15), -10.8, 52)


if __name__ == "__main__":
    dest = Path(__file__).resolve().parents[1] / "assets/fold_audio/vortex_spin.wav"
    rng = np.random.default_rng(20261218)
    write_wav(str(dest), vortex(rng), rng)
