"""Télécharge les extraits BD TOPO® de l'IGN (Licence Ouverte 2.0) des dix zones du jeu, en cache local.
Usage : cities_fetch.py dossier_cache [ville...]"""
import gzip, json, pathlib, sys, time
from concurrent.futures import ThreadPoolExecutor
import requests

WFS = "https://data.geopf.fr/wfs/ows"
PAGE = 5000
# Emprises en Lambert 93 : x min, y min, x max, y max
AREAS = {
    "nantes": (353550, 6687550, 356350, 6690350),
    "paris": (647700, 6860150, 653800, 6865650),
    "bordeaux": (416900, 6421300, 419800, 6424800),
    "marseille": (891000, 6243900, 895400, 6249300),
    "lyon": (841200, 6516300, 844300, 6521000),
    "nantes_nord": (352800, 6693300, 358400, 6695500),
    "saint_denis": (652500, 6868900, 656700, 6871600),
    "merignac": (410700, 6421200, 412900, 6423200),
    "marseille_nord": (888800, 6252900, 892400, 6255500),
    "lyon_est": (847200, 6520900, 849900, 6523300),
}
LAYERS = {
    "batiment": "nature,usage_1,construction_legere,hauteur,nombre_d_etages,materiaux_de_la_toiture,date_d_apparition,nombre_de_logements,altitude_minimale_sol,altitude_minimale_toit,altitude_maximale_toit",
    "troncon_de_route": "nature,importance,fictif,position_par_rapport_au_sol,nombre_de_voies,largeur_de_chaussee,sens_de_circulation,acces_vehicule_leger,nom_voie_ban_gauche,cpx_numero",
    "surface_hydrographique": "nature,position_par_rapport_au_sol", "zone_de_vegetation": "nature", "terrain_de_sport": "nature",
    "troncon_de_voie_ferree": "nature,position_par_rapport_au_sol,nombre_de_voies", "limite_terre_mer": "", "cimetiere": "nature",
    "zone_d_activite_ou_d_interet": "nature,toponyme", "zone_d_habitation": "nature,toponyme,importance", "construction_surfacique": "nature,toponyme",
    "construction_lineaire": "nature,toponyme", "equipement_de_transport": "nature", "commune": "nom_officiel", "arrondissement_municipal": "nom_officiel", "haie": "",
}


def get(params: dict) -> dict:
    for attempt in range(5):
        try:
            r = requests.get(WFS, params=params, timeout=120)
            r.raise_for_status()
            return r.json()
        except (requests.RequestException, ValueError):
            if attempt == 4:
                raise
            time.sleep(2 ** attempt)
    raise AssertionError


def fetch(job: tuple) -> str:
    cache, city, layer = job
    out = cache / city / f"{layer}.json.gz"
    if out.exists():
        return f"{city}/{layer} en cache"
    x0, y0, x1, y1 = AREAS[city]
    m = 60 # marge : bâtiments et rues à cheval sur le bord
    feats: list = []
    while True:
        page = get({"SERVICE": "WFS", "VERSION": "2.0.0", "REQUEST": "GetFeature", "TYPENAMES": f"BDTOPO_V3:{layer}", "OUTPUTFORMAT": "application/json",
            "SRSNAME": "EPSG:2154", "COUNT": PAGE, "STARTINDEX": len(feats), "SORTBY": "cleabs", "PROPERTYNAME": ",".join(filter(None, ["geometrie", LAYERS[layer]])),
            "BBOX": f"{x0 - m},{y0 - m},{x1 + m},{y1 + m},EPSG:2154"})["features"]
        feats += [{"g": f["geometry"], "p": {k: v for k, v in f["properties"].items() if v is not None}} for f in page]
        if len(page) < PAGE:
            break
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(gzip.compress(json.dumps(feats).encode()))
    return f"{city}/{layer} {len(feats)}"


if __name__ == "__main__":
    cache = pathlib.Path(sys.argv[1])
    with ThreadPoolExecutor(6) as ex:
        for line in ex.map(fetch, [(cache, c, l) for c in (sys.argv[2:] or AREAS) for l in LAYERS]):
            print(line, flush=True)
