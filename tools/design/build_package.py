"""Package the actual rendered game sprites in just assets/ and animaciones/."""
from pathlib import Path
from datetime import datetime
import argparse
import shutil
import zipfile

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output-dir',type=Path,required=True)
    parser.add_argument('--name',default='Cider_Diseno_Grafico_'+datetime.now().strftime('%Y%m%d-%H%M%S'))
    args = parser.parse_args()
    if Path(args.name).name != args.name: parser.error('El nombre no puede contener una ruta')
    source = ROOT/'.artifacts/design_reference'
    if not (source/'assets').is_dir() or not (source/'animaciones').is_dir():
        parser.error('Primero ejecutar tools/design/export_reference_art.gd con Godot')
    destination = args.output_dir/args.name
    archive = destination.with_suffix('.zip')
    if archive.exists() or (destination.exists() and any(destination.iterdir())):
        parser.error('El destino ya contiene una entrega; elegir otro nombre para no sobrescribir dibujos')
    for section in ['assets','animaciones']:
        folder = destination/section
        folder.mkdir(parents=True,exist_ok=True)
        for image in (source/section).glob('*.png'):
            shutil.copy2(image,folder/image.name)
    for image in (ROOT/'assets/vendor/dungeon_tileset_ii').glob('*.png'):
        shutil.copy2(image,destination/'assets'/('entorno_'+image.name))
    with zipfile.ZipFile(archive,'x',zipfile.ZIP_DEFLATED) as package:
        for image in sorted(destination.rglob('*.png')):
            package.write(image,image.relative_to(destination))
    with zipfile.ZipFile(archive) as package:
        assert package.testzip() is None
        assert {Path(name).parts[0] for name in package.namelist()}=={'assets','animaciones'}
        assert all(name.endswith('.png') for name in package.namelist())
    for section in ['assets','animaciones']:
        print(f'{section}: {len(list((destination/section).glob("*.png")))} PNG')
    print(destination)
    print(archive)


if __name__=='__main__': main()
