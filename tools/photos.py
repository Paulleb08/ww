"""Matières photo (ambientCG, licence CC0) assemblées en couches pour les shaders de ville.
    python tools/photos.py cache assets/textures      (paquets : numpy, scipy, pillow, requests)
Couleur : moyenne ramenée à un gris 0,5 (linéaire) — le shader multiplie par 2 × la teinte du bâtiment ou du sol.
Relief : RG normale, B occlusion, A rugosité. L'ordre des couches est celui de CityGenerator.WALL_LAYERS et GROUND_LAYERS."""
import concurrent.futures as cf, io, pathlib, sys, zipfile
import numpy as np, requests
from PIL import Image
from scipy.ndimage import gaussian_filter

# nom → (matière, saturation gardée)
WALLS = {"pierre": ("Concrete034", .35), "enduit": ("Plaster005", .3), "brique": ("Bricks074", .8), "beton": ("Concrete046", .3), "crepi": ("Plaster001", 0.), "bardage": ("CorrugatedSteel007A", 0.)}
GROUND = {"trottoir": ("Asphalt031", .4), "granit": ("Concrete034", .4), "paves": ("PavingStones150", .45), "herbe": ("Grass004", 1.), "terre": ("Gravel043", .6), "moellons": ("Bricks112B", .35),
    "ballast": ("Gravel022", .6), "parking": ("Road013A", .4), "ardoise": ("RoofingTiles003", .5), "tuile": ("RoofingTiles014B", 1.), "gravier": ("Gravel041", .5), "dalles": ("PavingStones128", .4)}
SINGLES = {k: v for k, v in (WALLS | GROUND).items() if k in ("pierre", "enduit", "brique", "beton", "crepi", "herbe", "ardoise", "tuile", "gravier")} | {"roche": ("Rock030", .6)} # une image par matière, pour Assets.surface
ROAD = {"bitume": ("Road012A", .3), "bitume_use": ("Road012C", .3)}


def fetch(cache: pathlib.Path, asset: str, res: str) -> dict:
    f = cache / f"{asset}_{res}.zip"
    if not f.exists():
        r = requests.get(f"https://ambientcg.com/get?file={asset}_{res}-JPG.zip", timeout=300)
        r.raise_for_status()
        f.write_bytes(r.content)
    out = {}
    with zipfile.ZipFile(f) as z:
        for n in z.namelist():
            for key in ("Color", "NormalDX", "AmbientOcclusion", "Roughness"):
                if n.endswith(f"_{key}.jpg"):
                    out[key] = Image.open(io.BytesIO(z.read(n))).convert("RGB")
    return out


def layer(maps: dict, keep: float, size: int) -> tuple:
    get = lambda k: np.asarray(maps[k].resize((size, size), Image.LANCZOS), dtype=np.float32) / 255
    c = get("Color") ** 2.2
    lum = (c @ np.array([.2126, .7152, .0722], dtype=np.float32))[..., None]
    c = lum + (c - lum) * keep
    c /= gaussian_filter(lum, (size / 9, size / 9, 0), mode="wrap") ** .85 # sans les grandes taches, qui trahissent la répétition
    c = c / c.mean(axis=(0, 1)) * .5 # gris moyen : la teinte vient entièrement du jeu
    c = np.clip(c, 0, 1) ** (1 / 2.2)
    n, one = get("NormalDX"), np.ones((size, size, 1), dtype=np.float32)
    ao = get("AmbientOcclusion")[..., :1] if "AmbientOcclusion" in maps else one
    n = np.concatenate([n[..., :2], ao, get("Roughness")[..., :1]], axis=-1)
    return (c * 255).round().astype(np.uint8), (n * 255).round().astype(np.uint8)


if __name__ == "__main__":
    cache, out = map(pathlib.Path, sys.argv[1:3])
    cache.mkdir(parents=True, exist_ok=True)
    for file, group, size in (("murs", WALLS, 2048), ("sols", GROUND, 1024), ("routes", ROAD, 2048), ("", SINGLES, 1024)):
        with cf.ThreadPoolExecutor(6) as ex:
            maps = list(ex.map(lambda v: fetch(cache, v[0], "2K" if size > 1024 else "1K"), group.values()))
        layers = [layer(m, v[1], size) for m, v in zip(maps, group.values())]
        if not file:
            for name, l in zip(group, layers):
                Image.fromarray(l[0]).save(out / f"{name}_c.png"); Image.fromarray(l[1]).save(out / f"{name}_n.png")
            continue
        for suffix, k in (("c", 0), ("n", 1)):
            Image.fromarray(np.concatenate([l[k] for l in layers])).save(out / f"{file}_{suffix}.png")
        print(file, len(layers), "couches")
