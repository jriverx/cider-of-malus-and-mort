# Organización del proyecto

- `project.godot`: punto de entrada del proyecto; F5 conserva el juego actual.
- `src/app`: partida, guardado y controlador principal; `base` conserva clases heredadas.
- `src/actors/player`, `src/actors/enemies`: reglas de movimiento y combate.
- `src/world`: zonas, geometría e interacciones.
- `src/ui`, `src/audio`: interfaz y reproducción de audio.
- `src/presentation`: dibujos, animaciones, efectos y cinemáticas, separados de las reglas.
- `scenes/app`, `scenes/actors`, `scenes/world/zones`, `scenes/world/props`, `scenes/ui`: escenas editables del juego.
- `scenes/world/room_registry.tres`: registro de habitaciones.
- `docs/ARCHITECTURE.md`, `docs/ASSET_CONTRACT.md`: edición visual y sustitución de arte.
- `assets/art`: PNG y SpriteFrames de diseño; sin dimensiones obligatorias.
- `assets/vendor`: originales de terceros con sus licencias; no editar para entregar arte nuevo.
- `assets/fonts`: tipografías y licencias.
- `assets/audio/music`, `ambience`, `sfx`, `licenses`: música, ambiente, efectos y derechos.
- `tests/campaign`: pruebas del nivel actual; `tests/tools`: validación de herramientas.
- `tools/audio`, `tools/design`: utilidades de autoría y entrega.
- `docs/design`: especificación y catálogo para los seis integrantes de diseño.
- `.artifacts`: capturas, registros y respaldos locales ignorados por Git.

Los archivos `.uid` y `.import` acompañan a sus recursos. `.godot/` es una caché
regenerable, no una carpeta de entregables. Las clases de `base` siguen siendo
dependencias del juego actual. Se eliminaron las escenas históricas y sus recursos
exclusivos; las clases base conservan únicamente el comportamiento compartido.
