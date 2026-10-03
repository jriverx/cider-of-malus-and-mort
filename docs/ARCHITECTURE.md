# Arquitectura del Nivel 1

## Editar y ejecutar

F5 ejecuta `scenes/app/kingdom_main.tscn`. Las diez habitaciones están en
`scenes/world/zones/`: abrirlas en la vista 2D muestra su contenido permanente.
F6 permite probar una habitación aislada con `user://room_preview.json`,
separado del guardado normal.

| Nodo | Edición y responsabilidad |
| --- | --- |
| Ground | Superficies: region local, elevation, ramp_end y material. Mover el nodo mueve también el suelo consultado. |
| Regions | Vacíos, túneles y obstáculos: rectángulos locales y elevación. Las guías solo aparecen en el editor. |
| Entries | Marker2D con entry_id; entradas y puntos de reaparición. |
| FloorDecoration | Elementos por debajo de los actores, como alfombras. |
| Actors | Instancias de personajes, enemigos, NPC, puertas, refugios, comida y decoración. |
| RoomCamera | Cámara fija de interiores/arenas; las demás zonas usan la cámara de Elizabeth. |
| LevelHUD | Interfaz en escena, oculta sobre el lienzo del editor. |
| Effects / Hazards / Atmosphere | Presentación de efectos y peligros temporales. |

Los transforms son la fuente de posiciones: ningún generador los repone al ejecutar.
Conservar los identificadores de objetos, encuentros y entradas para cargar partidas
anteriores. Los dos extremos de cada atajo comparten deliberadamente un ID de progreso.

`scenes/world/room_registry.tres` registra cada ID y su PackedScene.
La zona construye índices a partir de sus nodos; no conserva otra definición del mapa.

## Responsabilidades

- `kingdom_main.gd`: partida, menús, pausa, conversaciones, transiciones y resultado.
- `campaign_state.gd`: progreso y JSON versión 1; conserva el esquema anterior.
- `kingdom_zone.gd`: consultas de altura, requisitos, interacciones, daño y encuentros.
- `zone_object.gd`: configuración editable del objeto; describe() expone posición,
  destino, condición y texto. Los hijos contienen la presentación.
- `zone_region.gd`: rectángulos locales de obstáculos, vacíos y túneles.
- `kingdom_player.gd` / `kingdom_sword.gd`: movimiento, alturas y combate direccional.
- `kingdom_enemy.gd`: reglas compartidas; señales impacted(amount, point, material)
  y defeated(enemy). Sus parámetros son independientes de los sprites.
- `scenes/ui/menus.tscn`, `level_hud.tscn`, `transitions.tscn`: jerarquías,
  controles, textos y tema. Los controladores enlazan nombres únicos; la metadata
  action de cada botón identifica su método.

Las escenas reutilizables están en `scenes/actors/player/`, `enemies/`,
`bosses/`, `npcs/` y `scenes/world/props/`. Las clases de base/ son dependencias
activas, no versiones antiguas.

## Sustituir gráficos sin cambiar lógica

1. Abrir la escena reutilizable. Seleccionar **Visual/Art** en personajes y
   enemigos; **Presentation/Art** en props y NPC.
2. Asignar un SpriteFrames con las animaciones de ASSET_CONTRACT.md. Guardar el
   recurso .tres junto al arte; cuadros, FPS y bucle se configuran en el inspector.
3. Ajustar scale, offset y filtro del nodo **Art**, alineando los pies al origen.
   No compensar el lienzo moviendo Visual: ese nodo recibe salto, proyección y daño.
4. Ejecutar F5. Cada estado disponible usa el sprite; si falta, se conserva Fallback.

Se admite arte no pixelado y cualquier resolución razonable. Art puede usar Linear
aunque el respaldo use Nearest. Elizabeth toma su radio de CollisionShape2D; los
enemigos usan body_radius, reflejado en BodyFootprint. El combate conserva consultas
de altura y sectores: no se reemplazó por física 2D plana ni por límites de texturas.
El alcance, arco y tiempos de espada siguen expuestos en su nodo.

Actors ordena por Y de los pies, con bandas de elevación
`int(elevation / 32) * 4 + 2`. El dibujo se desplaza dentro de Visual/Presentation:
su parte superior no altera el orden. El sesgo sort_bias permite colocar portales
interiores detrás de Elizabeth para que la entrada no la oculte. Los obstáculos de props son regiones explícitas;
si se mueve un prop sólido, mover también su región asociada.

## Encuentros y contenido dinámico

Las estatuas se activan por orden 0, 1, 2. Las pendientes son sólidas, inofensivas
e inmunes. Su muerte limpia ataques propios antes de despertar la siguiente.
Solo usan salto corto y gran salto con onda. Perder reinicia las tres; vencerlas
guarda el acceso al rey. No se conserva una victoria parcial.

Desde la mitad de vida, el rey se entierra antes de atacar: queda oculto, intangible
e inmune. Cada entrada provoca temblor y cuatro insectos anunciados que caen,
rebotan y salen de la arena. Al emerger anuncia una mordida o salto con objetivo fijo
y luego permite contraatacar durante su recuperación.

Cada arena contiene dos manzanas attempt_only. Su consumo pertenece al intento,
no a run.collected: vuelven al reiniciar el encuentro. Las dos de las estatuas se
comparten entre las tres; la comida normal sigue persistiendo.

Permanecen dinámicos impactos, partículas, ondas, raíces, mordidas, losas temporales
e insectos invocados: nacen y desaparecen por acciones. Audio crea voces para efectos
y fundidos. No son decoración permanente que deba colocarse en el editor.
Los dibujos provisionales siguen separados de la lógica; no se inventaron animaciones
definitivas. Los comportamientos de enemigos aún comparten controlador: dividir esa
IA en clases independientes es una mejora posterior que no impide editar sus escenas.

## Migración y validación

Se retiraron kingdom_layout.gd, el exportador que regeneraba las zonas y la escena
genérica antigua de enemigo. Las herramientas usadas para migrar no se ejecutan
al abrir el proyecto. El respaldo y registros están en .artifacts/refactor/.

tests/campaign/fixtures/layout_before.json conserva una referencia independiente
de geometría, posiciones, tipos, obstáculos y vidas anteriores. editable_scenes.gd
compara las escenas y prueba edición, sustitución visual, estatuas, provisiones y
fase subterránea. Se mantienen las suites de historia, mecánicas, rutas y arte.
Todas usan guardados separados.


## Resultado de la validación

- Historia y flujo completo: 68 comprobaciones.
- Mecánicas y patrones: 160 comprobaciones.
- Rutas, saltos y alturas: 44 comprobaciones.
- Migración, edición, arte independiente, menús por ratón/teclado y encuentros: 446 comprobaciones.
- Adaptador de arte: 282 comprobaciones; sus dos avisos esperados prueban el rechazo de PNG inválidos/vacíos.
- Herramientas de entrega: 6 pruebas Python.

Todas finalizaron sin fallos de comprobación. La zona roots abre en el editor sin
errores de script. Se renderizaron las diez zonas con arte de sustitución y se
revisaron capturas del menú, interiores, arenas, fase subterránea, celebración y
pantalla completa. Son validaciones automatizadas y revisión visual de capturas;
no equivalen a una nueva sesión humana de 25–35 minutos.

El inventario exacto de archivos nuevos, modificados y retirados respecto al
respaldo previo está en `.artifacts/refactor/change_manifest.json`. No incluye
recursos ajenos a esta migración ni cambia el contenido de la carpeta del escritorio.
