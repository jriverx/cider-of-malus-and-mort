# Audio de la madriguera

Los archivos se incluyen localmente para que el juego no dependa de servicios externos.
Los recursos de terceros se descargaron el 2 de octubre de 2026 y se publicaron
bajo **Creative Commons Zero 1.0 (CC0)**:
<https://creativecommons.org/publicdomain/zero/1.0/>.

| Uso | Obra y autor | Procedencia | Archivo local |
| --- | --- | --- | --- |
| Pasos, tela, espada, golpes, puertas y avisos | **RPG Audio**, Kenney Vleugels / Kenney | <https://kenney.nl/assets/rpg-audio> | `sfx/kenney/*.ogg` |

El paquete de Kenney conserva su licencia original en `sfx/kenney/License.txt`. El texto
legal completo se conserva en `licenses/CC0-1.0.txt`.

Descargas originales:

- RPG Audio: <https://kenney.nl/media/pages/assets/rpg-audio/8e99002d76-1677590336/kenney_rpg-audio.zip>

No se han editado los OGG originales. La mezcla del juego ajusta volumen y tono:
los crujidos se usan como anticipación y grito de la mandrágora, la tela acompaña
el salto y las caídas de cuero acompañan las derrotas. El filtro de ambiente es
independiente del bus de efectos para mantener audibles las señales de peligro.

Los bucles se activan en copias de los recursos de audio dentro de
`src/audio/kingdom_audio.gd`; no dependen de un evento de fin que pueda introducir
silencios entre repeticiones. Música, ambiente y efectos tienen buses separados.

## Banda sonora del reino (ampliación)

`music/`, `ambience/` y `sfx/kingdom/` contienen **ocho composiciones temporales originales**, ocho ambientes
y catorce efectos sintetizados para este proyecto. No contienen muestras externas
ni melodías tomadas de otras obras. Fuente reproducible: `tools/audio/build_kingdom_audio.py`
(Python estándar, sin dependencias). Los WAV y sus partituras se ofrecen bajo
**CC0 1.0**; el texto legal es `licenses/CC0-1.0.txt` en esta carpeta.

| Perfil | Música | Ambiente | Uso |
| --- | --- | --- | --- |
| Bosque | `music/forest.wav` | `ambience/amb_forest.wav` | Claro inicial |
| Madriguera | `music/burrow.wav` | `ambience/amb_burrow.wav` | Galería y laberinto |
| Jardines | `music/village.wav` | `ambience/amb_village.wav` | Barrio de los conejos |
| Santuario | `music/subboss.wav` | `ambience/amb_subboss.wav` | Mandrágora mayor |
| Casas | `music/houses.wav` | `ambience/amb_houses.wav` | Ratón y Conejo |
| Taller | `music/secret.wav` | `ambience/amb_secret.wav` | Mejora escondida |
| Guardianes | `music/statues.wav` | `ambience/amb_statues.wav` | Tres estatuas |
| Corona | `music/king.wav` | `ambience/amb_king.wav` | Rey Conejo |

Los perfiles usan fundidos de 1,5 segundos. `kingdom_audio.gd` conserva los buses
y los efectos originales de Kenney, añadiendo curación, hallazgos, apertura del
cofre, temple de espada, golpe bloqueado, impactos por material, dash, gateo,
pisotón, rodadura, caída y transición. Los WAV son PCM mono de 22.050 Hz;
se normalizan sin recortar muestras. Sustituirlos no exige cambiar el combate.
