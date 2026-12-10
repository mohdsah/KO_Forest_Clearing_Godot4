class_name CombatFeedback
extends Node3D
## Pooled combat feedback (no particles, no allocations in combat):
##  * floating damage / heal / MISS numbers (Label3D pool)
##  * short additive hit sparks (quad pool)
##  * combat log lines -> `logged` signal (HUD combat log)
## Found by other systems through the "combat_feedback" group.

signal logged(text: String, color: Color)

@export var pool_size := 24
@export var spark_pool := 8
@export var number_lifetime := 1.0

var _labels: Array[Label3D] = []
var _label_age: PackedFloat32Array = PackedFloat32Array()
var _sparks: Array[MeshInstance3D] = []
var _spark_age: PackedFloat32Array = PackedFloat32Array()
var _next_label := 0
var _next_spark := 0


func _ready() -> void:
	add_to_group(&"combat_feedback")
	top_level = true
	for i in pool_size:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.006
		l.font_size = 44
		l.outline_size = 10
		l.outline_modulate = Color(0, 0, 0, 0.9)
		l.visible = false
		add_child(l)
		_labels.append(l)
	_label_age.resize(pool_size)
	_label_age.fill(-1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true
	mat.albedo_color = Color(1.0, 0.85, 0.5)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	quad.material = mat
	for i in spark_pool:
		var s := MeshInstance3D.new()
		s.mesh = quad
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visible = false
		add_child(s)
		_sparks.append(s)
	_spark_age.resize(spark_pool)
	_spark_age.fill(-1.0)


func show_text(pos: Vector3, text: String, color: Color, big := false) -> void:
	var i := _next_label
	_next_label = (_next_label + 1) % pool_size
	var l := _labels[i]
	l.text = text
	l.modulate = color
	l.font_size = 60 if big else 44
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
	l.visible = true
	_label_age[i] = 0.0


func show_damage(pos: Vector3, amount: float, crit := false, color := Color(1.0, 0.92, 0.4)) -> void:
	show_text(pos, ("%d!" if crit else "%d") % int(round(amount)), color if not crit else Color(1.0, 0.55, 0.1), crit)
	spark(pos - Vector3.UP * 0.6, color)


func show_heal(pos: Vector3, amount: float) -> void:
	show_text(pos, "+%d" % int(round(amount)), Color(0.45, 1.0, 0.45))


func spark(pos: Vector3, color := Color(1.0, 0.85, 0.5)) -> void:
	var i := _next_spark
	_next_spark = (_next_spark + 1) % spark_pool
	var s := _sparks[i]
	s.global_position = pos
	s.visible = true
	_spark_age[i] = 0.0


func log_line(text: String, color := Color(0.95, 0.9, 0.75)) -> void:
	logged.emit(text, color)


func active_numbers() -> int:
	var n := 0
	for a in _label_age:
		if a >= 0.0:
			n += 1
	return n


func _process(delta: float) -> void:
	for i in _labels.size():
		if _label_age[i] < 0.0:
			continue
		_label_age[i] += delta
		var l := _labels[i]
		var t := _label_age[i] / number_lifetime
		l.global_position.y += delta * 1.3
		l.modulate.a = clampf(1.6 - t * 1.6, 0.0, 1.0)
		if t >= 1.0:
			l.visible = false
			_label_age[i] = -1.0
	for i in _sparks.size():
		if _spark_age[i] < 0.0:
			continue
		_spark_age[i] += delta
		var t := _spark_age[i] / 0.18
		_sparks[i].scale = Vector3.ONE * (0.4 + t * 0.9)
		if t >= 1.0:
			_sparks[i].visible = false
			_spark_age[i] = -1.0
