extends Node3D
## Lightweight projectile visual (one unshaded sphere, no particles). Homes on
## its target; calls `on_hit` on arrival. Gameplay damage happens in the
## callback, so the hit lands when the projectile actually arrives.

var target: Node3D
var speed := 20.0
var on_hit: Callable
var _life := 4.0


static func spawn(parent: Node, from: Vector3, p_target: Node3D, p_speed: float, color: Color, callback: Callable) -> Node3D:
	var p: Node3D = load("res://characters/skills/skill_projectile.gd").new()
	p.target = p_target
	p.speed = p_speed
	p.on_hit = callback
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	sphere.radial_segments = 8
	sphere.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	sphere.material = mat
	mi.mesh = sphere
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	parent.add_child(p)
	p.global_position = from
	return p


func _physics_process(delta: float) -> void:
	_life -= delta
	if target == null or not is_instance_valid(target) or _life <= 0.0:
		queue_free()
		return
	var goal := target.global_position + Vector3.UP * 1.0
	var to := goal - global_position
	var step := speed * delta
	if to.length() <= step + 0.3:
		global_position = goal
		if on_hit.is_valid():
			on_hit.call()
		queue_free()
		return
	global_position += to.normalized() * step
