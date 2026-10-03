extends Node2D
const ART = preload("res://src/presentation/art_library.gd")
var animations: Array[Dictionary] = []

func play_art(point: Vector2, id: String) -> bool:
	if ART.sample("effects/"+id).is_empty(): return false
	animations.append({"p":point,"id":"effects/"+id,"age":0.0})
	return true
## Replaceable action particles, always projected at the actual impact elevation.
var particles: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 83327
	z_index = 100

func burst(point: Vector2, tint: Color, count := 12, speed := 100.0, art := "") -> void:
	if not art.is_empty() and play_art(point,art): return
	for i in mini(count,240-particles.size()):
		particles.append({"p":point,"v":Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(speed*0.3,speed),"life":0.45,"color":tint,"size":3 if i%3 else 6})

func ring(point: Vector2, tint: Color, radius := 60.0, art := "") -> void:
	if not art.is_empty() and play_art(point,art): return
	rings.append({"p":point,"life":0.5,"color":tint,"radius":radius})

func _process(delta: float) -> void:
	for i in range(animations.size()-1,-1,-1):
		animations[i].age += delta
		if animations[i].age >= 0.4: animations.remove_at(i)
	for i in range(particles.size()-1,-1,-1):
		var p: Dictionary = particles[i]
		p.life -= delta
		p.p += p.v*delta
		p.v.y += delta*90
		if p.life <= 0: particles.remove_at(i)
	for i in range(rings.size()-1,-1,-1):
		rings[i].life -= delta
		if rings[i].life <= 0: rings.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for effect in animations:
		draw_set_transform(effect.p)
		ART.draw(self,effect.id,"idle",Vector2.DOWN,effect.age)
	draw_set_transform(Vector2.ZERO)
	for p in particles:
		var c: Color = p.color
		c.a = minf(1,p.life*4)
		draw_rect(Rect2((p.p/3).floor()*3,Vector2.ONE*p.size),c)
	for r in rings:
		var c: Color = r.color
		c.a *= r.life*2
		draw_arc(r.p,r.radius*(1-r.life*2),0,TAU,32,c,3)
