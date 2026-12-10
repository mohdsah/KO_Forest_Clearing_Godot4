@tool
class_name MonsterSpawnPoint
extends Marker3D
## Exact spot a monster appears. Place these BEHIND trees / bushes / rocks so
## monsters emerge into view. The forest generator keeps `clear_radius` free.

const Layout = preload("res://maps/forest_clearing/Shared/map_layout.gd")

@export var clear_radius := 1.6
## Relative chance of being picked inside its zone.
@export_range(0.0, 10.0) var weight := 1.0


func snap_to_ground() -> void:
	global_position.y = Layout.sample_height(global_position.x, global_position.z) + 0.05


## Spawn transform facing the zone centre (= towards the arena).
func get_spawn_transform(jitter := 0.6, rng: RandomNumberGenerator = null) -> Transform3D:
	var p := global_position
	if rng != null and jitter > 0.0:
		var a := rng.randf() * TAU
		p += Vector3(cos(a), 0, sin(a)) * rng.randf() * jitter
		p.y = Layout.sample_height(p.x, p.z) + 0.05
	var home := (get_parent() as Node3D).global_position if get_parent() is Node3D else Vector3.ZERO
	var dir := Vector3(home.x - p.x, 0, home.z - p.z)
	var b := Basis.looking_at(dir.normalized(), Vector3.UP) if dir.length() > 0.1 else Basis.IDENTITY
	return Transform3D(b, p)
