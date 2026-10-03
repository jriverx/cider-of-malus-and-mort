"""Single specification for runtime art, student briefs and delivery validation."""
from pathlib import Path
import json

ROOT = Path(__file__).resolve().parents[2]
ASSETS = []
DIRS = ['down', 'up', 'left', 'right']

def anim(frames=1, fps=1, loop=True):
    return {'frames': frames, 'fps': fps, 'loop': loop}

def add(id, title, size, pivot, states, description, hook, directions=None, team=1, notes=''):
    ASSETS.append(dict(id=id, title=title, size=list(size), pivot=list(pivot),
        states=states, directions=directions or [], description=description,
        hook=hook, team=team, notes=notes, scale=3))

def build():
    ASSETS.clear()
    add('characters/elizabeth', 'Elizabeth Cider', (24,32), (12,30), {
        'idle':anim(4,5), 'walk':anim(6,10), 'jump':anim(6,6/1.05,False),
        'attack':anim(4,4/.22,False), 'hurt':anim(2,2/.12,False),
        'dead':anim(6,6/.65,False), 'crawl':anim(4,6),
        'dash':anim(3,3/.18,False), 'captured':anim(4,4), 'fall':anim(4,4/.45,False)
    }, 'Vestido rojo, trenza oscura, cinturón y diadema dorados. Silueta de unos 14 × 19 px dentro del lienzo. Noble joven y valiente; conservar el diseño de los PDF adaptado a vista superior oblicua.',
        'src/presentation/characters/burrow_actor_visual.gd + kingdom_actor_visual.gd', DIRS, 1,
        'NO dibujar la espada dentro del cuerpo: se equipa aparte. No mover el punto de los pies ni hornear la subida/bajada del salto: el motor aplica la altura. Las cuatro direcciones son reales, no espejar automáticamente la trenza. Captured es inmovilización, no una pérdida de corazón por fotograma.')
    for ident,title,description in [
        ('mouse','Señor Ratón','Ratón pequeño, bigotes, orejas redondas y ropa verde de viajero; amable, reconocible dentro y fuera de la jaula.'),
        ('rabbit_host','Señor Conejo','Conejo anfitrión con ropa verde, sombrero y bastón; expresión preocupada pero amistosa.'),
        ('smith','Artesano','Ratón artesano con delantal de cuero, guantes y martillo; distinguirlo del Señor Ratón.'),
        ('king_freed','Rey Conejo liberado','Conejo regio bondadoso con corona y capa; tamaño normal para el cierre, no ojos hostiles.'),
        ('rabbit_friendly','Conejo liberado','Conejo de ojos tranquilos. Conservar especie y silueta del enemigo, sin la expresión poseída.')]:
        add('characters/'+ident,title,(24,32),(12,30),{'idle':anim(4,4)},description,'src/presentation/characters/kingdom_actor_visual.gd',DIRS,1)
    add('enemies/rabbit','Conejo hostil',(24,32),(12,30),{
        'idle':anim(4,5),'recover':anim(3,12,False),'jump':anim(6,6/.45,False),'hurt':anim(2,2/.12,False),'dead':anim(6,6/.7,False)
    },'Conejo claro con mirada roja inquietante. Repliega patas antes de un salto predecible. No añadir números, corazones ni barras.','src/presentation/characters/kingdom_actor_visual.gd',DIRS,2)
    add('enemies/mandrake','Mandrágora común',(24,32),(12,30),{
        'idle':anim(4,4),'emerge':anim(6,10,False),'scream':anim(6,8),'recover':anim(4,4),'hurt':anim(2,2/.12,False),'dead':anim(6,6/.7,False)
    },'Raíz humanoide disimulada entre zanahorias. En idle solo se ven tierra, hojas y flores rosadas. En emerge descubre cara y abre flores; scream abre la boca y vibra.','src/presentation/characters/kingdom_actor_visual.gd',None,2,
        'Aviso 0,6 s; grito 1,5 s; recuperación 2 s. No hacer invisibles las flores de aviso. Las ondas se dibujan aparte y conservan su alcance.')
    add('enemies/bug','Insecto bola',(24,24),(12,21),{
        'idle':anim(4,4),'roll':anim(8,12),'hurt':anim(2,2/.12,False),'dead':anim(6,6/.7,False)
    },'Caparazón gris verdoso segmentado. Idle despliega patas y ojos; roll forma una bola cerrada legible en movimiento.','src/presentation/characters/kingdom_actor_visual.gd',DIRS,2,
        'Rueda 2 s y descansa 1 s. Su armadura recibe medio daño; usar reacción visual sin indicadores de vida.')
    add('bosses/mandrake_boss','Mandrágora del santuario',(64,64),(32,60),{
        'idle':anim(4,4),'telegraph_scream':anim(6,7.5,False),'telegraph_roots':anim(6,7.5,False),
        'scream':anim(6,8),'roots':anim(4,20,False),'recover':anim(6,3),
        'hurt':anim(2,2/.12,False),'dead':anim(8,8/.7,False)
    },'Mandrágora antigua de raíces gruesas y flores luminosas, de unos 36 × 49 px. Distinguir apertura vulnerable de anticipación peligrosa.','src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd',None,2,
        'Vida interna 70; NO representarla en el dibujo. El grito y las raíces se combinan a mitad de vida. No hornear círculos ni raíces de área dentro del sprite corporal.')
    for i, ornament in enumerate(['corona de hojas','corona dentada','corona de tres puntas'],1):
        add('bosses/statue_%02d'%i,'Estatua guardiana %d'%i,(48,64),(24,60),{
            'idle':anim(4,4),'telegraph_hop':anim(6,7.5,False),'telegraph_leap':anim(6,7.5,False),
            'telegraph_charge':anim(6,7.5,False),'hop':anim(6,6/.45,False),
            'leap':anim(6,10,False),'charge':anim(6,6/.65,False),
            'recover':anim(6,3),'hurt':anim(2,2/.12,False),'dead':anim(8,8/.7,False)
        },'Conejo tallado en piedra con '+ornament+', grietas y polvo dorado. Cuerpo aproximado 28 × 38 px. Las tres estatuas deben distinguirse por ornamentos, no por barras de vida.',
            'src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd',DIRS,3,
            'Actúan simultáneamente. Salto corto, salto con onda y embestida son gestos diferentes. La trayectoria y la altura las mueve el motor; los pies deben conservar el pivote en cada cuadro.')
    add('bosses/king','Rey Conejo poseído',(80,80),(40,74),{
        'idle':anim(4,4),'telegraph_bite':anim(6,7.5,False),'telegraph_leap':anim(6,7.5,False),
        'telegraph_burrow':anim(6,7.5,False),'bite':anim(4,20,False),'leap':anim(6,10,False),
        'burrow':anim(8,8,False),'recover':anim(6,3),'hurt':anim(2,2/.12,False),'dead':anim(8,8/.7,False)
    },'Gran conejo con corona y capa borgoña, ojos inquietantes, unos 46 × 63 px de cuerpo. Mordida, salto pesado y enterramiento claramente distintos.',
        'src/actors/enemies/kingdom_enemy.gd → kingdom_actor_visual.gd',DIRS,3,
        'Vida interna 100, segunda fase a 50. Cuerpo sin daño por contacto. Polvo, onda, suelo hundido e insectos son piezas separadas. Nunca incluir vida visual.')
    props = [
        ('sword','Espada del Ratón',(20,8),(3,4),'Acero claro, guarda de latón y empuñadura de cuero. Hoja apuntando a la DERECHA; el motor gira la espada. Cuerpo aproximado de x=3 a x=16. No incluir mano ni estela.',1),
        ('apple','Manzana curativa',(16,16),(8,14),'Roja con hoja verde y brillo discreto; distinta del vestido. Flota suavemente en idle, sin texto.',4),
        ('fragment','Fragmento narrativo',(16,16),(8,14),'Papel antiguo con doblez y marcas abstractas, sin texto legible ni números. Los cinco recuerdos comparten el icono.',4),
        ('chest','Cofre de la espada',(24,24),(12,22),'Madera y herrajes dorados. Closed: cerrado; open: tapa levantándose y quedando abierta. No pintar la espada sobre cada fotograma del cofre.',4),
        ('refuge','Refugio: banco y farol',(40,32),(20,30),'Banco de madera con farol cálido. Reconocible como lugar de descanso sin símbolos de controles.',4),
        ('portal','Portal de paso',(56,56),(28,54),'Marco de piedra y entrada oscura; paso despejado en la base. Closed/open no deben ocultar el lugar de apoyo.',4),
        ('royal_door','Puerta real',(72,64),(36,61),'Piedra antigua, sello real y hojas de madera. Open muestra un paso hacia el vestíbulo. Sin rótulos ni flechas.',4),
        ('hole','Madriguera del bosque',(64,40),(32,23),'Boca ovalada entre tierra y raíces, oscuridad profunda y borde legible. Pivote en el CENTRO del hueco, no en la base del lienzo.',4),
        ('shortcut','Reja de atajo',(40,32),(20,30),'Reja con cerrojo: cerrado y abierto. El juego decide desde qué lado se puede abrir; no dibujar E.',4),
        ('tunnel','Boca de túnel para gatear',(40,32),(20,30),'Entrada baja y estrecha; raíces y piedra que sugieran agacharse. Sin flechas ni botones pintados.',4),
        ('tree','Árbol del bosque',(80,80),(40,76),'Tronco terroso y copa verde musgo con contorno escalonado. Luz suave en hojas; raíz de apoyo clara.',4),
        ('well','Pozo de las raíces',(48,48),(24,44),'Brocal de piedra y travesaño de madera, agua oscura debajo. Lugar reconocible del laberinto.',4),
        ('mill','Molino abandonado',(48,48),(24,44),'Rueda de molino pequeña deteriorada, madera húmeda y musgo; mismo volumen reservado que el pozo provisional.',4),
        ('throne','Trono del Rey Conejo',(64,64),(32,60),'Piedra, bordes dorados y tapizado borgoña; respaldo alto sin perder lectura de la arena.',4),
        ('cage','Jaula del Ratón',(40,40),(20,35),'Rejas y marco con interior TRANSPARENTE. El Ratón se dibuja en otro nodo; no incluirlo en la jaula.',4),
        ('house_mouse','Fachada de la casa del Ratón',(96,80),(48,74),'Casa acogedora de madera y raíces, puerta central y ventanas cálidas. Vacía inicialmente; no pintar al NPC en la fachada.',4),
        ('house_rabbit','Fachada de la casa del Conejo',(96,80),(48,74),'Fachada reconocible por motivos de conejo, misma puerta y volumen que la casa del Ratón. NO es una tienda.',4),
        ('house','Casa genérica / menú',(96,80),(48,74),'Casa de madera bajo raíces; versión de referencia para la ilustración del menú y la entrega anterior.',4),
        ('workshop','Entrada del taller oculto',(56,56),(28,54),'Entrada discreta con herramientas pequeñas y madera oscura; no revelar la mejora con un icono gigante.',4),
        ('torch','Antorcha',(24,40),(12,36),'Soporte de madera y llama cálida. Hacer solo llama y soporte: el halo suave lo añade el motor.',4),
        ('carrots','Grupo de zanahorias',(40,24),(20,22),'Hojas verdes y tierra con puntas naranjas. No incluir flores rosadas: estas identifican a las mandrágoras.',4),
        ('flowers','Flores decorativas',(32,24),(16,22),'Flores pequeñas en tonos cálidos; no imitar la señal brillante de las mandrágoras.',4),
        ('roots','Raíces colgantes',(64,56),(32,10),'Raíces leñosas desde arriba. Pivote de ANCLAJE en la parte superior, no a los pies.',4),
        ('rock','Roca con musgo',(32,24),(16,22),'Piedra terrosa con borde nítido, musgo discreto y sombra incorporada corta.',4),
        ('mushrooms','Grupo de hongos',(40,32),(20,29),'Hongos pequeños, sombreros rosados apagados y tallos claros.',4),
        ('table','Mesa de interior',(48,40),(24,35),'Mesa con vela, jarra y papel. Todo en una pieza; conservar espacio de paso.',4),
        ('bed','Cama',(48,48),(24,42),'Cama de madera con manta verde musgo, almohada y patas visibles.',4),
        ('shelf','Estante',(56,48),(28,43),'Libros, caja y frascos como un conjunto; sin productos de tienda ni precios.',4),
        ('rug','Alfombra',(64,40),(32,20),'Motivo sencillo borgoña y dorado. Vista superior: pivote en el centro del suelo, sin perspectiva frontal.',4),
    ]
    animated={'apple','fragment','refuge','tree','torch','carrots','flowers','mushrooms','table'}
    doors={'chest','portal','royal_door','shortcut','house','house_mouse','house_rabbit','workshop'}
    for ident,title,size,pivot,desc,team in props:
        states={'closed':anim(),'open':anim(4,16,False)} if ident in doors else {'idle':anim(4,5) if ident in animated else anim()}
        hook='src/actors/player/base/burrow_sword.gd' if ident=='sword' else 'src/presentation/environment/kingdom_prop.gd o burrow_decor.gd'
        add('props/'+ident,title,size,pivot,states,desc,hook,None,team)
    for material,desc in [('forest','hierba verde musgo'),('earth','tierra cálida con grano suave'),('wood','tablones de madera'),('stone','losas de piedra real')]:
        for i in range(1,4):
            add('terrain/%s_floor_%02d'%(material,i),'Suelo %s, variación %d'%(material,i),(16,16),(0,0),{'idle':anim()},'Tile repetible de '+desc+'. Bordes compatibles con las otras dos variaciones; sin líneas de cuadrícula dibujadas en la tierra o hierba.', 'src/presentation/environment/kingdom_surface.gd',None,5)
    for ident,title,desc in [
        ('wall','Pared de cueva','Ladrillos o piedra terrosa frontal, oscuro pero legible.'),
        ('cliff_front','Cara vertical de terraza','Estratos de tierra, raíces y sombra vertical; repetible en horizontal y vertical.'),
        ('stairs','Escalera / rampa','Peldaño de madera o piedra visto desde arriba oblicuo; brillo en el borde superior.'),
        ('void','Fondo del vacío','Negro azulado con textura muy tenue; nunca confundirse con suelo transitable.')]:
        add('terrain/'+ident,title,(16,16),(0,0),{'idle':anim()},desc,'src/presentation/environment/burrow_surface.gd, kingdom_surface.gd o src/world/kingdom_zone.gd',None,5)
    for ident,title in [('heart_full','Corazón lleno'),('heart_empty','Corazón vacío')]:
        add('ui/'+ident,title,(8,6),(0,0),{'idle':anim()},'Icono nítido. Corazón lleno rojo rosado con pequeño brillo; vacío oscuro y distinguible incluso sin color. Solo salud de Elizabeth.', 'src/ui/base/burrow_hud.gd',None,6)
    for ident,title in [('map_player','Jugador en minimapa'),('map_door','Puerta en minimapa'),('map_refuge','Refugio en minimapa')]:
        add('ui/'+ident,title,(8,8),(4,4),{'idle':anim()},'Símbolo simple y contrastado: jugador crema, puerta dorada, refugio verde. Sin texto. Se muestra a 8 px de pantalla.', 'src/ui/kingdom_minimap.gd',None,6)
    add('ui/menu_background','Ilustración del menú',(384,240),(0,0),{'idle':anim()},'Madriguera cálida a la derecha; reservar el 48 % izquierdo oscuro y tranquilo para título, descripción y botones. NO dibujar los textos ni los botones.', 'src/presentation/ui/burrow_menu_art.gd',None,6)
    add('ui/logo','Logo del juego',(432,156),(0,0),{'idle':anim()},'Texto exacto «Cider of Malus and Mort». Adaptar el logo gótico del equipo, con contraste sobre fondo oscuro y transparencia. Mantenerlo legible al reducirlo. Se admite ilustración de alta resolución, es una excepción al píxel de 3 unidades.', 'src/app/base/burrow_main.gd',None,6)
    effects=[('impact_fur','Impacto en pelo o carne'),('impact_root','Impacto en raíz'),('impact_stone','Impacto en piedra'),('blocked','Chispa de golpe bloqueado'),('heal','Curación'),('collect','Hallazgo de un objeto'),('upgrade','Espada reforzada'),('hurt','Daño a Elizabeth'),('dash','Rastro del dash'),('jump','Impulso de salto'),('land','Polvo de aterrizaje'),('crawl','Polvo de gateo')]
    for ident,title in effects:
        add('effects/'+ident,title,(32,32),(16,16),{'idle':anim(6,15,False)},'Partículas y destello sobre transparencia, contenido dentro del lienzo. Ningún número, corazón flotante ni barra de vida. El centro corresponde al punto de impacto.', 'src/presentation/effects/kingdom_fx.gd',None,6)
    for ident,title in [('leaf','Hoja del bosque'),('dust','Mota de polvo'),('spore','Espora del santuario')]:
        add('effects/'+ident,title,(8,8),(4,4),{'idle':anim(4,4)},'Partícula ligera sobre fondo transparente; no incluir un fondo atmosférico opaco.', 'src/presentation/effects/kingdom_atmosphere.gd',None,6)
    for ident,title in [('warning','Anuncio de impacto'),('wave','Onda expansiva'),('root','Raíz que emerge'),('bite','Mordida del rey'),('sink','Losa hundida')]:
        add('effects/'+ident,title,(64,64),(32,32),{'idle':anim(6,10)},'Efecto de área centrado. Interior mayormente transparente y borde contrastado; no esconder a Elizabeth. El motor ajusta el tamaño al radio del ataque y conserva su contorno de seguridad.', 'src/presentation/effects/kingdom_hazard_visual.gd y src/actors/enemies/kingdom_enemy.gd',None,6)
    for ident,title,duration,desc in [
        ('fall','Caída a la madriguera',3,'Elizabeth sin espada cae entre raíces. Movimiento vertical hacia abajo y transición al ambiente terroso.'),
        ('king_reveal','Aparición del rey',3,'Las estatuas callan y aparece la gran silueta del Rey Conejo. No representar victoria.'),
        ('liberation','Liberación y celebración',5,'La sombra abandona al rey; vuelve su aspecto amable, los conejos celebran y Elizabeth recibe el cuarto corazón. No dibujar el resumen de interfaz.')]:
        add('cinematics/'+ident,title,(384,240),(0,0),{'idle':anim(12,12/duration,False)},desc+' Reservar el cuarto inferior para subtítulos dibujados por el juego.', 'src/presentation/cinematics/kingdom_cinematic.gd',None,6)
    return ASSETS

def files(asset):
    for state,spec in asset['states'].items():
        for direction in asset['directions'] or ['']:
            name=state+('_'+direction if direction else '')+'.png'
            yield {'path':'assets/art/'+asset['id']+'/'+name, 'state':state,'direction':direction,
                   'width':asset['size'][0]*spec['frames'],'height':asset['size'][1],**spec}

def export():
    assets=build()
    folder=ROOT/'docs/design'
    folder.mkdir(parents=True,exist_ok=True)
    (folder/'catalogo_assets.json').write_text(json.dumps({'version':1,'assets':assets},ensure_ascii=False,indent=2),encoding='utf-8')
    runtime={a['id']:a for a in assets}
    target=ROOT/'src/presentation/art_catalog.gd'
    target.write_text('extends RefCounted\n## Generated by tools/design/catalog.py; shared with the student package.\nconst ENTRIES := '+json.dumps(runtime,ensure_ascii=False,indent='\t')+'\n',encoding='utf-8')
    for a in assets:
        d=ROOT/'assets/art'/a['id'];d.mkdir(parents=True,exist_ok=True)
    print(f'{len(assets)} asset families; {sum(1 for a in assets for _ in files(a))} exact PNG sheets.')

if __name__=='__main__': export()
