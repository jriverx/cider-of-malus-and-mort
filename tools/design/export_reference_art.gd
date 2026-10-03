extends SceneTree
## Render the existing procedural game art to transparent PNGs and animation strips.
## This is a reference export, not empty delivery templates or newly designed art.
const DEST := "res://.artifacts/design_reference/"
const ACTOR = preload("res://src/presentation/characters/kingdom_actor_visual.gd")
const DECOR = preload("res://src/presentation/environment/burrow_decor.gd")
const PROP = preload("res://src/presentation/environment/kingdom_prop.gd")
var viewport: SubViewport
var stage: Node2D
var images := 0

class SwordOwner extends CharacterBody2D:
	enum State { GROUNDED, AIRBORNE, FALLING, FINISHED, STUNNED }
	var state := State.GROUNDED
	var facing := Vector2.RIGHT
	var visual: Node2D

class HazardWorld extends Node2D:
	var hazards: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func mount(node: Node, cell: Vector2i, pivot: Vector2, factor := 1.0) -> void:
	for child in stage.get_children():
		stage.remove_child(child)
		child.free()
	viewport.size = cell
	stage.position = pivot
	stage.scale = Vector2.ONE*factor/3.0
	stage.add_child(node)
	node.process_mode = Node.PROCESS_MODE_DISABLED
	if node is Control: node.size = Vector2(cell)*3

func frame(node: Node) -> Image:
	if node is CanvasItem: node.queue_redraw()
	for child in node.get_children():
		if child is CanvasItem: child.queue_redraw()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func sheet(node: Node, name: String, frames: int, fps: float, update: Callable) -> void:
	var cell := viewport.size
	var strip := Image.create(cell.x*frames,cell.y,false,Image.FORMAT_RGBA8)
	var first_data := PackedByteArray()
	var animated := false
	var saved_sprite := false
	for index in frames:
		update.call(float(index)/fps)
		var picture := await frame(node)
		if index == 0: first_data = picture.get_data()
		elif picture.get_data() != first_data: animated = true
		strip.blit_rect(picture,Rect2i(Vector2i.ZERO,cell),Vector2i(index*cell.x,0))
		if not saved_sprite and picture.get_used_rect().size != Vector2i.ZERO:
			picture.save_png(DEST+"assets/"+name+".png")
			saved_sprite = true
			images += 1
	if frames > 1 and animated:
		strip.save_png(DEST+"animaciones/"+name+"_%dcuadros_%sfps.png" % [frames,str(snappedf(fps,0.01))])
		images += 1

func run() -> void:
	DirAccess.make_dir_recursive_absolute(DEST+"assets")
	DirAccess.make_dir_recursive_absolute(DEST+"animaciones")
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(viewport)
	stage = Node2D.new()
	viewport.add_child(stage)
	for kind in ["elizabeth","rabbit","mandrake","mouse","npc","smith","bug","statue","king","mandrake_boss"]:
		var large: bool = kind in ["king","mandrake_boss","statue"]
		var cell := Vector2i(96,96) if large else Vector2i(40,40)
		var pivot := Vector2(cell.x/2.0,cell.y-8)
		var states: Array = ["idle"]
		if kind in ["elizabeth","rabbit"]: states = ["idle","walk","jump","attack","hurt","dead"] if kind == "elizabeth" else ["idle","recover","jump","hurt","dead"]
		elif kind in ["mandrake","mandrake_boss"]: states = ["idle","emerge","scream","recover","hurt","dead"]
		elif kind in ["bug","statue","king"]: states = ["idle","walk","jump","hurt","dead"]
		var directions := {"abajo":Vector2.DOWN,"arriba":Vector2.UP,"izquierda":Vector2.LEFT,"derecha":Vector2.RIGHT} if kind == "elizabeth" else {"frente":Vector2.DOWN}
		for direction in directions:
			for state in states:
				var node := Node2D.new()
				node.set_script(ACTOR)
				node.actor_kind = "mandrake" if kind == "mandrake_boss" else kind
				node.anim_name = state
				node.facing = directions[direction]
				mount(node,cell,pivot,2.6 if kind == "mandrake_boss" else 1.0)
				await sheet(node,kind+"_"+state+"_"+direction,6,10,func(t: float):
					node.time = t
					node.animation_time = t
					node.modulate.a = maxf(0,1-t/0.7) if state == "dead" else 1.0
				)
		print("EXPORTED actor: "+kind)
	for kind in ["torch","carrots","roots","house","door","rock","mushrooms","table","bed","shelf","rug","flowers"]:
		for opened in ([false,true] if kind in ["house","door"] else [false]):
			var node := Node2D.new()
			node.set_script(DECOR)
			node.kind = kind
			node.opened = opened
			mount(node,Vector2i(144,144),Vector2(72,92))
			await sheet(node,"decor_"+kind+("_abierta" if opened else ""),6,10,func(t: float):
				node.time = t
				node.door_open_amount = minf(1,t*5) if opened else 0
			)
	for kind in ["apple","fragment","chest","portal","hole","refuge","shortcut","tunnel","tree","well","throne","captive_mouse"]:
		for opened in ([false,true] if kind in ["chest","shortcut"] else [false]):
			var node := Node2D.new()
			node.set_script(PROP)
			if kind == "captive_mouse":
				var captive: Node = load("res://scenes/actors/npcs/captive_mouse.tscn").instantiate()
				for child in captive.get_node("Presentation/Fallback").get_children():
					node.add_child(child.duplicate())
				captive.free()
			node.kind = kind
			node.opened = opened
			mount(node,Vector2i(144,144),Vector2(72,104))
			await sheet(node,"objeto_"+kind+("_abierto" if opened else ""),6,10,func(t: float): node.t = t)
	for material in ["earth","wood","stone","forest"]:
		var node := Node2D.new()
		node.set_script(preload("res://src/presentation/environment/kingdom_surface.gd"))
		node.terrain_material = material
		node.forest = material == "forest"
		node.region = Rect2(0,0,144,144)
		mount(node,Vector2i(48,49),Vector2.ZERO)
		await sheet(node,"suelo_"+material,1,1,func(_t: float): pass)
	var owner := SwordOwner.new()
	owner.visual = Node2D.new()
	owner.add_child(owner.visual)
	var sword := Node2D.new()
	sword.set_script(preload("res://src/actors/player/base/burrow_sword.gd"))
	owner.add_child(sword)
	mount(owner,Vector2i(64,64),Vector2(28,36))
	sword.aim = Vector2.RIGHT
	sword.swing_direction = Vector2.RIGHT
	await sheet(owner,"espada_corte_derecha",6,6/0.22,func(t: float): sword.swing_remaining = maxf(0.001,0.22-t))
	for cue in ["impacto","bloqueado","curacion","polvo"]:
		var node := Node2D.new()
		node.set_script(preload("res://src/presentation/effects/kingdom_fx.gd"))
		mount(node,Vector2i(80,80),Vector2(40,40))
		if cue == "curacion": node.ring(Vector2.ZERO,Color("b7e7b2"),90)
		else: node.burst(Vector2.ZERO,Color("abc8d0") if cue == "bloqueado" else (Color("dcbe8c") if cue == "polvo" else Color("f0a0a0")),18,100)
		await sheet(node,"efecto_"+cue,6,15,func(_t: float): node._process(1.0/15))
	for hazard in ["wave","sink","root","bite","falling_bug"]:
		var world := HazardWorld.new()
		world.hazards.append({"point":Vector2.ZERO,"height":0.0,"kind":hazard,"radius":90.0,"age":0.0,"life":1.5})
		var node := Node2D.new()
		node.set_script(preload("res://src/presentation/effects/kingdom_hazard_visual.gd"))
		node.world = world
		world.add_child(node)
		mount(world,Vector2i(96,144),Vector2(48,100))
		await sheet(world,"ataque_"+hazard,8,5,func(t: float): world.hazards[0].age = t)
	for full in [true,false]:
		var hearts = preload("res://src/ui/base/burrow_hud.gd").HeartRow.new()
		hearts.max_hearts = 1
		hearts.hearts = 1 if full else 0
		mount(hearts,Vector2i(8,6),Vector2.ZERO)
		await sheet(hearts,"corazon_"+("lleno" if full else "vacio"),1,1,func(_t: float): pass)
	var menu := Control.new()
	menu.set_script(preload("res://src/presentation/ui/burrow_menu_art.gd"))
	mount(menu,Vector2i(384,240),Vector2.ZERO)
	menu._layout()
	await sheet(menu,"fondo_menu",1,1,func(_t: float): pass)
	for movie in ["fall","king_reveal","liberation"]:
		var node := Control.new()
		node.set_script(preload("res://src/presentation/cinematics/kingdom_cinematic.gd"))
		node.kind = movie
		mount(node,Vector2i(384,240),Vector2.ZERO)
		await sheet(node,"cinematica_"+movie,12,4 if movie != "liberation" else 2.4,func(t: float):
			node.clock = t
			node._process(0)
		)
	print("REFERENCE EXPORT: %d PNG files" % images)
	viewport.queue_free()
	await process_frame
	quit()
