"""Register the supplemental sprite sheets and assemble every Elizabeth skin."""

import argparse
from pathlib import Path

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


def extract_poses(path, poses, scale):
    sheet = Image.open(path).convert("RGBA")
    alpha = sheet.getchannel("A")
    directory = SPRITES / "poses"
    directory.mkdir(parents=True, exist_ok=True)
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
        canvas.save(directory / f"{name}.png")


def assemble_resources(read_resource, write_resource):
    def pose(name):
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
    args = parser.parse_args()
    extract_poses(args.pose_sheet, POSES, 1.03)
    extract_poses(args.secondary_sheet, MORE_POSES, 0.96)
