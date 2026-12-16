"""Generate tileable procedural textures used by the stone and mist shaders.

R: fine grain, G: medium mottling, B: large soft clouds. All channels tile
seamlessly because they are produced by band-pass filtering white noise in
the frequency domain.
"""
import sys
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(7)


def band(lo, hi, power=1.0):
    white = rng.standard_normal((N, N))
    f = np.fft.fft2(white)
    fx = np.fft.fftfreq(N)[:, None] * N
    fy = np.fft.fftfreq(N)[None, :] * N
    r = np.sqrt(fx * fx + fy * fy) + 1e-6
    mask = np.exp(-((np.log(r) - np.log((lo + hi) / 2)) ** 2) / (2 * (np.log(hi / lo) / 2) ** 2))
    mask *= r ** (-power * 0.25)
    out = np.real(np.fft.ifft2(f * mask))
    out = (out - out.mean()) / (out.std() * 4.0) + 0.5
    return np.clip(out, 0, 1)


def fbm(octaves):
    acc = np.zeros((N, N))
    amp, tot = 1.0, 0.0
    for lo, hi in octaves:
        acc += band(lo, hi) * amp
        tot += amp
        amp *= 0.55
    return acc / tot


fine = band(60, 200)
medium = fbm([(6, 14), (14, 32), (32, 64)])
large = fbm([(1.5, 3), (3, 6), (6, 12)])
large = np.clip((large - 0.5) * 1.6 + 0.5, 0, 1)
img = np.stack([fine, medium, large], axis=-1)
Image.fromarray((img * 255).astype(np.uint8), "RGB").save(sys.argv[1] + "/noise.png")

# Soft cloud texture for mist cards / layers (grayscale in all channels + alpha).
c = fbm([(2, 4), (4, 8), (8, 16), (16, 32)])
c = np.clip((c - 0.42) * 2.2, 0, 1)
Image.fromarray((np.stack([c, c, c], -1) * 255).astype(np.uint8), "RGB").save(sys.argv[1] + "/clouds.png")
print("ok")
