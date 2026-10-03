"""Contract tests for student delivery validation and transparent templates."""
from pathlib import Path
import json
import struct
import sys
import tempfile
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools/design'))
from validate_delivery import inspect_png, validate
from catalog import build, files


def painted_png(width,height,alpha=255):
    def chunk(kind,body):
        return struct.pack('>I',len(body))+kind+body+struct.pack('>I',zlib.crc32(kind+body)&0xffffffff)
    raw=(b'\0'+bytes([192,64,64,alpha])*width)*height
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',width,height,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw))+chunk(b'IEND',b'')


class DeliveryTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(prefix='cider-art-tests-')
        self.root=Path(self.temp.name)
        self.addCleanup(self.temp.cleanup)
        self.spec={'version':1,'assets':build()}
        self.apple=self.root/'assets/art/props/apple/idle.png'
        self.apple.parent.mkdir(parents=True)

    def test_catalog_matches_runtime_specification(self):
        committed=json.loads((ROOT/'docs/design/catalogo_assets.json').read_text(encoding='utf-8'))
        self.assertEqual(self.spec,committed)
        self.assertEqual(sum(1 for a in build() for _ in files(a)),353)

    def test_partial_painted_delivery_accepted(self):
        self.apple.write_bytes(painted_png(64,16))
        count,errors,warnings=validate(self.root,self.spec)
        self.assertEqual(count,1)
        self.assertFalse(errors)
        self.assertTrue(warnings)  # Opaque prop: ask for an artistic review.

    def test_blank_templates_rejected(self):
        self.apple.write_bytes(painted_png(64,16,alpha=0))
        self.assertEqual(inspect_png(self.apple),(64,16,False,True))
        self.assertTrue(any('vacía' in e for e in validate(self.root,self.spec)[1]))

    def test_larger_sheets_and_free_scene_names_accepted(self):
        self.apple.write_bytes(painted_png(640,200))
        self.apple.with_name('custom-art.png').write_bytes(painted_png(160,200))
        _,errors,warnings=validate(self.root,self.spec)
        self.assertFalse(errors)
        self.assertTrue(any('aceptado' in w for w in warnings))
        self.assertTrue(any('SpriteFrames' in w for w in warnings))

    def test_incomplete_frame_grid_rejected(self):
        self.apple.write_bytes(painted_png(3,16))
        self.assertTrue(any('cuadros' in e for e in validate(self.root,self.spec)[1]))

    def test_incomplete_and_corrupt_deliveries_rejected(self):
        self.apple.write_bytes(painted_png(64,16)[:-15])
        errors=validate(self.root,self.spec,complete=True)[1]
        self.assertTrue(any('Falta' in e for e in errors))
        self.assertTrue(any('PNG' in e for e in errors))


if __name__=='__main__': unittest.main()
