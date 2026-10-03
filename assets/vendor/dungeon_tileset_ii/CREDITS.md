# Arte de la madriguera

## DungeonTileset II v1.7

- Autor: Robert (0x72).
- Fuente oficial: https://0x72.itch.io/dungeontileset-ii
- Archivo original: 0x72_DungeonTilesetII_v1.7.zip; descargado el 2 de octubre de 2026.
- Licencia de los recursos: Creative Commons CC0 1.0 Universal.
- Texto legal: https://creativecommons.org/publicdomain/zero/1.0/legalcode.en
- Esta carpeta conserva una selección de PNG originales sin modificar. El juego modula su color para la iluminación terrosa.
- `AUTHOR_README.txt` es la documentación original del autor.

## Arte específico de Cider of Malus and Mort

Elizabeth (vestido rojo, cinturón y diadema dorados, cabello negro trenzado), Señor Conejo, conejo hostil, mandrágora, casa, puerta real, mobiliario y plantas se dibujan mediante píxeles en `src/presentation/characters/burrow_actor_visual.gd`, `src/presentation/environment/burrow_decor.gd` y `src/presentation/ui/burrow_menu_art.gd`. Son arte temporal original del proyecto, separado de lógica y colisiones. No se atribuyen al autor del tileset.

Todas las piezas usan píxeles de tres unidades y filtro nearest. Sustituir el nodo visual permite incorporar las animaciones definitivas sin cambiar física o IA.

## Tipografía de título

- UnifrakturCook Bold, de J. «mach» Wust, Peter Wiegel y colaboradores del proyecto Unifraktur.
- Distribución: https://github.com/google/fonts/tree/main/ofl/unifrakturcook
- Fuente del proyecto: https://unifraktur.sourceforge.net/
- Licencia: SIL Open Font License 1.1, incluida en `assets/fonts/unifraktur_cook/OFL.txt` desde la raíz del proyecto.
- La letra gótica se limita al título; instrucciones y diálogo usan la fuente legible de la interfaz.
