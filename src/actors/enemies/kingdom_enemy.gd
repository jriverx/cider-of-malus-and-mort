@tool
extends CharacterBody2D
const ART = preload("res://src/presentation/art_library.gd")
## All damage is internal. Visuals receive impacts, never health indicators.
signal impacted(amount: float, point: Vector2, material: String)
signal defeated(enemy: Node2D)
@export_enum("rabbit", "mandrake", "bug", "mandrake_boss", "statue", "king") var enemy_kind := "rabbit"
@export var max_health := 3.0
@export var body_radius := 17.0:
	set(value):
		body_radius = value
		if has_node("BodyFootprint"): $BodyFootprint.shape.radius = value
@export var warning_seconds := 0.8
@export var recovery_seconds := 2.0
@export var elevation := 0.0
@export var fallback_art_id := ""
@export var encounter_id := ""
var world: Node2D
var health := 3.0
var phase := "idle"
var attack := ""
var timer := 0.0
var duration := 1.0
var home := Vector2.ZERO
var start := Vector2.ZERO
var target := Vector2.ZERO
var direction := Vector2.DOWN
var cycles := 0
var captured := false
var hit_flash := 0.0
var visual: Node2D
var air_height := 0.0
var arena_owner := false
var roots: Array[Vector2] = []
var dead_emitted := false
var active := true
var underground_phase := false
var emergence_attack := "bite"

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	home = position
	health = max_health
	$BodyFootprint.shape = $BodyFootprint.shape.duplicate()
	$BodyFootprint.shape.radius = body_radius
	visual = $Visual
	if not fallback_art_id.is_empty(): visual.art_id = fallback_art_id
	visual.position.y = -elevation
	if Engine.is_editor_hint(): return
	set_phase("idle",1.0)

func setup(level: Node2D) -> void:
	world = level
	elevation = maxf(0,world.get_surface_height(position))
	z_index = int(elevation/32)*4+2

func set_active(value: bool) -> void:
	active = value
	set_phase("idle" if value else "dormant", 1.0)
	if is_instance_valid(visual): visual.modulate = Color.WHITE if value else Color("818187")

func is_boss() -> bool:
	return enemy_kind in ["mandrake_boss","statue","king"]

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or world == null or world.controls_locked or world.defeated or not active: return
	timer += delta
	hit_flash = maxf(0,hit_flash-delta)
	if phase == "dead":
		visual.modulate.a = maxf(0,1-timer/0.7)
		visual.anim_name = "dead"
		visual.art_animation = "dead"
		if timer >= 0.7 and not dead_emitted:
			dead_emitted = true
			defeated.emit(self)
			hide()
		return
	if position.distance_to(world.player.position) > 1100 and not is_boss(): return
	match enemy_kind:
		"rabbit": rabbit(delta)
		"mandrake": mandrake()
		"bug": bug(delta)
		_: boss(delta)
	visual.position = Vector2(0,-elevation-air_height)
	visual.facing = direction
	visual.anim_name = "hurt" if hit_flash > 0 else animation()
	visual.art_animation = external_animation()
	visual.modulate = Color(3,2.7,2.2) if hit_flash > 0.01 else Color.WHITE
	visual.visible = phase != "burrow"
	visual.position.x = sin(hit_flash*130)*5 if hit_flash > 0 else 0
	queue_redraw()

func external_animation() -> String:
	if hit_flash > 0: return "hurt"
	if is_boss():
		if phase == "warning": return "telegraph_"+attack
		return "idle" if phase == "reposition" else phase
	if enemy_kind == "bug" and phase == "roll": return "roll"
	return animation()

func animation() -> String:
	if enemy_kind == "mandrake_boss" and phase == "idle": return "recover"
	if phase == "warning": return "emerge" if "mandrake" in enemy_kind else "recover"
	if phase == "scream": return "scream"
	if phase in ["hop","leap"]: return "jump"
	if phase in ["roll","reposition"]: return "walk"
	if phase == "recover": return "recover"
	return "idle"

func set_phase(value: String, seconds: float) -> void:
	phase = value
	timer = 0
	duration = seconds
	queue_redraw()

func same_floor() -> bool:
	return world.same_height(elevation,world.player.support_elevation)

func contact() -> void:
	if same_floor() and air_height <= 30 and position.distance_to(world.player.position) <= body_radius+16:
		world.damage_player(false)

func move_safe(point: Vector2) -> void:
	var distance := position.distance_to(point)
	var steps := maxi(1,ceili(distance/5))
	var origin := position
	for i in range(1,steps+1):
		var next := origin.lerp(point,float(i)/steps)
		if world.can_move_at(next,elevation,body_radius): position = next
		else: break

func rabbit(delta: float) -> void:
	if phase == "idle" and timer >= duration:
		set_phase("warning",0.25)
	elif phase == "warning" and timer >= duration:
		start = position
		target = home+Vector2(96,0) if cycles%2 == 0 else home
		direction = start.direction_to(target)
		set_phase("hop",0.45)
		world.audio.play_cue("rabbit_jump")
	elif phase == "hop":
		move_safe(start.lerp(target,minf(1,timer/duration)))
		air_height = sin(minf(1,timer/duration)*PI)*26
		if timer >= duration:
			cycles += 1
			air_height = 0
			set_phase("idle",0.8)
	contact()

func mandrake() -> void:
	if phase == "idle" and same_floor() and position.distance_to(world.player.position) < 190:
		set_phase("warning",0.6)
		world.audio.play_cue("warning")
	elif phase == "warning" and timer >= duration:
		captured = false
		set_phase("scream",1.5)
		world.audio.play_cue("scream")
	elif phase == "scream":
		capture(105)
		if timer >= duration: set_phase("recover",2)
	elif phase == "recover" and timer >= duration: set_phase("idle",0)

func capture(radius: float) -> void:
	if captured or not same_floor() or position.distance_to(world.player.position) > radius: return
	if not world.clear_segment(position,world.player.position,elevation): return
	if world.damage_player(true):
		captured = true
		world.player.stun(1)
		world.fx.ring(world.player.position-Vector2(0,elevation),Color("dd91c1"),48)

func bug(delta: float) -> void:
	if phase == "idle" and timer >= duration:
		direction = position.direction_to(world.player.position) if same_floor() else Vector2.RIGHT
		set_phase("roll",2)
		world.audio.play_cue("roll")
	elif phase == "roll":
		var before := position
		move_safe(position+direction*115*delta)
		if position.distance_to(before) < 0.1: direction = -direction
		if timer >= duration: set_phase("idle",1)
	contact()

func boss(delta: float) -> void:
	if phase == "idle":
		if timer >= duration:
			begin_pattern()
	elif phase == "warning":
		if timer >= duration: execute_pattern()
	elif phase == "scream":
		capture(155)
		if timer >= duration: recover()
	elif phase == "roots":
		if timer >= 0.1:
			for p in roots: world.add_hazard("root",p,Vector2.ZERO,55,0.6,elevation,self)
			if health <= max_health/2:
				set_phase("scream",1.5)
				world.audio.play_cue("scream")
			else: recover()
	elif phase == "hop" or phase == "leap":
		var progress := minf(1,timer/duration)
		# A leap crosses temporarily missing tiles and lands on its announced point.
		position = world.clamp_arena(start.lerp(target,progress),body_radius+8)
		air_height = sin(progress*PI)*(100 if attack != "hop" else 28)
		if timer >= duration:
			air_height = 0
			if attack != "hop":
				world.add_hazard("wave",position,Vector2.ZERO,420,1.1,elevation,self)
				world.audio.play_cue("stomp")
				world.fx.burst(position,Color("c9ae8b"),32,180)
				if enemy_kind == "king": world.sink_tiles(target,self)
			recover()
	elif phase == "bite":
		world.add_hazard("bite",target,direction,74,0.25,elevation,self)
		recover()
	elif phase == "burrow":
		if timer >= duration:
			position = target
			start = position
			attack = emergence_attack
			target = world.clamp_arena(world.player.position,body_radius+8)
			direction = start.direction_to(target)
			if attack == "bite": target = start+direction*minf(180,start.distance_to(target))
			visual.show()
			set_phase("warning",maxf(0.7,warning_seconds))
			world.audio.play_cue("warning")
	elif phase == "recover" and timer >= duration:
		set_phase("idle",0.55)
	if enemy_kind == "statue": contact()

func begin_pattern() -> void:
	cycles += 1
	start = position
	target = world.clamp_arena(world.player.position,body_radius+8)
	direction = start.direction_to(target)
	roots.clear()
	match enemy_kind:
		"mandrake_boss":
			attack = "scream" if cycles%2 else "roots"
			roots.assign([target,target+Vector2(110,0),target+Vector2(-110,0)])
		"statue":
			attack = "hop" if cycles%2 else "leap"
			if attack == "hop": target = start+direction*minf(110,start.distance_to(target))
		"king":
			underground_phase = underground_phase or health <= max_health/2.0
			emergence_attack = "bite" if cycles%2 else "leap"
			attack = "burrow" if underground_phase else emergence_attack
			if attack == "bite": target = start+direction*minf(180,start.distance_to(target))
	set_phase("warning",maxf(0.7,warning_seconds))
	world.audio.play_cue("warning")

func execute_pattern() -> void:
	captured = false
	match attack:
		"scream":
			set_phase("scream",1.5)
			world.audio.play_cue("scream")
			if health <= max_health/2:
				for p in roots: world.add_hazard("root",p,Vector2.ZERO,55,0.8,elevation,self)
		"roots": set_phase("roots",0.2)
		"hop":
			set_phase("hop",0.45)
		"leap": set_phase("leap",0.6)
		"bite": set_phase("bite",0.2)
		"burrow":
			set_phase("burrow",1.0)
			visual.hide()
			world.start_burrow_hazards(self)

func recover() -> void:
	set_phase("recover",recovery_seconds)
	if enemy_kind == "statue": world.release_heavy_attack(self)

func take_hit(amount := 1.0, push := Vector2.ZERO) -> bool:
	if not active or health <= 0 or world.controls_locked: return false
	if is_boss() and phase != "recover":
		world.fx.burst(position-Vector2(0,elevation+30),Color("abc8d0"),7,80,"blocked")
		world.audio.play_cue("blocked")
		return false
	var actual := amount * (0.5 if enemy_kind == "bug" and phase == "roll" else 1.0)
	health = maxf(0,health-actual)
	hit_flash = 0.12
	var material := "stone" if enemy_kind == "statue" else ("root" if "mandrake" in enemy_kind else "fur")
	impacted.emit(actual,position,material)
	world.fx.burst(position-Vector2(0,elevation+28),Color("e7c9a1") if material == "stone" else Color("f0a0a0"),18,150,"impact_"+material)
	world.fx.ring(position-Vector2(0,elevation+20),Color("fff0c4"),40)
	world.audio.play_cue("hit_"+material)
	if not is_boss(): move_safe(position+push.normalized()*18)
	if health <= 0:
		set_phase("dead",0.7)
		world.release_heavy_attack(self)
		world.audio.play_cue("enemy_defeat")
		# Cancel owned hazards immediately; victory is emitted after disappearance.
		world.cancel_enemy_hazards(self)
	return true

func _draw() -> void:
	if health <= 0 or phase == "burrow": return
	draw_set_transform(Vector2(0,-elevation),0,Vector2(1,0.35))
	draw_circle(Vector2.ZERO,body_radius+6,Color(0.08,0.05,0.09,0.5))
	draw_set_transform(Vector2(0,-elevation))
	if phase == "recover" and is_boss():
		# Open petals / falling stone dust signal a physical opening, not health.
		for i in 4:
			var p := Vector2.from_angle(i*PI/2+timer)*float(body_radius+12)
			draw_rect(Rect2(p,Vector2(6,6)),Color("f8df9f"))
	if phase == "warning":
		var c := Color(1,0.58,0.38,0.8)
		if enemy_kind == "mandrake_boss" and health <= max_health/2:
			warning_art(Vector2.ZERO,155)
			draw_arc(Vector2.ZERO,155,0,TAU,40,Color("e7c295"),3)
		if attack == "scream" and health <= max_health/2:
			for p in roots: draw_arc(p-position,55,0,TAU,24,c,3)
		if attack in ["leap","hop","burrow"]:
			warning_art(target-position,90)
			draw_arc(target-position,90,0,TAU,40,c,3)
			draw_circle(target-position,90,Color(0.9,0.3,0.25,0.1))
		elif attack == "bite":
			warning_art(target-position,70)
			draw_line(Vector2.ZERO,target-position,c,12)
			draw_arc(target-position,70,0,TAU,28,c,3)
		elif attack == "roots":
			for p in roots: warning_art(p-position,55)
			for p in roots: draw_arc(p-position,55,0,TAU,24,c,3)
		elif "mandrake" in enemy_kind:
			warning_art(Vector2.ZERO,155 if is_boss() else 105)
			draw_arc(Vector2.ZERO,155 if is_boss() else 105,0,TAU,40,Color("e7c295"),2)
	if phase == "scream":
		var radius := 155 if is_boss() else 105
		for i in 3:
			draw_arc(Vector2.ZERO,fmod(timer*100+i*radius/3.0,radius),0,TAU,32,Color(0.88,0.58,0.79,0.65),3)

func warning_art(center: Vector2, radius: float) -> void:
	ART.draw_rect(self,"effects/warning",Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2),timer)
