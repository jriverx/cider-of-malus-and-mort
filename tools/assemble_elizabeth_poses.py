"""Register the supplemental sprite sheets and assemble every Elizabeth skin."""

import argparse
from math import hypot
from pathlib import Path
from struct import iter_unpack

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SPRITES = ROOT / "assets/delivery/characters/elizabeth"
LIBRARIES = ROOT / "assets/characters/elizabeth"

# Seeds inside each figure in the two generated sheets. The heights below
# anchor the art to the standing collision origin or to the water line.
POSES = [
    ("idle", 123, 170, 448), ("idle_unarmed", 391, 170, 448),
    ("look_up", 660, 170, 448), ("recover_kneel", 960, 260, 448),
    ("water_entry", 115, 568, 490), ("swim_reach", 410, 550, 478),
    ("swim_pull", 680, 560, 480), ("float", 955, 530, 505),
    ("water_exit", 115, 951, 468), ("pound_fall", 390, 887, 451),
    ("pound_impact", 672, 947, 453), ("pound_rise", 941, 925, 448),
    ("cast", 130, 1268, 448), ("cast_unarmed", 389, 1260, 448),
    ("cast_air", 661, 1230, 449), ("light", 938, 1265, 448),
]
MORE_POSES = [
    ("swim_over", 330, 143, 481), ("swim_kick", 786, 139, 481),
    ("swim_push", 1290, 157, 484), ("cast_prepare", 267, 420, 448),
    ("cast_air_unarmed", 755, 424, 447), ("recover_sit", 1262, 515, 448),
    ("recover_rise", 255, 867, 448), ("light_prepare", 734, 816, 448),
    ("pound_prepare", 1277, 766, 450),
]

# Blade base and tip on the normalized poses, after mirroring and registration.
BLADE_GUIDES = {
    "idle": ((229, 313), (143, 419)),
    "look_up": ((231, 312), (147, 426)),
    "light": ((227, 320), (150, 433)),
    "cast": ((259, 323), (191, 442)),
    "cast_air": ((293, 292), (226, 392)),
    "light_prepare": ((240, 311), (126, 444)),
    "pound_prepare": ((209, 263), (209, 442)),
    "pound_fall": ((218, 268), (218, 420)),
    "pound_impact": ((197, 334), (197, 453)),
    "pound_rise": ((262, 332), (189, 444)),
}


def match_costume_colors(sprite):
    # The delivered attack and walk sheets have the same red values as the
    # poses, with less green and blue in the woven red fabric.
    pixels = []
    for red, green, blue, alpha in iter_unpack("4B", sprite.tobytes()):
        strength = max(0, min(1, (red - green - 14) / 44, (red - blue - 25) / 43))
        green = max(0, round(green - strength * (4 + green * .15)))
        blue = max(0, round(blue - strength * (3 + blue * .19)))
        pixels.append((red, green, blue, alpha))
    sprite.putdata(pixels)


def blade_basis(base, tip):
    dx, dy = tip[0] - base[0], tip[1] - base[1]
    length = hypot(dx, dy)
    return dx / length, dy / length, length


ORIGINAL_BLADE_BASE = (231, 264)
ORIGINAL_BLADE_TIP = (71, 285)


def original_blade():
    reference = Image.open(SPRITES / "attack/03.png").convert("RGBA")
    mask = Image.new("L", reference.size)
    ImageDraw.Draw(mask).polygon([(66, 281), (232, 258), (232, 271), (69, 290)], fill=255)
    reference.putalpha(ImageChops.multiply(reference.getchannel("A"), mask))
    return reference


def register_original_blade(sprite, reference, base, tip):
    # Lift the blade from the supplied horizontal attack exposure. Keep the
    # generated hand and its grip occlusion, then align the original steel.
    source_x, source_y = ORIGINAL_BLADE_BASE
    sx, sy, source_length = blade_basis(ORIGINAL_BLADE_BASE, ORIGINAL_BLADE_TIP)
    dx, dy, length = blade_basis(base, tip)
    samples = sprite.copy().load()
    pixels = sprite.load()
    left, right = sorted((base[0], tip[0]))
    for y in range(base[1], min(512, tip[1] + 6)):
        for x in range(left - 14, right + 15):
            along = (x - base[0]) * dx + (y - base[1]) * dy
            across = (y - base[1]) * dx - (x - base[0]) * dy
            red, _, blue, alpha = samples[x, y]
            if not (0 <= along <= length + 6 and abs(across) < 12 and alpha and red - blue < 65):
                continue
            # Recover the folded fabric under the old blade from each side.
            a = samples[round(x + dy * (across - 14)), round(y - dx * (across - 14))]
            b = samples[round(x + dy * (across + 14)), round(y - dx * (across + 14))]
            weight = (across + 14) / 28
            opacity = a[3] * (1 - weight) + b[3] * weight
            if opacity == 0:
                pixels[x, y] = (0, 0, 0, 0)
            else:
                rgb = tuple(round((a[i] * a[3] * (1 - weight) + b[i] * b[3] * weight) / opacity) for i in range(3))
                pixels[x, y] = (*rgb, round(opacity))
    ratio = source_length / length
    xx, xy = sx * dx * ratio + sy * dy, sx * dy * ratio - sy * dx
    yx, yy = sy * dx * ratio - sx * dy, sy * dy * ratio + sx * dx
    blade = reference.transform(sprite.size, Image.Transform.AFFINE,
                                (xx, xy, source_x - xx * base[0] - xy * base[1],
                                 yx, yy, source_y - yx * base[0] - yy * base[1]),
                                Image.Resampling.BICUBIC)
    sprite.alpha_composite(blade)


def extract_poses(path, poses, scale):
    sheet = Image.open(path).convert("RGBA")
    alpha = sheet.getchannel("A")
    directory = SPRITES / "poses"
    directory.mkdir(parents=True, exist_ok=True)
    reference = original_blade()
    for name, x, y, baseline in poses:
        island = alpha.point(lambda value: 255 if value > 128 else 0)
        if island.getpixel((x, y)) != 255:
            raise ValueError(f"{name} seed misses its sprite in {path}")
        ImageDraw.floodfill(island, (x, y), 127)
        mask = island.point(lambda value: 255 if value == 127 else 0).filter(ImageFilter.MaxFilter(5))
        bbox = mask.getbbox()
        if bbox is None:
            raise ValueError(f"No sprite for {name}")
        sprite = sheet.crop(bbox)
        sprite.putalpha(ImageChops.multiply(sprite.getchannel("A"), mask.crop(bbox)))
        if name == "float":
            sprite = sprite.rotate(-20, Image.Resampling.BICUBIC, expand=True)
            sprite = sprite.crop(sprite.getbbox())
        sprite = ImageOps.mirror(sprite)
        sprite = sprite.resize(tuple(round(value * scale) for value in sprite.size), Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (512, 512))
        # Keep the stance centrally aligned and allow weapons some reach.
        shift = 23 if name in {"cast", "light", "look_up", "idle", "light_prepare"} else 0
        canvas.alpha_composite(sprite, (256 - sprite.width // 2 - shift, baseline - sprite.height))
        match_costume_colors(canvas)
        if name in BLADE_GUIDES:
            register_original_blade(canvas, reference, *BLADE_GUIDES[name])
        canvas.save(directory / f"{name}.png")


def register_idle_braid(path):
    # Isolate the generated braid and register its join under each existing
    # bun. The rest of each original 512 px canvas is kept pixel for pixel.
    sheet = Image.open(path).convert("RGBA")
    directory = SPRITES / "poses"
    guides = {
        "idle": ([(447, 232), (460, 230), (473, 245), (478, 270), (486, 306),
                  (489, 340), (487, 356), (478, 354), (470, 330), (465, 298),
                  (458, 272), (452, 258)], (253, 165)),
        "idle_unarmed": ([(1348, 232), (1359, 229), (1371, 241), (1376, 266),
                          (1384, 301), (1387, 333), (1386, 354), (1377, 355),
                          (1369, 330), (1364, 294), (1358, 270), (1354, 251)], (263, 164)),
    }
    for pose, (polygon, origin) in guides.items():
        mask = Image.new("L", sheet.size)
        ImageDraw.Draw(mask).polygon(polygon, fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(1.5))
        box = mask.getbbox()
        hair = sheet.crop(box)
        hair.putalpha(ImageChops.multiply(hair.getchannel("A"), mask.crop(box)))
        hair = hair.resize(tuple(round(length * .52) for length in hair.size), Image.Resampling.LANCZOS)
        sprite = Image.open(directory / f"{pose}.png").convert("RGBA")
        sprite.alpha_composite(hair, origin)
        sprite.save(directory / f"{pose}_braid.png")


def assemble_resources(read_resource, write_resource):
    def pose(name):
        if name in {"idle", "idle_unarmed"}:
            name += "_braid"
        return "res://" + (SPRITES / "poses" / f"{name}.png").relative_to(ROOT).as_posix()

    def clip(name, textures, speed=10.0, loop=False):
        return {
            "name": name, "speed": speed, "loop": loop,
            "frames": [{"duration": 1.0, "texture": texture} for texture in textures],
        }

    def poses(name, names, speed=10.0, loop=False):
        return clip(name, [pose(key) for key in names.split()], speed, loop)

    path = LIBRARIES / "elizabeth_frames.tres"
    source = read_resource(path)
    prefix = "res://assets/delivery/characters/elizabeth/"
    base = {
        name: data for name, data in source.items()
        if all(frame["texture"].startswith(prefix + name + "/") for frame in data["frames"])
    }
    base.update(idle=poses("idle", "idle", loop=True), look_up=poses("look_up", "look_up"))
    write_resource(path, base)

    # All delivered non-sword actions are suitable for the swordless route.
    unarmed = {name: data for name, data in base.items() if not name.startswith("attack") and name != "look_up"}
    unarmed["idle"] = poses("idle", "idle_unarmed", loop=True)
    unarmed["water_enter"] = poses("water_enter", "water_entry swim_over swim_reach", 12.0)
    unarmed["swim"] = poses("swim", "swim_over swim_reach swim_kick swim_pull swim_push swim_pull", 12.0, True)
    unarmed["float"] = poses("float", "float", 6.0, True)
    unarmed["water_exit"] = poses("water_exit", "float water_exit water_exit", 12.0)
    write_resource(LIBRARIES / "unarmed/elizabeth_frames.tres", unarmed)

    for relative, specs in {
        "church_recovery/frames.tres": {"recover": "recover_sit recover_kneel recover_rise idle_unarmed"},
        "ground_pound/ground_pound_frames.tres": {
            "pound_prepare": "pound_prepare pound_prepare pound_fall",
            "pound_fall": "pound_fall pound_prepare",
            "pound_impact": "pound_impact pound_impact pound_impact",
            "pound_recover": "pound_impact pound_rise idle idle",
        },
        "venom/venom_frames.tres": {
            "venom": "idle light_prepare cast idle",
            "venom_air": "cast_air cast_air cast_air cast_air",
        },
        "venom_unarmed/venom_frames.tres": {
            "venom": "idle_unarmed cast_prepare cast_unarmed idle_unarmed",
            "venom_air": "cast_air_unarmed cast_air_unarmed cast_air_unarmed cast_air_unarmed",
        },
        "room_light/frames.tres": {"room_light": "idle light_prepare light idle"},
        "room_light/unarmed_frames.tres": {"room_light": "idle_unarmed cast_prepare cast_unarmed idle_unarmed"},
    }.items():
        animations = {name: poses(name, spec) for name, spec in specs.items()}
        if "venom_air" in animations:
            # Movement leads into and out of the two held casting exposures.
            frames = animations["venom_air"]["frames"]
            frames[0]["texture"] = base["jump"]["frames"][1]["texture"]
            frames[3]["texture"] = base["fall"]["frames"][0]["texture"]
        write_resource(LIBRARIES / relative, animations)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("pose_sheet", type=Path)
    parser.add_argument("secondary_sheet", type=Path)
    parser.add_argument("--idle-braid-sheet", type=Path)
    args = parser.parse_args()
    extract_poses(args.pose_sheet, POSES, 1.03)
    extract_poses(args.secondary_sheet, MORE_POSES, 0.96)
    if args.idle_braid_sheet:
        register_idle_braid(args.idle_braid_sheet)
