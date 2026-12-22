"""Writes Godot import settings for the city's 3D textures (assets/textures,
assets/real): mipmaps and VRAM compression (ETC2/ASTC on phones), normal
maps marked as such; sky panoramas without mipmaps. Keeps each file's uid.
Run after adding textures, then let Godot import (godot --headless --import).

    python3 city/tools/import_settings.py
"""
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def write(path: str) -> None:
    res = "res://" + os.path.relpath(path, ROOT).replace(os.sep, "/")
    name = os.path.basename(path)
    normal = "_nor." in name
    sky = name.startswith("sky_")
    # normal and AO/roughness maps are fine at half size on a phone
    small = name.endswith(("_nor.jpg", "_arm.jpg"))
    # the facade kit's relief and masks at half the size of its colours
    limit = 1024 if name in ("facade_detail.png", "facade_mask.png") else (512 if small else 0)
    uid = ""
    if os.path.exists(path + ".import"):
        m = re.search(r'^uid="([^"]+)"', open(path + ".import").read(), re.M)
        if m:
            uid = f'uid="{m.group(1)}"\n'
    with open(path + ".import", "w") as f:
        f.write(
            f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n{uid}\n[deps]\n\n'
            f'source_file="{res}"\n\n[params]\n\n'
            "compress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\n"
            f"compress/hdr_compression=1\ncompress/normal_map={1 if normal else 2}\ncompress/channel_pack=0\n"
            f"mipmaps/generate={'false' if sky else 'true'}\nmipmaps/limit=-1\nroughness/mode=0\n"
            'roughness/src_normal=""\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\n'
            "process/normal_map_invert_y=false\nprocess/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\n"
            f"process/size_limit={limit}\ndetect_3d/compress_to=0\n"
        )


def write_map(path: str) -> None:
    """A city map's paint: kept exactly (no lossy compression, no mipmaps)."""
    res = "res://" + os.path.relpath(path, ROOT).replace(os.sep, "/")
    uid = ""
    if os.path.exists(path + ".import"):
        m = re.search(r'^uid="([^"]+)"', open(path + ".import").read(), re.M)
        if m:
            uid = f'uid="{m.group(1)}"\n'
    with open(path + ".import", "w") as f:
        f.write(
            f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n{uid}\n[deps]\n\n'
            f'source_file="{res}"\n\n[params]\n\n'
            "compress/mode=0\ncompress/high_quality=false\ncompress/lossy_quality=0.7\n"
            "compress/hdr_compression=1\ncompress/normal_map=2\ncompress/channel_pack=0\n"
            'mipmaps/generate=false\nmipmaps/limit=-1\nroughness/mode=0\nroughness/src_normal=""\n'
            "process/fix_alpha_border=false\nprocess/premult_alpha=false\nprocess/normal_map_invert_y=false\n"
            "process/hdr_as_srgb=false\nprocess/hdr_clamp_exposure=false\nprocess/size_limit=0\ndetect_3d/compress_to=0\n"
        )


if __name__ == "__main__":
    maps = os.path.join(ROOT, "assets", "maps")
    for city in sorted(os.listdir(maps)) if os.path.isdir(maps) else []:
        for fn in ("paint.png", "cover.png", "lamps.png"):
            if os.path.exists(os.path.join(maps, city, fn)):
                write_map(os.path.join(maps, city, fn))
    n = 0
    for folder in ("assets/textures", "assets/real"):
        for fn in sorted(os.listdir(os.path.join(ROOT, folder))):
            if fn.endswith((".png", ".jpg")):
                write(os.path.join(ROOT, folder, fn))
                n += 1
    print("import settings for", n, "textures")
