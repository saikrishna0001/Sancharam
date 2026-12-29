#!/usr/bin/env python3
"""Points the materials of every kit model (.glb under world/kits/, player/ and vehicles/) at the shared palette
materials (shared/materials/pal_*.tres) through Godot's import settings, so imported scenes
use the tuned project materials directly. Run after exporting new models from Blender,
then let Godot re-import (open the editor, or `godot --headless --path . --import`).

    python3 tools/link_kit_materials.py
"""
import json
import pathlib
import re
import struct

ROOT = pathlib.Path(__file__).resolve().parent.parent
MAT_DIR = ROOT / "shared" / "materials"
# The whole _subresources entry: one line as written here, or the several lines Godot writes when
# it saves the import settings (up to the next key=value line).
SUBRESOURCES = re.compile(r"^_subresources=.*?\n(?=[A-Za-z_][\w/]*=|\[|\Z)", re.M | re.S)


def glb_material_names(path: pathlib.Path) -> list[str]:
    data = path.read_bytes()
    magic, _version, _length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF":
        raise ValueError(f"{path} is not a .glb")
    chunk_len, chunk_type = struct.unpack_from("<II", data, 12)
    if chunk_type != 0x4E4F534A:  # "JSON"
        raise ValueError(f"{path}: first chunk is not JSON")
    gltf = json.loads(data[20:20 + chunk_len])
    return [m.get("name", "") for m in gltf.get("materials", [])]


def subresources(names: list[str]) -> str:
    mats = {}
    for name in names:
        key = name.split(".")[0]
        if (MAT_DIR / f"{key}.tres").exists():
            mats[name] = {"use_external/enabled": True,
                          "use_external/path": f"res://shared/materials/{key}.tres"}
        else:
            print(f"  warning: no shared material for '{name}'")
    body = ", ".join(
        f'"{n}": {{ "use_external/enabled": true, "use_external/path": "{v["use_external/path"]}" }}'
        for n, v in mats.items())
    return '_subresources={ "materials": { ' + body + " } }"


def main() -> None:
    for glb in sorted([*(ROOT / "world" / "kits").rglob("*.glb"), *(ROOT / "player").rglob("*.glb"),
                       *(ROOT / "vehicles").rglob("*.glb")]):
        imp = glb.with_suffix(".glb.import")
        if not imp.exists():
            print(f"skip {glb.relative_to(ROOT)} (not imported yet)")
            continue
        text = imp.read_text()
        line = subresources(glb_material_names(glb))
        if SUBRESOURCES.search(text):
            text = SUBRESOURCES.sub(lambda _m: line + "\n", text, count=1)
        else:
            text = text.replace("[params]\n", "[params]\n\n" + line + "\n", 1)
        imp.write_text(text)
        print(f"linked {glb.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
