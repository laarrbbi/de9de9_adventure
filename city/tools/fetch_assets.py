"""Downloads the free (CC0) photo textures and skies De9De9 City uses, from
Poly Haven (polyhaven.com). Run once; the files land in a download folder and
tools/prepare_assets.py turns them into the game's textures.

    python3 tools/fetch_assets.py /tmp/ph/raw
"""
import json
import os
import sys
import urllib.request

API = "https://api.polyhaven.com/files/"

# name in the game: Poly Haven texture
TEXTURES = {
    "asphalt": "asphalt_04",
    "pavers": "concrete_pavement_02",   # the pavements' square slabs
    "checker": "square_tiles_03",       # and their small two-tone tiles
    "sidewalk": "concrete_pavement",
    "promenade": "pavement_03",
    "plaza": "marble_01",
    "plaza_dark": "granite_tile",
    "tiles": "floor_tiles_08",
    "cobble": "cobblestone_floor_07",
    "plaster": "painted_plaster_wall",
    "plaster_dirty": "white_plaster_02",
    "stucco": "white_stucco",
    "whitewash": "white_rough_plaster",
    "sandstone": "white_sandstone_blocks_02",
    "stone_bricks": "white_sandstone_bricks",
    "concrete": "plastered_wall_03",
    "roof_tiles": "clay_roof_tiles_02",
    "sand": "coast_sand_01",
    "rock": "rock_face",
    "rock_dark": "rock_wall_08",
    "grass": "leafy_grass",
    "bark": "bark_brown_02",
}
MAPS = {"diff": "Diffuse", "nor": "nor_gl", "arm": "arm"}

# The sky through the day: one place photographed at each hour
# (Qwantani), with Kloofendal's clouds at midday and
# a clear moonlit night (its moon is drawn by the game).
SKIES = {
    "morning": "qwantani_morning_puresky",
    "noon": "kloofendal_48d_partly_cloudy_puresky",
    "afternoon": "kloofendal_38d_partly_cloudy_puresky",
    "late": "qwantani_late_afternoon_puresky",
    "sunset": "qwantani_sunset_puresky",
    "dusk": "qwantani_dusk_2_puresky",
    "night": "qwantani_moonrise_puresky",
}


def get(url: str, path: str) -> None:
    if os.path.exists(path):
        return
    req = urllib.request.Request(url, headers={"User-Agent": "de9de9-city-assets"})
    with urllib.request.urlopen(req, timeout=120) as r, open(path, "wb") as f:
        f.write(r.read())
    print("got", path)


def files(asset: str) -> dict:
    req = urllib.request.Request(API + asset, headers={"User-Agent": "de9de9-city-assets"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


def main() -> None:
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/ph/raw"
    os.makedirs(out, exist_ok=True)
    for name, asset in TEXTURES.items():
        info = files(asset)
        for short, key in MAPS.items():
            get(info[key]["1k"]["jpg"]["url"], os.path.join(out, f"{name}_{short}.jpg"))
    for name, asset in SKIES.items():
        info = files(asset)
        get(info["hdri"]["2k"]["hdr"]["url"], os.path.join(out, f"sky_{name}.hdr"))


if __name__ == "__main__":
    main()
