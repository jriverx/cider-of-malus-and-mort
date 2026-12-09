"""Build game-ready sprite sequences from the supplied animation delivery.

No artwork is generated. This is an asset import step: exterior matte removal,
canvas alignment, sizing and SpriteFrames construction. Originals stay untouched.
Requires Pillow. Run from any directory with VIDEOJUEGO as the argument.
"""
from pathlib import Path
from collections import Counter
import argparse
import hashlib
import json
import re
import statistics
import unicodedata
from PIL import Image, ImageChops, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/delivery/characters"
REPORT = {"characters": {}, "exceptions": []}


def key(text):
    return unicodedata.normalize("NFC", text).casefold()


def clear_matte(image):
    image = image.convert("RGBA")
    original_alpha = image.getchannel("A")
    corners = [image.getpixel(point) for point in [(0, 0), (image.width - 1, 0), (0, image.height - 1), (image.width - 1, image.height - 1)]]
    opaque_matte = sum(a > 220 and min(r, g, b) > 170 and max(r, g, b) - min(r, g, b) < 48 for r, g, b, a in corners) >= 2
    if not opaque_matte and original_alpha.getextrema()[0] < 255:
        return image
    # Flood only near-neutral exterior pixels. Enclosed eye/teeth highlights
    # remain opaque; a global white color key would remove those details.
    rgb = image.convert("RGB")
    red, green, blue = rgb.split()
    low = ImageChops.darker(ImageChops.darker(red, green), blue)
    high = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    neutral = ImageChops.subtract(high, low).point(lambda p: 255 if p < 48 else 0)
    bright = low.point(lambda p: 255 if p > 150 else 0)
    transparent = original_alpha.point(lambda a: 255 if a < 16 else 0)
    candidate = ImageChops.lighter(ImageChops.multiply(neutral, bright), transparent)
    mask = ImageOps.expand(candidate, border=1, fill=255)
    ImageDraw.floodfill(mask, (0, 0), 128, thresh=0)
    mask = mask.crop((1, 1, image.width + 1, image.height + 1))
    alpha = mask.point(lambda p: 0 if p == 128 else 255)
    image.putalpha(ImageChops.multiply(alpha, original_alpha))
    return image


def clear_trapped_matte(image, min_luma=110):
    # Gray matte can be trapped between limbs or painted beneath the feet.
    # The red shells, eyes and highlights are chromatic.
    red, green, blue = image.convert("RGB").split()
    low = ImageChops.darker(ImageChops.darker(red, green), blue)
    high = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    bright = low.point(lambda p: max(0, min(255, round((p - min_luma) * 255 / 55))))
    neutral = ImageChops.subtract(high, low).point(lambda p: max(0, min(255, round((70 - p) * 255 / 38))))
    matte = ImageChops.multiply(bright, neutral)
    image.putalpha(ImageChops.multiply(image.getchannel("A"), ImageChops.invert(matte)))
    return image


def frame_number(path):
    numbers = re.findall(r"\d+", path.stem)
    return int(numbers[0]) if numbers else None


def numbered_files(directory):
    result = {}
    for p in sorted(directory.glob("*.png")):
        n = frame_number(p)
        if n is None:
            continue
        previous = result.get(n)
        if previous is not None:
            REPORT["exceptions"].append({"kind": "duplicate_frame", "selected": str(p.relative_to(SOURCE)), "alternate": str(previous.relative_to(SOURCE))})
        result[n] = p
    return result


def load_sequence(directory):
    files = numbered_files(directory)
    gifs = sorted(directory.glob("*.gif"))
    references, durations = [], []
    if gifs:
        with Image.open(gifs[0]) as gif:
            for i in range(gif.n_frames):
                gif.seek(i)
                references.append(gif.convert("RGBA"))
                durations.append(max(0.02, gif.info.get("duration", 100) / 1000))
    count = max(max(files, default=0), len(references))
    if not count:
        files = {i + 1: p for i, p in enumerate(sorted(directory.glob("*.png")))}
        count = len(files)
    if not count:
        raise ValueError(f"Empty sequence: {directory}")
    frames, records = [], []
    for n in range(1, count + 1):
        if n in files:
            p = files[n]
            with Image.open(p) as im:
                frame = clear_matte(im)
            record = {"file": str(p.relative_to(SOURCE)), "sha256": hashlib.sha256(p.read_bytes()).hexdigest()}
        elif n <= len(references):
            frame = clear_matte(references[n - 1])
            record = {"file": str(gifs[0].relative_to(SOURCE)), "gif_frame": n - 1}
            REPORT["exceptions"].append({"kind": "missing_png_from_gif", **record})
        else:
            original = ORIGINALS.get(key(str(directory.relative_to(FINAL))))
            fallback = numbered_files(original).get(n) if original else None
            if fallback is None:
                raise ValueError(f"Missing frame {n}: {directory}")
            frame = clear_matte(Image.open(fallback))
            record = {"file": str(fallback.relative_to(SOURCE)), "fallback": True}
            REPORT["exceptions"].append({"kind": "missing_png_from_original", **record})
        frames.append(frame)
        records.append(record)
    durations = (durations + [0.1] * count)[:count]
    return frames, durations, records


def normalized_frames(frames, height, baseline=448, canvas=512, width_limit=464, register_feet=False, common_scale=None):
    # One affine transform per sequence, never independently recenter every pose.
    # Normalize differing source resolutions before measuring the sequence.
    normalized = []
    for im in frames:
        ratio = 512 / max(im.size)
        size = (max(1, round(im.width * ratio)), max(1, round(im.height * ratio)))
        norm = Image.new("RGBA", (512, 512))
        norm.alpha_composite(im.resize(size, Image.Resampling.LANCZOS), ((512 - size[0]) // 2, 0))
        normalized.append(norm)
    bounds = [im.getbbox() for im in normalized if im.getbbox()]
    if not bounds:
        raise ValueError("Sequence has no visible pixels")
    first = bounds[0]
    # Emerging plants deliberately start underground; size from their last pose.
    reference_height = max(b[3] - b[1] for b in bounds) if first[3] - first[1] < height * .4 else first[3] - first[1]
    union_width = max(b[2] for b in bounds) - min(b[0] for b in bounds)
    scale = common_scale if common_scale is not None else min(height / max(reference_height, 1), width_limit / max(union_width, 1))
    center = (first[0] + first[2]) / 2
    floor = statistics.median(b[3] for b in bounds)
    result = []
    for frame in normalized:
        size = (max(1, round(512 * scale)), max(1, round(512 * scale)))
        resized = frame.resize(size, Image.Resampling.LANCZOS)
        image = Image.new("RGBA", (canvas, canvas))
        frame_bounds = frame.getbbox()
        foot = frame_bounds[3] if register_feet and frame_bounds else floor
        image.alpha_composite(resized, (round(canvas / 2 - center * scale), round(baseline - foot * scale)))
        result.append(image)
    return result

def align_ground_contact(frame, baseline):
    # Ignore the faint matte around the artwork when measuring ground contact.
    alpha = frame.getchannel("A")
    contact = alpha.point(lambda opacity: 255 if opacity >= 96 else 0).getbbox()
    if not contact or contact[3] == baseline:
        return frame
    aligned = Image.new("RGBA", frame.size)
    aligned.alpha_composite(frame, (0, baseline - contact[3]))
    return aligned


def normalize_elizabeth(frames, clip):
    # The smaller source sheets share a 315 px upright body and origin.
    # Walk and run were delivered on larger artwork even after canvas padding.
    factor = {"walk": .75, "run": .83}.get(clip, 1.0)
    source_feet = 459 if clip in {"walk", "run"} else 452 if clip in {"attack", "attack_start", "attack_end"} else 444
    result = []
    for image in frames:
        if image.size != (512, 512): image = ImageOps.pad(image, (512, 512), Image.Resampling.LANCZOS)
        image = ImageOps.mirror(image)
        size = round(512 * factor)
        canvas = Image.new("RGBA", (512, 512))
        canvas.alpha_composite(image.resize((size, size), Image.Resampling.LANCZOS),
                               (round(256 - 256 * factor), round(448 - source_feet * factor)))
        result.append(canvas)
    return result


def read_resource(path):
    if not path.exists():
        return {}
    text = path.read_text(encoding="utf-8")
    refs = {identifier: resource for resource, identifier in re.findall(r'\[ext_resource type="Texture2D" path="([^"]+)" id="([^"]+)"\]', text)}
    data = text.split("animations =", 1)[1].strip()
    data = re.sub(r'ExtResource\("([^"]+)"\)', lambda m: json.dumps(refs[m[1]]), data)
    data = data.replace('&"', '"')
    data = re.sub(r",\s*([\]}])", r"\1", data)
    return {a["name"]: a for a in json.loads(data)}


def write_resource(path, animations):
    textures = sorted({frame["texture"] for a in animations.values() for frame in a["frames"]})
    ids = {texture: f"t{i}" for i, texture in enumerate(textures)}
    lines = ['[gd_resource type="SpriteFrames" format=3]', ""]
    lines += [f'[ext_resource type="Texture2D" path="{p}" id="{ids[p]}"]' for p in textures]
    lines += ["", "[resource]", "animations = ["]
    for name, a in animations.items():
        frames = ", ".join(f'{{"duration": {f["duration"]}, "texture": ExtResource("{ids[f["texture"]]}")}}' for f in a["frames"])
        lines.append(f'{{"name": &"{name}", "loop": {str(a["loop"]).lower()}, "speed": {a["speed"]}, "frames": [{frames}]}},')
    lines[-1] = lines[-1].removesuffix(",")
    lines.append("]")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


LOOPS = {"idle", "walk", "run", "fly", "roll", "crouch_idle", "crawl", "climb", "climb_idle", "hover", "rest", "watch_left", "alert_idle"}

# The detached drawings on the release exposures become moving sprites.
PROJECTILES = {
    "fish_man": (4, (12, 116, 84, 168), {4: (12, 116, 84, 168)}),
    "eye_flower": (4, (14, 250, 153, 331), {
        3: (0, 250, 130, 333), 4: (14, 250, 153, 331),
        5: (14, 250, 155, 333), 6: (14, 250, 83, 331),
    }),
    "dark_lord": (4, (110, 252, 276, 352), {
        4: (110, 252, 278, 352), 5: (72, 252, 196, 352),
    }),
}

MANDRAKE_POSES = {
    "warn": ("emerge", [0, 1]), "hover": ("emerge", [6, 7, 8]),
    "tired": ("hurt", [5, 6, 7]), "hurt_buried": ("bury", [7, 8]),
    "hurt_exposed": "hurt", "defeat_buried": ("bury", [6, 7, 8]),
    "defeat_exposed": "hurt",
}
HOPPING_MANDRAKE_POSES = {
    "jump": ("emerge", [6, 7, 8]), "fall": ("scream", [7, 6, 5]),
    "land": ("bury", [0, 1, 2]), "defeat_air": ("hurt", [2, 3, 4, 5]),
    "defeat_land": ("bury", [3, 4, 5, 6, 7, 8]),
}

# The airborne drawings move the hind legs across the source canvas while the
# pelvis drifts. Register the pelvis to the animated body instead of putting
# every dangling toe on the same line. Offsets are in the 768 px game canvas.
HARE_JUMP_OFFSETS = {
    "jump": [(-6, 0), (-18, 18), (-20, 30), (-25, -48), (-29, -75)],
    "fall": [(0, -74), (-1, -19), (28, -2), (95, 22), (105, 0)],
    "land": [(30, 0), (18, 0), (0, 0), (-6, 0), (-3, 0)],
}


def register_hare_jump(frames, label):
    offsets = HARE_JUMP_OFFSETS[label]
    if len(frames) != len(offsets):
        raise ValueError(f"Expected {len(offsets)} hare {label} poses, got {len(frames)}")
    registered = []
    for frame, offset in zip(frames, offsets):
        sprite = Image.new("RGBA", frame.size)
        sprite.alpha_composite(frame, offset)
        registered.append(sprite)
    return registered


def assemble_hare_jump(animations):
    landing = animations["land"]["frames"][:len(HARE_JUMP_OFFSETS["land"])]
    standing = animations["idle"]["frames"][0]
    crouch = animations["crouch"]["frames"]
    # Lower through the existing landing poses in reverse before the takeoff.
    prepare = [standing, *reversed(landing[2:]), crouch[1], crouch[4], crouch[-1]]
    animations["jump_prepare"] = {
        "name": "jump_prepare", "loop": False, "speed": 100.0,
        "frames": [{**frame, "duration": time} for frame, time in zip(prepare, [6, 7, 8, 9, 10, 14, 18])],
    }
    animations["land"]["frames"] = [*landing, {**standing, "duration": 10.0}]


def build(name, source_name, target_resource, height, mapping=None, aliases=None, overrides=None, canvas=512, baseline=448):
    if ONLY and name not in ONLY:
        return
    source = next(p for p in FINAL.rglob("*") if p.is_dir() and key(p.name) == key(source_name))
    target = ROOT / target_resource
    animations = read_resource(target)
    mapping, aliases, overrides = mapping or {}, aliases or {}, overrides or {}
    record = {"source": str(source.relative_to(SOURCE)), "resource": target.relative_to(ROOT).as_posix(), "animations": {}}
    for directory in sorted(source.rglob("*")):
        if not directory.is_dir() or not list(directory.glob("*.png")):
            continue
        label = mapping.get(directory.name, directory.name.lower().replace(" ", "_"))
        if label is None:
            continue
        frames, durations, origins = load_sequence(directory)
        clip_height = overrides.get(label, height)
        # The hare sheets share the same proportions as idle. Calibrating to
        # each clip's silhouette makes folded ears and crouches scale up.
        register_feet = (name in {"arachnid_medium", "hare_king", "burrow_rabbit"}
                         or name == "rabbit" and label in {"idle", "defeat", "land"}
                         or name == "rabbit_statue" and label in {"attack", "jump_land"})
        common_scale = {"hare_king": 1.2, "arachnid_medium": 0.80}.get(name)
        if name == "arachnid_medium":
            # The abdomen was drawn larger in the damage and defeat sheets.
            common_scale = {"hurt": 0.73, "defeat": 0.72}.get(label, common_scale)
        if name in {"rabbit", "rabbit_statue"}:
            frames = [clear_trapped_matte(frame) for frame in frames]
        if name == "pillbug":
            frames = [clear_trapped_matte(frame, 64) for frame in frames]
        if name == "elizabeth":
            prepared = normalize_elizabeth(frames, label)
        else:
            prepared = normalized_frames(frames, clip_height, baseline, canvas, canvas - 32,
                                         register_feet, common_scale=common_scale)
        if name in {"fish_man", "spider_queen", "dark_lord"} and label == "defeat":
            prepared = [align_ground_contact(frame, baseline) for frame in prepared]
        if name == "hare_king" and label in HARE_JUMP_OFFSETS:
            prepared = register_hare_jump(prepared, label)
        if label == "attack" and name in PROJECTILES:
            frame, rectangle, masks = PROJECTILES[name]
            shot = prepared[frame].crop(rectangle)
            (OUT / name).mkdir(parents=True, exist_ok=True)
            shot.crop(shot.getbbox()).save(OUT / name / "projectile.png")
            for index, mask in masks.items():
                prepared[index].paste((0, 0, 0, 0), mask)
        exported = []
        for i, frame in enumerate(prepared):
            destination = OUT / name / label / f"{i:02}.png"
            destination.parent.mkdir(parents=True, exist_ok=True)
            frame.save(destination)
            exported.append({"duration": round(durations[i] * 100, 3), "texture": "res://" + destination.relative_to(ROOT).as_posix()})
        animations[label] = {"name": label, "loop": label in LOOPS, "speed": 100.0, "frames": exported}
        record["animations"][label] = origins
    for name_alias, definition in aliases.items():
        source_clip, selection = definition if isinstance(definition, tuple) else (definition, None)
        if source_clip not in animations:
            raise ValueError(f"Missing alias source: {name}/{name_alias} -> {source_clip}")
        original = animations[source_clip]
        frames = original["frames"]
        if selection is not None:
            frames = [frames[i] for i in selection if -len(frames) <= i < len(frames)]
        if not frames:
            raise ValueError(f"Empty alias {name}/{name_alias}")
        animations[name_alias] = {**original, "name": name_alias, "loop": name_alias in LOOPS, "frames": frames}
        record["animations"][name_alias] = {"alias": source_clip, "selection": selection}
    if name == "hare_king":
        assemble_hare_jump(animations)
    write_resource(target, animations)
    REPORT["characters"][name] = record
    (OUT / "sources.json").write_text(json.dumps(REPORT, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"{name}: {len(record['animations'])} imported clips", flush=True)


def main():
    global SOURCE, FINAL, ORIGINALS, ONLY
    parser = argparse.ArgumentParser()
    parser.add_argument("delivery", type=Path)
    parser.add_argument("--only", nargs="*")
    args = parser.parse_args()
    SOURCE = args.delivery
    ONLY = args.only
    if (OUT / "sources.json").exists():
        REPORT.update(json.loads((OUT / "sources.json").read_text(encoding="utf-8")))
    FINAL = SOURCE / "Assets correcciones FINALES"
    ORIGINALS = {key(str(p.relative_to(SOURCE / "Assets"))): p for p in (SOURCE / "Assets").rglob("*") if p.is_dir()}
    build("elizabeth", "Elizabeth", "assets/characters/elizabeth/elizabeth_frames.tres", 315,
          {"JUMP_LAND": "land"})
    if not ONLY or "elizabeth" in ONLY:
        from assemble_elizabeth_poses import assemble_resources
        assemble_resources(read_resource, write_resource)
    build("pillbug", "Bicho bola", "assets/enemies/pillbug/pillbug_frames.tres", 110,
          {"CURL UP": "curl"}, {"idle": ("walk", [0]), "alert": ("curl", [0, 1]), "brake": ("roll", [6, 7]), "uncurl": ("curl", list(range(7, -1, -1))), "fall": ("roll", [0]), "hurt_air": "hurt", "defeat_air": "defeat", "defeat_land": ("defeat", [6, 7])})
    build("rabbit", "CONEJO MALO 1", "assets/enemies/rabbit/rabbit_frames.tres", 165,
          {"CROUCH": "prepare"}, {"hurt_air": "hurt", "defeat_air": "defeat"},
          {"prepare": 165, "fall": 136, "land": 144, "jump": 142, "hurt": 162, "defeat": 165}, baseline=455)
    build("rabbit_statue", "CONEJO PIEDRA", "assets/enemies/rabbit_statue/statue_frames.tres", 400,
          {"JUMP AND LAND": "jump_land"}, {"idle": ("attack", [0]), "small_prepare": ("jump_land", [0, 1]), "small_jump": ("jump_land", [2, 3, 4]), "small_land": ("jump_land", [5, 6, 7]), "charge": ("attack", [0, 1, 2]), "big_jump": ("attack", [3, 4, 5]), "recover": ("jump_land", [5, 6, 7]), "fall": ("jump_land", [4])})
    for name in ["mandrake", "mandrake_aggressive"]:
        build(name, "Mandragora", f"assets/enemies/{name}/mandrake_frames.tres", 245,
              {"MANDRAGORA BUENA": "buried" if name == "mandrake" else None,
               "MANDRAGORA MALA SUELO": "buried" if name == "mandrake_aggressive" else None, "RETREAT": "bury"},
              MANDRAKE_POSES if name == "mandrake" else MANDRAKE_POSES | HOPPING_MANDRAKE_POSES,
              {"buried": 112})
    build("burrow_rabbit", "Conejo bueno (tienda)", "assets/npcs/burrow_rabbit/balanced/frames.tres", 326, aliases={"greet": "talk"}, baseline=455)
    build("arachnid_medium", "ARAÑA MEDIANA", "assets/enemies/arachnid_medium/arachnid_frames.tres", 196,
          aliases={"prepare": ("jump", [0, 1]), "fall": ("jump", [4, 5]), "land": ("jump", [6, 7]), "defeat_air": "defeat"})
    build("devil_fly", "CABALLO DEL DIABLO", "assets/enemies/devil_fly/devil_fly_frames.tres", 315,
          aliases={"windup": ("attack", [0, 1]), "sting": ("attack", [2, 3, 4]), "recover": ("attack", [5, 6, 7]), "defeat_air": "defeat"}, baseline=412)
    build("orange_moth", "POLILLA", "assets/enemies/orange_moth/moth_frames.tres", 350,
          aliases={"defeat_air": "defeat"}, baseline=460)
    build("blemio_limb_thrower", "BLEMIO MINI", "assets/enemies/blemio_limb_thrower/frames.tres", 255,
          aliases={"windup": ("attack", [0, 1]), "throw": ("attack", [2, 3, 4]), "regrow": ("attack", [5, 6, 7]), "fall": ("idle", [0]), "hurt_air": "hurt", "defeat_air": "defeat", "fall_missing": ("attack", [4]), "defeat_missing": "defeat", "defeat_air_missing": "defeat"})
    build("fish_man", "HOMBRE PEZ", "assets/delivery/characters/fish_man/frames.tres", 400,
          aliases={"prepare": ("attack", [0, 1]), "release": ("attack", [2, 3, 4]), "recover": ("attack", [5, 6, 7]), "fall": ("idle", [0]), "hurt_air": "hurt", "defeat_air": "defeat"})
    build("eden_specter", "ESPIRITU", "assets/enemies/eden_specter/frames.tres", 320,
          aliases={"prepare": ("attack", [0, 1]), "charge": ("attack", [2, 3, 4]), "brake": ("attack", [5, 6, 7]), "rest": "idle"})
    build("eden_mushroom", "HONGUITO", "assets/enemies/eden_mushroom/frames.tres", 196,
          aliases={"compress": ("attack", [0, 1]), "launch": ("attack", [2]), "air": ("attack", [3, 4]), "land": ("attack", [5, 6, 7]), "rest": "idle"})
    build("eye_flower", "FLOR CON UN OJO", "assets/delivery/characters/eye_flower/frames.tres", 420,
          {"IDLE OBSERVANDO A LA IZQUIERDA": "watch_left"}, {"prepare": ("attack", [0, 1, 2]), "release": ("attack", [3, 4]), "recover": ("attack", [5, 6, 7]), "rest": "idle"})
    for name, source in [("hare_king", "Rey Conejo"), ("tall_blemio", "BLEMIO BOSS"), ("spider_queen", "REINA ARAÑA"), ("dark_lord", "SEÑOR OSCURO")]:
        build(name, source, f"assets/delivery/characters/{name}/frames.tres", 560,
              {"ATTACK SCRATCH": "scratch", "CROUCH": "crouch", "Respiración de frente": "alert_idle"},
              canvas=768, baseline=700, overrides={"crouch": 330})
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "sources.json").write_text(json.dumps(REPORT, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Imported {len(REPORT['characters'])} characters; recorded {len(REPORT['exceptions'])} source exceptions.")


if __name__ == "__main__":
    main()
