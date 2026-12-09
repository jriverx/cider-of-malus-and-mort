"""Integrate delivered scenery without changing gameplay geometry."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import shutil
from PIL import Image, ImageChops, ImageEnhance

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/delivery/environments"
NAMES = {
    "Bosque Manzano Fondo": "forest_background", "Bosque Manzano Arboles": "forest_trees", "Bosque Manzano Piso 1": "forest_floor",
    "fondo madriguera del conejo": "burrow_background", "Piso madriguera del conejo": "burrow_floor", "Plataformas madriguera del conejo": "burrow_platforms",
    "Escalera": "burrow_ladder", "Ramas": "burrow_branches", "puerta rey": "royal_door", "Cuarto rey fondo": "royal_background",
    "Fonfo iglesia pared": "church_wall", "Iglesia fondo ventanas": "church_windows", "Piso Iglesia": "church_floor", "tela de araña delantera": "church_web",
    "iglesia entrada exterior": "church_exterior", "Iglesia escenario gefe final": "church_boss",
    "Fondo Jardin": "eden_background", "Muro lejano jardín": "eden_wall", "Piso Jardin": "eden_floor", "Plantas cercanas": "eden_plants", "entrada del jardín, Rejas": "eden_fence",
    "Fondo escenario 1": "blemios_open", "Arvboles secos blemios": "blemios_trees",
    "Fondo escenario 2": "blemios_arena", "Rocas Blemios": "blemios_rocks", "Piso Blemios": "blemios_floor_tile",
}
BACKGROUNDS = {
    "assets/environments/rabbit_burrow/forest/background.png": "forest",
    "assets/environments/rabbit_burrow/cave/background.png": "burrow",
    "assets/environments/rabbit_burrow/royal/copper_background.png": "royal",
    "assets/environments/church/backgrounds/nave.png": "church",
    "assets/environments/church/backgrounds/exterior.png": "church_exterior",
}
FLOORS = {
    "assets/environments/rabbit_burrow/forest/terrain/grass.png": "forest_floor",
    "assets/environments/rabbit_burrow/cave/terrain/edge.png": "burrow_floor",
    "assets/environments/eden_garden/terrain/edge.png": "eden_floor",
    "assets/environments/eden_garden/terrain/platform.png": "eden_floor",
}


def import_image(source, target, name):
    if name == "blemios_floor_tile":
        # One repeat of the supplied rock face, inside the opaque rows.
        with Image.open(source) as im:
            im.crop((20, 41, 2923, 281)).convert("RGB").resize((1536, 128), Image.Resampling.LANCZOS).save(target)
    else:
        shutil.copyfile(source, target)


def numbers(text):
    return [float(n) for n in re.findall(r"-?\d+(?:\.\d+)?", text)]


def build_tiles():
    # Cut to the visible ground face before sizing for the references.
    crops = {
        "forest_floor": (0, 50, 1920, 274),
        "burrow_floor": (0, 0, 1536, 215),
        "church_floor": (0, 175, 1536, 343),
        "eden_floor": (0, 565, 1920, 720),
    }
    for name, crop in crops.items():
        with Image.open(OUT / (name + ".png")) as im:
            im.crop(crop).convert("RGBA").resize((768, 128), Image.Resampling.LANCZOS).save(OUT / (name + "_tile.png"))
    with Image.open(OUT / "forest_floor.png") as im:
        im.crop((4625, 151, 4690, 265)).resize((160, 208), Image.Resampling.LANCZOS).save(OUT / "forest_water_tile.png")
        rock = im.crop((4290, 0, 4628, 146)).convert("RGBA")
        red, _, blue, alpha = rock.split()
        stone = ImageChops.subtract(blue, red).point(lambda p: 255 if p < 15 else 0)
        rock.putalpha(ImageChops.multiply(alpha, stone))
        rock.crop(rock.getbbox()).resize((320, 140), Image.Resampling.LANCZOS).save(OUT / "forest_pond_rock.png")
        soil = im.crop((488, 189, 1128, 274)).convert("RGB")
        ImageEnhance.Brightness(soil).enhance(0.33).save(OUT / "forest_soil.png")
    with Image.open(OUT / "burrow_platforms.png") as im:
        im.crop((2, 2, 370, 125)).resize((384, 128), Image.Resampling.LANCZOS).save(OUT / "burrow_platform_tile.png")
    with Image.open(OUT / "burrow_floor.png") as im:
        im.crop((280, 155, 485, 209)).save(OUT / "burrow_subsoil.png")
    with Image.open(OUT / "eden_background.png") as im:
        # Take leaf litter from the bottom of the forest image. The dark
        # fringe below the grass strip is too thin to texture tall banks.
        w, h = im.size
        soil = im.crop((int(w * .22), int(h * .90), int(w * .54), h)).convert("RGB")
        ImageEnhance.Brightness(soil).enhance(1.18).resize((640, 224), Image.Resampling.LANCZOS).save(OUT / "eden_subsoil.png")


def integrate_terrain(text, path):
    refs = {identifier: resource for resource, identifier in re.findall(r'\[ext_resource type="Texture2D" path="([^"]+)" id="([^"]+)"\]', text)}
    sections = re.split(r"(?=\[node )", text)
    additions = {}
    for i, block in enumerate(sections[1:], 1):
        header = block.splitlines()[0]
        match = re.search(r'texture = ExtResource\("([^"]+)"\)', block)
        resource = refs.get(match[1], "") if match else ""
        tile = None
        if resource.endswith("church/terrain/stone.png") and ("Floor" in header or "Ground" in header):
            tile = "church_floor_tile"
            region = re.search(r'region_rect = Rect2\(([^)]+)\)', block)
            scale = re.search(r'scale = Vector2\(([^)]+)\)', block)
            if region and scale:
                rect, factor = numbers(region[1]), numbers(scale[1])
                block = block.replace(scale[0], f'scale = Vector2({factor[0]:g}, {factor[1]*rect[3]/128:g})')
                block = block.replace(region[0], f'region_rect = Rect2(0, 0, {rect[2]:g}, 128)')
        if tile:
            identifier = "delivery_" + tile
            additions[identifier] = tile
            block = block.replace(match[0], f'texture = ExtResource("{identifier}")')
            sections[i] = block
    text = ''.join(sections)
    for identifier, tile in additions.items():
        if f'id="{identifier}"' not in text:
            pos = text.index('\n')+1
            text = text[:pos]+f'[ext_resource type="Texture2D" path="res://assets/delivery/environments/{tile}.png" id="{identifier}"]\n'+text[pos:]
    if path.name == "bosschamber.tscn": text = text.replace('theme = "church"', 'theme = "church_boss"')
    # Unused references still load textures and obsolete boss dependencies.
    text = re.sub(r'^\[ext_resource [^\n]* id="([^"]+)"\]\n', lambda m: m[0] if f'ExtResource("{m[1]}")' in text else '', text, flags=re.M)
    return text


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("delivery", type=Path)
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for source in (args.delivery / "Escenarios").rglob("*.png"):
        name = NAMES[source.stem]
        target = OUT / (name + ".png")
        import_image(source, target, name)
        manifest[name] = {"source": str(source.relative_to(args.delivery)), "sha256": hashlib.sha256(source.read_bytes()).hexdigest()}
    # Derive repeatable terrain caps from the supplied panoramic strips. The
    # untouched panoramas are kept above for the source correspondence.
    build_tiles()
    # Preserve the original ladder's repeat interval and gate atlas dimensions.
    with Image.open(OUT / "burrow_ladder.png") as im:
        im.resize((724, 1614), Image.Resampling.LANCZOS).save(OUT / "ladder_repeat.png")
    with Image.open(OUT / "royal_door.png") as im:
        im.resize((628, 1027), Image.Resampling.LANCZOS).save(OUT / "royal_door_leaf.png")
    changed = []
    for path in (ROOT / "scenes").rglob("*.tscn"):
        text = path.read_text(encoding="utf-8")
        original = text
        refs = {identifier: resource.removeprefix("res://") for resource, identifier in re.findall(r'\[ext_resource type="Texture2D" path="([^"]+)" id="([^"]+)"\]', text)}
        sections = re.split(r"(?=\[node )", text)
        needs_script = False
        for i in range(1, len(sections)):
            block = sections[i]
            if 'script = ExtResource("delivery_backdrop")' in block:
                continue
            match = re.search(r'texture = ExtResource\("([^"]+)"\)', block)
            resource = refs.get(match[1], "") if match else ""
            theme = BACKGROUNDS.get(resource)
            if path.name == "spectral_spider_arena.tscn" and block.startswith('[node name="Background" '): theme = "church_boss"
            if path.name in ["eden_garden.tscn", "eden_final_arena.tscn"] and block.startswith('[node name="Background" type='): theme = "eden"
            if not theme:
                if resource in FLOORS and 'type="Polygon2D"' in block:
                    uv = re.search(r'uv = PackedVector2Array\(([^)]+)\)', block)
                    if uv:
                        coords = numbers(uv[1]); ys = coords[1::2]; low, high = min(ys), max(ys)
                        for n in range(1, len(coords), 2): coords[n] = (coords[n] - low) / max(high - low, 1) * 128
                        block = block[:uv.start()] + 'uv = PackedVector2Array(' + ', '.join(f'{v:g}' for v in coords) + ')' + block[uv.end():]
                    sections[i] = block
                continue
            needs_script = True
            region = re.search(r'region_rect = Rect2\(([^)]+)\)', block)
            polygon = re.search(r'polygon = PackedVector2Array\(([^)]+)\)', block)
            if region:
                rect = numbers(region[1]); bounds = [0, 0, rect[2], rect[3]]
            elif polygon:
                points = numbers(polygon[1]); xs, ys = points[::2], points[1::2]
                bounds = [min(xs), min(ys), max(xs)-min(xs), max(ys)-min(ys)]
            else:
                texture = ROOT / resource
                w, h = Image.open(texture).size if texture.exists() else (1280,720)
                centered = 'centered = false' not in block
                bounds = [-w/2 if centered else 0, -h/2 if centered else 0, w, h]
            # Keep the original full-height extent for the lower garden route.
            if path.name == "eden_garden.tscn": bounds = [-64, -896, 9600, 2560]
            if path.name == "eden_final_arena.tscn": bounds = [-128, -720, 1536, 1344]
            lines = block.splitlines()
            lines[0] = re.sub(r'type="(?:Sprite2D|Polygon2D)"', 'type="Node2D"', lines[0])
            keep = [lines[0]] + [line for line in lines[1:] if line.startswith(('position =', 'scale =', 'z_index =', 'visible =', 'modulate =', 'metadata/'))]
            keep += ['script = ExtResource("delivery_backdrop")', f'theme = "{theme}"', 'bounds = Rect2(' + ', '.join(f'{v:g}' for v in bounds) + ')', '']
            sections[i] = '\n'.join(keep) + '\n'
        text = ''.join(sections)
        if needs_script and 'id="delivery_backdrop"' not in text:
            pos = text.index('\n') + 1
            text = text[:pos] + '[ext_resource type="Script" path="res://src/world/delivery_backdrop.gd" id="delivery_backdrop"]\n' + text[pos:]
        for old, new in FLOORS.items():
            text = text.replace(old, f"assets/delivery/environments/{new}_tile.png")
        text = text.replace('assets/environments/rabbit_burrow/props/ladder.png', 'assets/delivery/environments/ladder_repeat.png')
        # Obsolete overlaid furnishings would obscure the supplied royal room.
        text = re.sub(r'(\[node name="RoyalFurnishings"[^\n]+\]\n)', r'\1visible = false\n', text) if 'RoyalFurnishings' in text and 'visible = false\nposition = Vector2(0, 582.4)' not in text else text
        if path.name == "royal_door.tscn":
            if 'id="delivery_door"' not in text:
                text = text.replace('[sub_resource type="AtlasTexture" id="leaf"]\natlas = ExtResource("2_fydj2")\nregion = Rect2(314, 130, 628, 1027)', '[sub_resource type="AtlasTexture" id="leaf"]\natlas = ExtResource("delivery_door")\nregion = Rect2(0, 0, 628, 1027)')
                pos = text.index('\n') + 1
                text = text[:pos] + '[ext_resource type="Texture2D" path="res://assets/delivery/environments/royal_door_leaf.png" id="delivery_door"]\n' + text[pos:]
        text = integrate_terrain(text, path)
        if text != original:
            path.write_text(text, encoding="utf-8")
            changed.append(str(path.relative_to(ROOT)))
    manifest["integration"] = {"scenes": changed, "preserves_collision_geometry": True}
    (OUT / "sources.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print(f"Imported {len(NAMES)} scenery images; updated {len(changed)} scenes.")


if __name__ == "__main__":
    main()
