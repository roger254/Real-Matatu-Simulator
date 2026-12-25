"""Pothole picture: broken tar edge, shadowed far lip, stony dirt at the bottom. Writes assets/tex/pothole.png."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
S = 256; rng = np.random.default_rng(5); y, x = np.mgrid[0:S, 0:S] / (S / 2) - 1
def noise(s): n = gf(rng.normal(size=(S, S)), s, mode='wrap'); return n / n.std()
ang = np.arctan2(y, x); edge = .7 + .07 * np.sin(3 * ang + 1) + .05 * np.sin(5 * ang) + .035 * noise(7) + .02 * noise(2)
r = np.hypot(x, y); inside = edge - r
soil = np.array(Image.open('assets/tex/soil.jpg').convert('RGB').resize((S, S))).astype(float) if __import__('os').path.exists('assets/tex/soil.jpg') else np.full((S, S, 3), (120, 95, 70.))
depth = np.clip(inside / .22, 0, 1)
light = .62 + .16 * np.clip((y - .1) * depth * 1.4, -.5, 1) + .05 * noise(1.5)      # the lip nearest the sun throws shade
light *= 1 - .5 * np.exp(-((inside - .07) / .06) ** 2) * (y < .25)
rgb = soil * light[..., None]
rim = np.exp(-((inside + .035) / .035) ** 2)[..., None]; rgb = rgb * (1 - .75 * rim) + np.array([66, 62, 58.]) * (1 + .15 * noise(1))[..., None] * .75 * rim
a = np.clip((inside + .08 + .03 * noise(3)) / .03, 0, 1)
Image.fromarray(np.dstack([rgb.clip(0, 255), a * 255]).astype(np.uint8)).save('assets/tex/pothole.png')
