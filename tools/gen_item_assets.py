#!/usr/bin/env python3
"""Собирает src/shared/Items/Assets.luau из assets/items_manifest.json (иконки и модели вещей, загруженные в Roblox).
Запуск: python3 tools/gen_item_assets.py   (без аргументов). Ключи манифеста "редкость/вещь" сопоставляются с каталогом src/shared/Items/Config.luau.
У компаса модель из старого прототипа (в папке моделей его нет), её id вшит ниже."""
import json, re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "assets" / "items_manifest.json"
OUT = ROOT / "src" / "shared" / "Items" / "Assets.luau"
CATALOG = ROOT / "src" / "shared" / "Items" / "Config.luau"

ALIASES = {"theheartsea": "heartsea", "photocamera": "camera", "ancho": "anchor", "compas": "compass", "lifepreserver": "lifepreserver"}
COMPASS = [  # старые модель и текстуры по качествам 1..5
    ("rbxassetid://118447388998531", "rbxassetid://121487806472170"),
    ("rbxassetid://118447388998531", "rbxassetid://103740054993911"),
    ("rbxassetid://118447388998531", "rbxassetid://113331899647494"),
    ("rbxassetid://118447388998531", "rbxassetid://82213260814935"),
    ("rbxassetid://118447388998531", "rbxassetid://70520247425622"),
]
COMPASS_SIZE = [151.33, 190.34, 40.09]


def norm(s):
    s = s.lower().replace("_", "")
    return ALIASES.get(s, s)


def catalog_keys():
    keys = re.findall(r'key = "([a-z_]+)"', CATALOG.read_text(encoding="utf-8"))
    return {norm(k): k for k in keys}


def main():
    if not MANIFEST.exists():
        sys.exit("нет " + str(MANIFEST))
    m = json.loads(MANIFEST.read_text(encoding="utf-8"))
    keys = catalog_keys()
    icons, models, skipped = {}, {}, []
    for k, v in m.get("icons", {}).items():
        item = keys.get(norm(k.split("/")[-1]))
        (icons.__setitem__(item, v) if item else skipped.append("icon " + k))
    for k, byq in m.get("models", {}).items():
        item = keys.get(norm(k.split("/")[-1]))
        if not item:
            skipped.append("model " + k)
            continue
        models[item] = {int(q): d for q, d in byq.items() if d.get("mesh") and d.get("color")}
    if "compass" not in models:
        models["compass"] = {q + 1: {"mesh": a, "color": b, "size": COMPASS_SIZE} for q, (a, b) in enumerate(COMPASS)}

    lines = [
        "-- Ассеты вещей: иконки окон и 3D-модели по качеству. Файл собирает tools/gen_item_assets.py из assets/items_manifest.json (загрузка в Roblox); не править руками.",
        "-- models[key][q] = { mesh, color, size {x,y,z} в студах меша }; у вещи без записи в игре стоит значок X.",
        "return {",
        "\ticons = {",
    ]
    for key in sorted(icons):
        lines.append(f'\t\t{key} = "{icons[key]}",')
    lines += ["\t},", "\tmodels = {"]
    for key in sorted(models):
        lines.append(f"\t\t{key} = {{")
        for q in sorted(models[key]):
            d = models[key][q]
            size = ", ".join(str(round(x, 3)) for x in d.get("size", [100, 100, 100]))
            lines.append(f'\t\t\t[{q}] = {{ mesh = "{d["mesh"]}", color = "{d["color"]}", size = {{ {size} }} }},')
        lines.append("\t\t},")
    lines += ["\t},", "}", ""]
    OUT.write_text("\n".join(lines), encoding="utf-8")
    print(f"иконок {len(icons)}, вещей с моделями {len(models)}, пропущено {len(skipped)}", *skipped, sep="\n  ")


main()
