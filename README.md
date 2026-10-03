# Cider of Malus and Mort

Capítulo I: **El reino bajo las raíces**. Nivel completo para PC en Godot 4.7.2,
GDScript y Compatibility. Diez escenarios conectados, exploración, plataformas a
distintas alturas, rescate del Señor Ratón, tres guardianes y Rey Conejo. El arte
y la música son temporales y reemplazables; no se necesitan descargas al jugar.

## Abrir y jugar

Abre `project.godot` y pulsa **F5**. En VS Code usa **Jugar — Cider of Malus and Mort**.
La escena principal es `scenes/app/kingdom_main.tscn`; F6 sobre una zona suelta no incluye
el estado de partida ni las conversaciones del controlador principal.

**Nueva partida** empieza en el bosque, con tres corazones y sin espada. Si existe
una partida, pide confirmación antes de reemplazarla. **Continuar** recupera el
progreso guardado. No se modificó la ruta local de Godot en `.vscode/settings.json`.

## Controles

| Entrada | Acción |
| --- | --- |
| WASD / flechas | Caminar, escaleras; gatear dentro de un túnel |
| Espacio | Salto básico con control aéreo |
| Toque breve de Shift | Dash en la dirección de movimiento o mirada |
| Mantener Shift | Correr mientras quede stamina |
| Clic izquierdo | Un espadazo hacia donde mira Elizabeth, después de encontrar la espada |
| E | Hablar, puertas, cofre, recuerdos, refugios, atajos y entrar/salir de túneles |
| E / Enter / botón | Avanzar diálogo |
| Escape | Pausa; omitir diálogo aplicando sus efectos; omitir cinemática |
| R | Confirmar regreso al último punto de control |

Caminar: 155 unidades/s, diagonal normalizada. Carrera: 1,5 veces, aproximadamente
dos segundos de stamina completa; espera 0,6 s y recupera toda la barra en tres
segundos. Al agotarla hay que soltar Shift y recuperar al menos un 25 %.

Un toque de Shift inferior a 0,18 s ejecuta un dash terrestre de 0,18 s a 465
unidades/s: cuesta 25 de stamina y tiene 0,6 s de enfriamiento. **No da inmunidad**
ni atraviesa enemigos, paredes o escalones altos. No permite saltar ni atacar durante
su ejecución. Diálogo, pausa y transición cancelan pulsaciones pendientes.

La espada tiene alcance 70, arco 90° y separación de 0,35 s entre ataques. Cada clic
es un golpe; mantenerlo no repite. No hay apuntado con ratón ni ataques aéreos.

## Recorrido

1. **Bosque:** un claro inferior, un paso estrecho y la madriguera en el claro superior.
2. **Galería:** evita conejos y flores peligrosas hasta la casa vacía del Ratón.
3. **Casa del Ratón:** el cofre entrega su espada y una nota sobre el secuestro.
4. **Laberinto de raíces:** terrazas, huecos, escalera, archivo inundado, túnel de gateo,
   taller oculto y camino hacia el santuario.
5. **Santuario:** vence a la mandrágora para liberar al Ratón; ambos regresan a casa.
6. **Jardines:** después de hablar con el Ratón se abre la ruta al barrio de los conejos.
7. **Casa del Conejo:** advertencia y llave de la puerta real.
8. **Taller opcional:** el artesano aparece después del rescate y la conversación en casa;
   templa la espada una sola vez, aumentando su daño de 1 a 2.
9. **Vestíbulo real:** tres estatuas activas, con ataques fuertes coordinados.
10. **Sala del rey:** combate en dos fases, liberación, celebración y cuarto corazón permanente.

Seis desvíos contienen provisiones o recuerdos: manzanar del bosque, archivo,
taller, molino, huerto suspendido y capilla. Hay **cinco fragmentos narrativos** y
**tres atajos** con cerrojos al otro lado. El minimapa descubre únicamente el terreno
explorado. Los tips aparecen uno a la vez, sin instrucciones pintadas en el escenario.

La duración objetivo para una primera exploración es **25–35 minutos**. Las pruebas
miden por separado el tránsito sin combate; no sustituyen el cronometraje de una
persona que descubre por primera vez los desvíos y los patrones de los jefes.

## Salud, enemigos y guardado

Las manzanas curan un corazón y permanecen si tienes salud completa. **E en un
refugio** (banco y farol, también dentro de las casas) restaura salud y stamina y
activa un punto de control. Una caída quita un corazón y vuelve al último suelo
seguro; la invulnerabilidad evita encadenar inmediatamente dos pérdidas por el
mismo golpe. Descender sobre otra terraza es seguro.

| Enemigo | Vida interna / patrón |
| --- | --- |
| Conejo | 3; saltos de 96 unidades cada 1,5 s, contacto evitable saltando |
| Mandrágora | 3; aviso 0,6 s, grito 1,5 s, captura 1 s, descanso 2 s; un corazón por grito, incluso en el aire |
| Insecto bola | 3; rueda 2 s y descansa 1; rodando recibe la mitad del daño |
| Mandrágora mayor | 70; captura y raíces anunciadas, combinadas a mitad de vida |
| Estatuas | 40 / 55 / 71; salto corto y gran salto con onda; despiertan una por una |
| Rey Conejo | 100; mordidas y ondas con losas que se hunden; a 50 empieza a enterrarse y provoca lluvia de insectos |

**Ningún enemigo muestra vida, corazones ni números de daño.** El destello, el
retroceso, las partículas y el sonido confirman impactos; una chispa distinta indica
un golpe bloqueado. Pétalos o polvo dorado indican la recuperación de los jefes.
Pueden recibir varios espadazos en esa ventana. Las ondas se evitan saltando.

Con cero corazones se vuelve al punto de control con salud completa y progreso
conservado. Un encuentro incompleto se reinicia entero. Perder ante cualquier estatua repite las tres. Las estatuas completadas
se guardan antes del rey. Cada arena tiene dos manzanas limitadas por intento;
las de las estatuas se comparten entre los tres guardianes. R usa la misma regla y pide confirmación.

El autoguardado local usa `user://kingdom_save.json`, con versión y copia `.bak`.
Guarda en refugios, hitos, transiciones, recogidas y al volver al menú o cerrar.
Conserva espada, daño, rescate, llave, recuerdos, comida consumida, enemigos
vencidos, atajos y exploración. Continuar reaparece en la entrada guardada de la
zona; morir regresa al último refugio. No se guardan ataques ni daño parcial de jefes.
Las pruebas usan archivos distintos y no reemplazan tu partida.

## Presentación y edición

La [estructura de carpetas](docs/PROJECT_STRUCTURE.md) separa código, escenas y recursos.
Consulta [la arquitectura y edición visual](docs/ARCHITECTURE.md) y
[el contrato de assets](docs/ASSET_CONTRACT.md). Las diez zonas tienen su contenido
permanente en nodos editables. Los sprites se sustituyen con SpriteFrames desde el
inspector; se admite arte no pixelado y otras resoluciones sin cambiar la lógica.

Bosque con hojas, madriguera con polvo, santuario con esporas y salas reales con
piedra; ocho músicas y ambientes con fundidos. Las casas comparten tema. Opciones
conserva pantalla completa, minimapa y volúmenes separados de música, ambiente y
efectos en `user://settings.cfg`. Pausa y diálogos congelan captura y ataques.

- `scenes/world/zones/`: diez habitaciones completas y editables.
- `scenes/world/room_registry.tres`: registro de identificadores y PackedScene.
- `scenes/actors/`: Elizabeth, enemigos, jefes y NPC reutilizables.
- `scenes/world/props/`: objetos y decoración; `scenes/ui/`: menús, HUD y transiciones.
- `src/app/campaign_state.gd`: progreso y guardado compatible con la versión anterior.
- `src/world/kingdom_zone.gd`: interacciones, consultas de altura y encuentros.
- `src/presentation/`: respaldo temporal y efectos separados de las reglas.

Se retiraron las escenas de la montaña y de la primera entrada, junto con sus
recursos exclusivos. Esta rama prioriza PC; los controles móviles de la otra rama no se mezclaron.

## Pruebas

Desde PowerShell en esta carpeta:

```powershell
$enginePath = (Get-Command Godot_v4.7.2-stable_win64_console.exe).Source
& $enginePath --headless --path . --editor --import --quit
& $enginePath --headless --path . --fixed-fps 60 --script tests/campaign/playthrough.gd
& $enginePath --headless --path . --fixed-fps 60 --script tests/campaign/mechanics.gd
& $enginePath --headless --path . --fixed-fps 60 --script tests/campaign/routes.gd
& $enginePath --headless --path . --script tests/campaign/art_contract.gd
& $enginePath --headless --path . --fixed-fps 60 --script tests/campaign/editable_scenes.gd
& $enginePath --path . --fixed-fps 60 --script tests/campaign/capture.gd
```

Las tres suites comprueban historia, requisitos, saltos reales, alturas, daño,
curación, captura, gateo, reintentos y guardado. Las capturas en ventana y pantalla
completa quedan en `.artifacts/kingdom-*.png`. `.artifacts/` y `.godot/` se ignoran.

## Créditos

- DungeonTileset II, 0x72 (CC0): `assets/vendor/dungeon_tileset_ii/CREDITS.md`.
- Efectos de Kenney (CC0) y
  partituras temporales originales (CC0): `assets/audio/CREDITS.md`.
- UnifrakturCook, J. «mach» Wust (SIL OFL): `assets/fonts/unifraktur_cook/OFL.txt`.
- Elizabeth y el relato se basan en el material aportado por el equipo de diseño.
  Los gráficos de personajes y decoraciones siguen siendo adaptaciones temporales.
