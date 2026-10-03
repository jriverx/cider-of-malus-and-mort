# Arte y edición del Nivel 1

El contrato vigente es [ASSET_CONTRACT.md](../ASSET_CONTRACT.md) y la guía de escenas
es [ARCHITECTURE.md](../ARCHITECTURE.md). Las medidas del catálogo anterior son
referencias; no se exige pixel art ni una resolución fija.

Abrir una zona de `scenes/world/zones/` muestra terreno, objetos, enemigos, accesos
y entradas. Mover sus nodos cambia el escenario ejecutado. Las escenas son la fuente
de autoría; no se regeneran habitaciones desde código.

Para sustituir personajes usar **Visual/Art → SpriteFrames**; para props y NPC,
**Presentation/Art**. Ajustar escala, offset, cuadros, FPS, bucle y filtro en el
inspector. Las colisiones permanecen independientes del dibujo.

`catalogo_assets.json` documenta la alternativa de hojas de Fallback. Su validador
admite otras resoluciones; los nombres libres se asignan mediante SpriteFrames.
`--complete` solo comprueba todas las hojas de esa vía opcional.

La carpeta y ZIP de diseño conservan exclusivamente `assets/` y `animaciones/`,
con PNG del aspecto actual. Los documentos técnicos permanecen en el repositorio.
Para volver a exportar referencias:

```powershell
$enginePath = (Get-Command Godot_v4.7.2-stable_win64_console.exe).Source
& $enginePath --path . --script tools/design/export_reference_art.gd
python tools/design/build_package.py --output-dir ([Environment]::GetFolderPath('Desktop'))
```
