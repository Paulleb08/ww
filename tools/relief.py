"""Vrais reliefs à l'horizon : altitudes RGE ALTI® de l'IGN (Licence Ouverte 2.0) -> assets/cities/relief_<id>.bin
(512 x 512 demi-flottants, mètres, nord en haut). Bords ramenés à zéro pour se poser sur la plaine du jeu.
Usage : relief.py"""
import pathlib
import numpy as np, requests

N = 512
OUT = pathlib.Path(__file__).parent.parent / "assets/cities"
# emprise Lambert 93, altitude de la plaine, bords estompés (ouest, est, nord, sud) en part de la largeur
AREAS = {"calanques": ((888000, 6233900, 900000, 6243900), 0.0, (0.0, 0.1, 0.05, 0.0)),
         "belledonne": ((920000, 6440000, 944000, 6464000), 230.0, (0.14, 0.0, 0.12, 0.12))}

for name, (box, base, fade) in AREAS.items():
    r = requests.get("https://data.geopf.fr/wms-r/wms", timeout=120, params={
        "SERVICE": "WMS", "VERSION": "1.3.0", "REQUEST": "GetMap", "LAYERS": "ELEVATION.ELEVATIONGRIDCOVERAGE.HIGHRES", "STYLES": "",
        "CRS": "EPSG:2154", "BBOX": ",".join(map(str, box)), "WIDTH": N, "HEIGHT": N, "FORMAT": "image/x-bil;bits=32"})
    r.raise_for_status()
    h = np.frombuffer(r.content, "<f4").reshape(N, N).astype(float)
    sea = h < -100
    h = np.maximum(h - base, 0.0) + 1.0
    k = (np.arange(N) + 0.5) / N
    ramp = lambda d, w: np.clip(d / w, 0, 1) ** 2 * (3 - 2 * np.clip(d / w, 0, 1)) if w else np.ones(N)
    h *= (ramp(k, fade[0]) * ramp(1 - k, fade[1]))[None, :] * (ramp(k, fade[2]) * ramp(1 - k, fade[3]))[:, None]
    h[sea] = -30.0
    assert h.max() > 300 and np.isfinite(h).all(), name
    (OUT / f"relief_{name}.bin").write_bytes(h.astype("<f2").tobytes())
    print(name, round(h.max()), "m,", round(sea.mean() * 100), "% de mer")
