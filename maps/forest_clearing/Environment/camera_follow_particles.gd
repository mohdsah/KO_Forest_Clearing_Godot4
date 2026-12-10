extends GPUParticles3D
## Keeps a world-space particle volume (falling leaves) around the active
## camera, so a small particle count covers the whole map.

@export var follow_offset := Vector3(0, 6, 0)
@export var snap := 2.0


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := cam.global_position + follow_offset
	if snap > 0.0:
		p = p.snapped(Vector3.ONE * snap)
	global_position = p
