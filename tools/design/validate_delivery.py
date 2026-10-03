"""Validate replacement PNG names, dimensions and RGBA format, using only Python."""
from pathlib import Path
import argparse
import json
import struct
import sys
import zlib


def inspect_png(path):
    data = path.read_bytes()
    if data[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('No es un PNG válido')
    offset, pixels, header, ended = 8, bytearray(), None, False
    while offset + 12 <= len(data):
        length = struct.unpack('>I', data[offset:offset+4])[0]
        kind = data[offset+4:offset+8]
        content = data[offset+8:offset+8+length]
        if len(content) != length or offset+12+length > len(data):
            raise ValueError('PNG truncado')
        crc = struct.unpack('>I', data[offset+8+length:offset+12+length])[0]
        if zlib.crc32(kind+content) & 0xffffffff != crc:
            raise ValueError('PNG dañado (CRC)')
        if kind == b'IHDR': header = struct.unpack('>IIBBBBB', content)
        elif kind == b'IDAT': pixels.extend(content)
        elif kind == b'IEND': ended = True; break
        offset += length+12
    if not header or not ended: raise ValueError('Falta cabecera o final PNG')
    width,height,depth,color,compression,filter_method,interlace = header
    if depth != 8 or color != 6 or interlace != 0:
        raise ValueError('Exportar como RGBA de 8 bits, sin entrelazado')
    if compression != 0 or filter_method != 0:
        raise ValueError('Compresión PNG no compatible')
    if width*height > 50_000_000: raise ValueError('Lienzo demasiado grande')
    raw = zlib.decompress(bytes(pixels))
    stride = width*4
    if len(raw) != (stride+1)*height: raise ValueError('Datos de píxeles incompletos')
    previous = bytearray(stride)
    any_alpha, any_transparent = False, False
    for y in range(height):
        at = y*(stride+1); mode = raw[at]; row = bytearray(raw[at+1:at+1+stride])
        if mode > 4: raise ValueError('Filtro PNG desconocido')
        for x in range(stride):
            a = row[x-4] if x >= 4 else 0
            b = previous[x]; c = previous[x-4] if x >= 4 else 0
            if mode == 1: predictor = a
            elif mode == 2: predictor = b
            elif mode == 3: predictor = (a+b)//2
            elif mode == 4:
                p = a+b-c; pa,pb,pc = abs(p-a),abs(p-b),abs(p-c)
                predictor = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
            else: predictor = 0
            row[x] = (row[x]+predictor) & 255
        alpha = row[3::4]
        any_alpha |= any(alpha)
        any_transparent |= any(v == 0 for v in alpha)
        previous = row
    return width,height,any_alpha,any_transparent


def validate(root, catalog, complete=False):
    expected, errors, warnings, found = {}, [], [], 0
    for asset in catalog['assets']:
        for state, config in asset['states'].items():
            for direction in asset['directions'] or ['']:
                path = 'assets/art/'+asset['id']+'/'+state+('_'+direction if direction else '')+'.png'
                expected[path] = (asset, config)
    for relative,(asset, config) in expected.items():
        path = root/relative
        if not path.exists():
            if complete: errors.append('Falta '+relative)
            continue
        found += 1
        try:
            w,h,visible,transparent = inspect_png(path)
            target = (asset['size'][0]*config['frames'],asset['size'][1])
            if w < config['frames'] or w % config['frames']:
                errors.append(f'{relative}: anchura incompatible con {config["frames"]} cuadros')
            elif (w,h) != target:
                warnings.append(f'{relative}: {w}x{h} aceptado; referencia anterior {target[0]}x{target[1]}')
            if not visible: errors.append(relative+': plantilla vacía, no contiene arte')
            opaque_ok = asset['id'].startswith(('terrain/', 'cinematics/')) or asset['id']=='ui/menu_background'
            if not opaque_ok and not transparent: warnings.append(relative+': revisar fondo; no tiene píxeles transparentes')
        except (ValueError, zlib.error, struct.error) as error:
            errors.append(relative+': '+str(error))
    for path in (root/'assets/art').rglob('*.png'):
        if path.relative_to(root).as_posix() not in expected: warnings.append('Recurso libre para asignar en SpriteFrames: '+path.relative_to(root).as_posix())
    if not found: errors.append('No hay PNG entregados en assets/art. Selecciona la carpeta ENTREGA o la raíz del proyecto.')
    return found,errors,warnings


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('delivery',type=Path,help='Raíz que contiene assets/art')
    parser.add_argument('--complete',action='store_true',help='Exigir todas las hojas')
    parser.add_argument('--catalog',type=Path)
    args = parser.parse_args()
    local = Path(__file__).with_name('catalogo_assets.json')
    source = args.catalog or (local if local.exists() else Path(__file__).resolve().parents[2]/'docs/design/catalogo_assets.json')
    found,errors,warnings = validate(args.delivery,json.loads(source.read_text(encoding='utf-8')),args.complete)
    for line in warnings: print('AVISO: '+line)
    for line in errors: print('ERROR: '+line)
    print(f'{found} PNG revisados; {len(errors)} errores; {len(warnings)} avisos. No se modifica ningún archivo.')
    return int(bool(errors))


if __name__ == '__main__': sys.exit(main())
