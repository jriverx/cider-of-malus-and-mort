# Contrato de sustitución de assets

## Integración

Las dimensiones de este inventario son **referencias del arte temporal**, nunca un
tamaño obligatorio. Se admite ilustración no pixelada. Un sprite de 40×40 puede
sustituirse por uno de 160×200 ajustando Art y su SpriteFrames, sin tocar la lógica.

- PNG con transparencia real para personajes, objetos, UI y efectos. Fondos y suelos
  pueden ser opacos. Mantener las licencias de terceros.
- Lienzo y pivote consistentes entre cuadros de una animación; pies alineados al origen.
  Dejar margen para orejas, trenza, armas y efectos. El pivote de VFX es su centro.
- Se admiten PNG separados o una hoja cortada con AtlasTexture desde SpriteFrames.
  Esa vía no exige una fila horizontal ni un número fijo de cuadros.
- Direcciones down, up, left, right. No espejar automáticamente accesorios asimétricos.
- FPS, bucle, filtro, escala y offset se editan en Godot. No incluir movimiento físico,
  colisiones, elevación ni cifras de daño en los dibujos.
- Ningún enemigo o jefe muestra barras, corazones ni números de vida.

## Escenas y animaciones

Personajes: **Visual/Art**. Props y NPC: **Presentation/Art**. Guardar los PNG y
SpriteFrames .tres en una subcarpeta coherente de assets/art/ y asignarlos en la escena.

El adaptador busca primero estado_dirección y después estado. Para SpriteFrames,
dead se traduce a death. Un estado ausente conserva Fallback y no bloquea el juego.

| Familia | Estados solicitados |
| --- | --- |
| Elizabeth | idle, walk, jump, attack, hurt, death, crawl, dash, captured, fall |
| Conejo | idle, recover, jump, hurt, death |
| Mandrágora | idle, emerge, scream, recover, hurt, death |
| Insecto | idle, roll, hurt, death |
| Mandrágora mayor | idle, telegraph_scream, telegraph_roots, scream, roots, recover, hurt, death |
| Estatuas | idle, dormant, telegraph_hop, telegraph_leap, hop, leap, recover, hurt, death |
| Rey | idle, telegraph_bite, telegraph_leap, telegraph_burrow, bite, leap, recover, hurt, death |
| NPC | idle; jump para participantes de la celebración |
| Puertas/cofres/atajos | closed, open |
| Ambiente y props | idle |

Burrow no necesita mostrar un cuerpo: el rey queda completamente oculto.
La altura del salto y el desplazamiento los aplica el controlador. Los tiempos de daño
no se deducen del FPS: destello 0,12 s, espadazo 0,22 s y ventanas de combate pertenecen
a la lógica. Usar bucle para reposo/locomoción y no para golpes, daño, derrota o aperturas.

## Inventario y procedencia

Se distingue **recurso existente** de **ruta opcional de sustitución**. Actualmente
assets/art/ no contiene un juego definitivo de sprites: actores y muchos props se
dibujan en src/presentation/, apoyados en assets/vendor/dungeon_tileset_ii/.
Las hojas del catálogo no se presentan como imágenes ya dibujadas.

El catálogo anterior sigue como alternativa para Fallback. Sus tamaños, cuadros y FPS
son referencias de esa vía; no limitan SpriteFrames. El adaptador anterior conserva
el nombre dead y admite otra resolución manteniendo la presentación de referencia.
Las animaciones antiguas de embestida de estatuas no se solicitan en el combate.

## Familias visuales del juego

Las medidas siguientes son lienzo/pivote de referencia en píxeles. Las animaciones actuales son procedurales; «cuadros @ FPS» indica la alternativa del catálogo, no fotogramas existentes. PNG RGBA para todas las sustituciones; en terreno y fondos se admite opacidad.

| Nombre / uso | Presentación actual | Lienzo; pivote | Orientaciones | Animaciones de referencia (cuadros @ FPS) | Ruta opcional anterior |
| --- | --- | --- | --- | --- | --- |
| Elizabeth Cider (`characters/elizabeth`) | `src/presentation/characters/burrow_actor_visual.gd + kingdom_actor_visual.gd` | 24×32; 12,30 | down, up, left, right | idle: 4 @ 5.00; walk: 6 @ 10.00; jump: 6 @ 5.71; attack: 4 @ 18.18; hurt: 2 @ 16.67; dead: 6 @ 9.23; crawl: 4 @ 6.00; dash: 3 @ 16.67; captured: 4 @ 4.00; fall: 4 @ 8.89 | `assets/art/characters/elizabeth/` |
| Señor Ratón (`characters/mouse`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×32; 12,30 | down, up, left, right | idle: 4 @ 4.00 | `assets/art/characters/mouse/` |
| Señor Conejo (`characters/rabbit_host`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×32; 12,30 | down, up, left, right | idle: 4 @ 4.00 | `assets/art/characters/rabbit_host/` |
| Artesano (`characters/smith`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×32; 12,30 | down, up, left, right | idle: 4 @ 4.00 | `assets/art/characters/smith/` |
| Rey Conejo liberado (`characters/king_freed`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×32; 12,30 | down, up, left, right | idle: 4 @ 4.00 | `assets/art/characters/king_freed/` |
| Conejo liberado (`characters/rabbit_friendly`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×32; 12,30 | down, up, left, right | idle: 4 @ 4.00 | `assets/art/characters/rabbit_friendly/` |
| Conejo hostil (`enemies/rabbit`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×32; 12,30 | down, up, left, right | idle: 4 @ 5.00; recover: 3 @ 12.00; jump: 6 @ 13.33; hurt: 2 @ 16.67; dead: 6 @ 8.57 | `assets/art/enemies/rabbit/` |
| Mandrágora común (`enemies/mandrake`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×32; 12,30 | sin dirección | idle: 4 @ 4.00; emerge: 6 @ 10.00; scream: 6 @ 8.00; recover: 4 @ 4.00; hurt: 2 @ 16.67; dead: 6 @ 8.57 | `assets/art/enemies/mandrake/` |
| Insecto bola (`enemies/bug`) | `src/presentation/characters/kingdom_actor_visual.gd` | 24×24; 12,21 | down, up, left, right | idle: 4 @ 4.00; roll: 8 @ 12.00; hurt: 2 @ 16.67; dead: 6 @ 8.57 | `assets/art/enemies/bug/` |
| Mandrágora del santuario (`bosses/mandrake_boss`) | `src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd` | 64×64; 32,60 | sin dirección | idle: 4 @ 4.00; telegraph_scream: 6 @ 7.50; telegraph_roots: 6 @ 7.50; scream: 6 @ 8.00; roots: 4 @ 20.00; recover: 6 @ 3.00; hurt: 2 @ 16.67; dead: 8 @ 11.43 | `assets/art/bosses/mandrake_boss/` |
| Estatua guardiana 1 (`bosses/statue_01`) | `src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd` | 48×64; 24,60 | down, up, left, right | idle: 4 @ 4.00; telegraph_hop: 6 @ 7.50; telegraph_leap: 6 @ 7.50; hop: 6 @ 13.33; leap: 6 @ 10.00; recover: 6 @ 3.00; hurt: 2 @ 16.67; dead: 8 @ 11.43 | `assets/art/bosses/statue_01/` |
| Estatua guardiana 2 (`bosses/statue_02`) | `src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd` | 48×64; 24,60 | down, up, left, right | idle: 4 @ 4.00; telegraph_hop: 6 @ 7.50; telegraph_leap: 6 @ 7.50; hop: 6 @ 13.33; leap: 6 @ 10.00; recover: 6 @ 3.00; hurt: 2 @ 16.67; dead: 8 @ 11.43 | `assets/art/bosses/statue_02/` |
| Estatua guardiana 3 (`bosses/statue_03`) | `src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd` | 48×64; 24,60 | down, up, left, right | idle: 4 @ 4.00; telegraph_hop: 6 @ 7.50; telegraph_leap: 6 @ 7.50; hop: 6 @ 13.33; leap: 6 @ 10.00; recover: 6 @ 3.00; hurt: 2 @ 16.67; dead: 8 @ 11.43 | `assets/art/bosses/statue_03/` |
| Rey Conejo poseído (`bosses/king`) | `src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd` | 80×80; 40,74 | down, up, left, right | idle: 4 @ 4.00; telegraph_bite: 6 @ 7.50; telegraph_leap: 6 @ 7.50; telegraph_burrow: 6 @ 7.50; bite: 4 @ 20.00; leap: 6 @ 10.00; burrow: 8 @ 8.00; recover: 6 @ 3.00; hurt: 2 @ 16.67; dead: 8 @ 11.43 | `assets/art/bosses/king/` |
| Espada del Ratón (`props/sword`) | `src/actors/player/base/burrow_sword.gd` | 20×8; 3,4 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/sword/` |
| Manzana curativa (`props/apple`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 16×16; 8,14 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/apple/` |
| Fragmento narrativo (`props/fragment`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 16×16; 8,14 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/fragment/` |
| Cofre de la espada (`props/chest`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 24×24; 12,22 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/chest/` |
| Refugio: banco y farol (`props/refuge`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 40×32; 20,30 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/refuge/` |
| Portal de paso (`props/portal`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 56×56; 28,54 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/portal/` |
| Puerta real (`props/royal_door`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 72×64; 36,61 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/royal_door/` |
| Madriguera del bosque (`props/hole`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 64×40; 32,23 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/hole/` |
| Reja de atajo (`props/shortcut`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 40×32; 20,30 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/shortcut/` |
| Boca de túnel para gatear (`props/tunnel`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 40×32; 20,30 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/tunnel/` |
| Árbol del bosque (`props/tree`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 80×80; 40,76 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/tree/` |
| Pozo de las raíces (`props/well`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 48×48; 24,44 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/well/` |
| Molino abandonado (`props/mill`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 48×48; 24,44 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/mill/` |
| Trono del Rey Conejo (`props/throne`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 64×64; 32,60 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/throne/` |
| Jaula del Ratón (`props/cage`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 40×40; 20,35 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/cage/` |
| Fachada de la casa del Ratón (`props/house_mouse`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 96×80; 48,74 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/house_mouse/` |
| Fachada de la casa del Conejo (`props/house_rabbit`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 96×80; 48,74 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/house_rabbit/` |
| Casa genérica / menú (`props/house`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 96×80; 48,74 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/house/` |
| Entrada del taller oculto (`props/workshop`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 56×56; 28,54 | sin dirección | closed: 1 @ 1.00; open: 4 @ 16.00 | `assets/art/props/workshop/` |
| Antorcha (`props/torch`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 24×40; 12,36 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/torch/` |
| Grupo de zanahorias (`props/carrots`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 40×24; 20,22 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/carrots/` |
| Flores decorativas (`props/flowers`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 32×24; 16,22 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/flowers/` |
| Raíces colgantes (`props/roots`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 64×56; 32,10 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/roots/` |
| Roca con musgo (`props/rock`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 32×24; 16,22 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/rock/` |
| Grupo de hongos (`props/mushrooms`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 40×32; 20,29 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/mushrooms/` |
| Mesa de interior (`props/table`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 48×40; 24,35 | sin dirección | idle: 4 @ 5.00 | `assets/art/props/table/` |
| Cama (`props/bed`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 48×48; 24,42 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/bed/` |
| Estante (`props/shelf`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 56×48; 28,43 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/shelf/` |
| Alfombra (`props/rug`) | `src/presentation/environment/kingdom_prop.gd o burrow_decor.gd` | 64×40; 32,20 | sin dirección | idle: 1 @ 1.00 | `assets/art/props/rug/` |
| Suelo forest, variación 1 (`terrain/forest_floor_01`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/forest_floor_01/` |
| Suelo forest, variación 2 (`terrain/forest_floor_02`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/forest_floor_02/` |
| Suelo forest, variación 3 (`terrain/forest_floor_03`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/forest_floor_03/` |
| Suelo earth, variación 1 (`terrain/earth_floor_01`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/earth_floor_01/` |
| Suelo earth, variación 2 (`terrain/earth_floor_02`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/earth_floor_02/` |
| Suelo earth, variación 3 (`terrain/earth_floor_03`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/earth_floor_03/` |
| Suelo wood, variación 1 (`terrain/wood_floor_01`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/wood_floor_01/` |
| Suelo wood, variación 2 (`terrain/wood_floor_02`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/wood_floor_02/` |
| Suelo wood, variación 3 (`terrain/wood_floor_03`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/wood_floor_03/` |
| Suelo stone, variación 1 (`terrain/stone_floor_01`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/stone_floor_01/` |
| Suelo stone, variación 2 (`terrain/stone_floor_02`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/stone_floor_02/` |
| Suelo stone, variación 3 (`terrain/stone_floor_03`) | `src/presentation/environment/kingdom_surface.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/stone_floor_03/` |
| Pared de cueva (`terrain/wall`) | `src/presentation/environment/burrow_surface.gd, kingdom_surface.gd o src/world/kingdom_zone.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/wall/` |
| Cara vertical de terraza (`terrain/cliff_front`) | `src/presentation/environment/burrow_surface.gd, kingdom_surface.gd o src/world/kingdom_zone.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/cliff_front/` |
| Escalera / rampa (`terrain/stairs`) | `src/presentation/environment/burrow_surface.gd, kingdom_surface.gd o src/world/kingdom_zone.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/stairs/` |
| Fondo del vacío (`terrain/void`) | `src/presentation/environment/burrow_surface.gd, kingdom_surface.gd o src/world/kingdom_zone.gd` | 16×16; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/terrain/void/` |
| Corazón lleno (`ui/heart_full`) | `src/ui/base/burrow_hud.gd` | 8×6; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/ui/heart_full/` |
| Corazón vacío (`ui/heart_empty`) | `src/ui/base/burrow_hud.gd` | 8×6; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/ui/heart_empty/` |
| Jugador en minimapa (`ui/map_player`) | `src/ui/kingdom_minimap.gd` | 8×8; 4,4 | sin dirección | idle: 1 @ 1.00 | `assets/art/ui/map_player/` |
| Puerta en minimapa (`ui/map_door`) | `src/ui/kingdom_minimap.gd` | 8×8; 4,4 | sin dirección | idle: 1 @ 1.00 | `assets/art/ui/map_door/` |
| Refugio en minimapa (`ui/map_refuge`) | `src/ui/kingdom_minimap.gd` | 8×8; 4,4 | sin dirección | idle: 1 @ 1.00 | `assets/art/ui/map_refuge/` |
| Ilustración del menú (`ui/menu_background`) | `src/presentation/ui/burrow_menu_art.gd` | 384×240; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/ui/menu_background/` |
| Logo del juego (`ui/logo`) | `src/app/base/burrow_main.gd` | 432×156; 0,0 | sin dirección | idle: 1 @ 1.00 | `assets/art/ui/logo/` |
| Impacto en pelo o carne (`effects/impact_fur`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/impact_fur/` |
| Impacto en raíz (`effects/impact_root`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/impact_root/` |
| Impacto en piedra (`effects/impact_stone`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/impact_stone/` |
| Chispa de golpe bloqueado (`effects/blocked`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/blocked/` |
| Curación (`effects/heal`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/heal/` |
| Hallazgo de un objeto (`effects/collect`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/collect/` |
| Espada reforzada (`effects/upgrade`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/upgrade/` |
| Daño a Elizabeth (`effects/hurt`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/hurt/` |
| Rastro del dash (`effects/dash`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/dash/` |
| Impulso de salto (`effects/jump`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/jump/` |
| Polvo de aterrizaje (`effects/land`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/land/` |
| Polvo de gateo (`effects/crawl`) | `src/presentation/effects/kingdom_fx.gd` | 32×32; 16,16 | sin dirección | idle: 6 @ 15.00 | `assets/art/effects/crawl/` |
| Hoja del bosque (`effects/leaf`) | `src/presentation/effects/kingdom_atmosphere.gd` | 8×8; 4,4 | sin dirección | idle: 4 @ 4.00 | `assets/art/effects/leaf/` |
| Mota de polvo (`effects/dust`) | `src/presentation/effects/kingdom_atmosphere.gd` | 8×8; 4,4 | sin dirección | idle: 4 @ 4.00 | `assets/art/effects/dust/` |
| Espora del santuario (`effects/spore`) | `src/presentation/effects/kingdom_atmosphere.gd` | 8×8; 4,4 | sin dirección | idle: 4 @ 4.00 | `assets/art/effects/spore/` |
| Anuncio de impacto (`effects/warning`) | `src/presentation/effects/kingdom_hazard_visual.gd y src/actors/enemies/kingdom_enemy.gd` | 64×64; 32,32 | sin dirección | idle: 6 @ 10.00 | `assets/art/effects/warning/` |
| Onda expansiva (`effects/wave`) | `src/presentation/effects/kingdom_hazard_visual.gd y src/actors/enemies/kingdom_enemy.gd` | 64×64; 32,32 | sin dirección | idle: 6 @ 10.00 | `assets/art/effects/wave/` |
| Raíz que emerge (`effects/root`) | `src/presentation/effects/kingdom_hazard_visual.gd y src/actors/enemies/kingdom_enemy.gd` | 64×64; 32,32 | sin dirección | idle: 6 @ 10.00 | `assets/art/effects/root/` |
| Mordida del rey (`effects/bite`) | `src/presentation/effects/kingdom_hazard_visual.gd y src/actors/enemies/kingdom_enemy.gd` | 64×64; 32,32 | sin dirección | idle: 6 @ 10.00 | `assets/art/effects/bite/` |
| Losa hundida (`effects/sink`) | `src/presentation/effects/kingdom_hazard_visual.gd y src/actors/enemies/kingdom_enemy.gd` | 64×64; 32,32 | sin dirección | idle: 6 @ 10.00 | `assets/art/effects/sink/` |
| Caída a la madriguera (`cinematics/fall`) | `src/presentation/cinematics/kingdom_cinematic.gd` | 384×240; 0,0 | sin dirección | idle: 12 @ 4.00 | `assets/art/cinematics/fall/` |
| Aparición del rey (`cinematics/king_reveal`) | `src/presentation/cinematics/kingdom_cinematic.gd` | 384×240; 0,0 | sin dirección | idle: 12 @ 4.00 | `assets/art/cinematics/king_reveal/` |
| Liberación y celebración (`cinematics/liberation`) | `src/presentation/cinematics/kingdom_cinematic.gd` | 384×240; 0,0 | sin dirección | idle: 12 @ 2.40 | `assets/art/cinematics/liberation/` |

## PNG que sí existen en el proyecto

Archivos originales de 0x72, CC0; ver AUTHOR_README.txt junto a ellos. Cada PNG es una imagen individual. Los nombres anim_fN identifican cuadros de una secuencia del autor; el juego no les asigna FPS mediante el nombre. Su uso actual se indica; estos originales pueden mantenerse mientras se sustituyen las escenas.

| Archivo | Dimensiones actuales | Cuadros / FPS | Pivote / orientación | Uso |
| --- | --- | --- | --- | --- |
| `assets/vendor/dungeon_tileset_ii/crate.png` | 16×24 | 1 / estático | Pivote definido por su nodo; sin dirección | Referencia de prop / decoración |
| `assets/vendor/dungeon_tileset_ii/flask_green.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Referencia de prop / decoración |
| `assets/vendor/dungeon_tileset_ii/floor_1.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/floor_2.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/floor_3.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/floor_4.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/floor_5.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/floor_6.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/floor_7.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/floor_8.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |
| `assets/vendor/dungeon_tileset_ii/wall_mid.png` | 16×16 | 1 / estático | Pivote definido por su nodo; sin dirección | Textura del entorno |

## UI, escenarios y efectos

Los paneles y controles viven en scenes/ui/ con Theme y StyleBox editables. Las casillas de vida pertenecen exclusivamente a Elizabeth. Las diez escenas de zona comparten las piezas de terreno del inventario; no necesitan una imagen gigante por mapa. La espada y las señales de ataque se dibujan separadas del cuerpo, y las partículas son temporales.

Las siluetas temporales siguen en src/presentation/characters/ y environment/. Las capturas exportadas para diseño son referencias para recrear ese aspecto, no una exigencia de resolución. Música, ambientes y efectos sonoros conservan su inventario y licencias en assets/audio/CREDITS.md; no se incluyeron en la carpeta de sprites del escritorio.
