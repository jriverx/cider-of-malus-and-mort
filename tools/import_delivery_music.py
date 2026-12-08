"""Import the six supplied recordings without transcoding; enable Godot looping."""
from pathlib import Path
import argparse
import hashlib
import json
import shutil

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("delivery", type=Path, help="VIDEOJUEGO directory")
    args = parser.parse_args()
    recordings = list(args.delivery.rglob("*.mp3"))
    output = ROOT / "assets/audio/music/delivery"
    output.mkdir(parents=True, exist_ok=True)
    prefixes = {"menu": "PANTALLA", "tutorial": "TUTORIAL", "burrow": "NIVEL 1", "church": "NIVEL 2", "blemios": "NIVEL 3", "eden": "NIVEL 4"}
    manifest = {}
    for name, prefix in prefixes.items():
        matches = [p for p in recordings if p.name.startswith(prefix)]
        if len(matches) != 1:
            raise ValueError(f"Expected one recording for {prefix}, found {matches}")
        source = matches[0]
        target = output / f"{name}.mp3"
        shutil.copyfile(source, target)
        resource = "res://" + target.relative_to(ROOT).as_posix()
        imported = f"res://.godot/imported/{target.name}-{hashlib.md5(resource.encode()).hexdigest()}.mp3str"
        target.with_suffix(".mp3.import").write_text(
            f'[remap]\nimporter="mp3"\ntype="AudioStreamMP3"\npath="{imported}"\n\n'
            f'[deps]\nsource_file="{resource}"\ndest_files=["{imported}"]\n\n'
            '[params]\nloop=true\nloop_offset=0\nbpm=0\nbeat_count=0\nbar_beats=4\n', encoding="utf-8")
        manifest[name] = {"source": str(source.relative_to(args.delivery)), "resource": resource,
                          "sha256": hashlib.sha256(source.read_bytes()).hexdigest(), "loop": True}
    (output / "sources.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False)+"\n", encoding="utf-8")
    replacements = {
        "scenes/ui/main_menu.tscn": {"assets/audio/menu/menu_loop.wav": "menu"},
        "scenes/levels/rabbit_burrow.tscn": {"assets/audio/music/forest_loop.ogg": "tutorial", "assets/audio/music/burrow_loop.ogg": "burrow", "assets/audio/music/boss_loop.ogg": "burrow"},
        "scenes/levels/blemios_kingdom.tscn": {"assets/audio/music/quarry_loop.ogg": "blemios", "assets/audio/music/boss_loop.ogg": "blemios"},
        "scenes/levels/church.tscn": {"assets/audio/music/church_journey_loop.ogg": "church", "assets/audio/music/church_safe_space_loop.ogg": "church", "assets/audio/music/boss_loop.ogg": "church"},
        "scenes/levels/church/catacombs.tscn": {"assets/audio/music/boss_loop.ogg": "church"},
        "scenes/levels/eden_garden.tscn": {"assets/audio/music/eden_pre_boss_loop.mp3": "eden"},
        "scenes/bosses/eden_final_arena.tscn": {"assets/audio/music/boss_loop.ogg": "eden"},
    }
    for scene, mapping in replacements.items():
        path = ROOT / scene
        content = path.read_text(encoding="utf-8")
        for old, new in mapping.items():
            content = content.replace(old, f"assets/audio/music/delivery/{new}.mp3")
        path.write_text(content, encoding="utf-8")
    print(f"Imported {len(manifest)} looping recordings and updated {len(replacements)} scenes.")


if __name__ == "__main__":
    main()
