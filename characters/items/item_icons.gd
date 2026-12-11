class_name ItemIcons
extends RefCounted
## V5: original procedural item icons (64 x 64), drawn pixel by pixel from
## simple shapes - no external art. Cached per item id.
## get_icon(item) returns the item's own `icon` texture when one is set.

const S := 64
static var _cache := {}


static func get_icon(item: Resource) -> Texture2D:
	if item == null:
		return null
	if item.icon != null:
		return item.icon
	if _cache.has(item.id):
		return _cache[item.id]
	var tex := ImageTexture.create_from_image(draw(item.icon_kind, item.icon_color, item.rarity_color()))
	_cache[item.id] = tex
	return tex


static func coin_icon() -> Texture2D:
	if not _cache.has("__gold"):
		_cache["__gold"] = ImageTexture.create_from_image(draw("coin", Color(1.0, 0.78, 0.2), Color(1, 0.85, 0.3)))
	return _cache["__gold"]


static func draw(kind: String, c: Color, rarity: Color) -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	# Background: dark vignette tinted by rarity.
	for y in S:
		for x in S:
			var d := Vector2(x - 31.5, y - 31.5).length() / 45.0
			img.set_pixel(x, y, Color(0.09, 0.07, 0.05).lerp(rarity * 0.35, clampf(0.55 - d, 0.0, 0.55)))
	var dark := c.darkened(0.55)
	var lite := c.lightened(0.35)
	var wood := Color(0.45, 0.29, 0.15)
	var gold := Color(0.95, 0.75, 0.25)
	match kind:
		"sword", "dagger", "greatsword":
			var len_ := 34.0 if kind == "sword" else (24.0 if kind == "dagger" else 42.0)
			var w := 4.5 if kind != "greatsword" else 6.0
			var tip := Vector2(50, 14)
			var base := tip + Vector2(-1, 1).normalized() * len_
			_line(img, base, tip, w + 2, dark)
			_line(img, base, tip, w, lite)
			_line(img, base + Vector2(-6, -6), base + Vector2(6, 6), 4, gold)
			_line(img, base, base + Vector2(-9, 9), 4, wood)
			_circle(img, base + Vector2(-10, 10), 3, gold)
		"axe":
			_line(img, Vector2(18, 54), Vector2(42, 14), 5, wood)
			_poly(img, [Vector2(34, 10), Vector2(54, 14), Vector2(50, 34), Vector2(38, 26)], dark)
			_poly(img, [Vector2(36, 13), Vector2(51, 16), Vector2(48, 30), Vector2(39, 24)], c)
		"mace":
			_line(img, Vector2(18, 54), Vector2(38, 24), 5, wood)
			_circle(img, Vector2(42, 20), 11, dark)
			_circle(img, Vector2(42, 20), 9, c)
			for a in 6:
				var dir := Vector2.from_angle(a * TAU / 6.0)
				_circle(img, Vector2(42, 20) + dir * 11, 3, lite)
		"staff":
			_line(img, Vector2(16, 58), Vector2(44, 16), 5, wood)
			_circle(img, Vector2(46, 14), 8, dark)
			_circle(img, Vector2(46, 14), 6, c)
			_circle(img, Vector2(44, 12), 2, Color(1, 1, 1, 0.9))
		"shield":
			_poly(img, [Vector2(14, 12), Vector2(50, 12), Vector2(48, 36), Vector2(32, 56), Vector2(16, 36)], dark)
			_poly(img, [Vector2(18, 15), Vector2(46, 15), Vector2(44, 34), Vector2(32, 51), Vector2(20, 34)], c)
			_line(img, Vector2(32, 16), Vector2(32, 48), 3, gold)
			_line(img, Vector2(21, 27), Vector2(43, 27), 3, gold)
		"shield_round":
			_circle(img, Vector2(32, 32), 22, dark)
			_circle(img, Vector2(32, 32), 19, c)
			_circle(img, Vector2(32, 32), 6, Color(0.7, 0.7, 0.74))
		"helmet", "cap":
			_poly(img, _arc(Vector2(32, 38), 20, PI, TAU), dark)
			_poly(img, _arc(Vector2(32, 38), 17, PI, TAU), c)
			_rect(img, Rect2(11, 36, 42, 6), dark)
			if kind == "helmet":
				_rect(img, Rect2(14, 38, 36, 16), c)
				_rect(img, Rect2(18, 42, 28, 3), Color(0.05, 0.05, 0.05))
				_rect(img, Rect2(30, 42, 4, 12), Color(0.05, 0.05, 0.05))
		"armor", "robe":
			var body := [Vector2(20, 12), Vector2(44, 12), Vector2(54, 22), Vector2(48, 28), Vector2(46, 54), Vector2(18, 54), Vector2(16, 28), Vector2(10, 22)]
			if kind == "robe":
				body = [Vector2(22, 10), Vector2(42, 10), Vector2(52, 22), Vector2(46, 26), Vector2(52, 58), Vector2(12, 58), Vector2(18, 26), Vector2(12, 22)]
			_poly(img, body, dark)
			_poly(img, _shrink(body, 2.5), c)
			_poly(img, [Vector2(27, 12), Vector2(37, 12), Vector2(32, 20)], dark)
			_line(img, Vector2(32, 22), Vector2(32, 52), 2, dark)
		"cape":
			_poly(img, [Vector2(22, 10), Vector2(42, 10), Vector2(52, 56), Vector2(12, 56)], dark)
			_poly(img, [Vector2(24, 13), Vector2(40, 13), Vector2(48, 53), Vector2(16, 53)], c)
			_circle(img, Vector2(32, 12), 4, gold)
		"gloves":
			_poly(img, [Vector2(18, 54), Vector2(18, 30), Vector2(22, 14), Vector2(28, 14), Vector2(30, 26), Vector2(34, 12), Vector2(40, 12), Vector2(40, 26), Vector2(48, 26), Vector2(46, 40), Vector2(40, 54)], dark)
			_poly(img, [Vector2(21, 51), Vector2(21, 31), Vector2(24, 17), Vector2(27, 17), Vector2(29, 30), Vector2(35, 15), Vector2(38, 15), Vector2(38, 29), Vector2(45, 29), Vector2(43, 40), Vector2(38, 51)], c)
			_rect(img, Rect2(18, 46, 23, 8), lite)
		"boots":
			_poly(img, [Vector2(20, 10), Vector2(36, 10), Vector2(36, 40), Vector2(54, 46), Vector2(54, 56), Vector2(18, 56)], dark)
			_poly(img, [Vector2(23, 13), Vector2(33, 13), Vector2(33, 42), Vector2(51, 48), Vector2(51, 53), Vector2(21, 53)], c)
			_rect(img, Rect2(20, 14, 16, 5), lite)
		"earring":
			_line(img, Vector2(32, 10), Vector2(32, 26), 2, gold)
			_circle(img, Vector2(32, 10), 4, gold)
			_poly(img, [Vector2(32, 24), Vector2(42, 38), Vector2(32, 54), Vector2(22, 38)], dark)
			_poly(img, [Vector2(32, 28), Vector2(39, 38), Vector2(32, 50), Vector2(25, 38)], c)
		"necklace":
			for a in 16:
				var p := Vector2(32, 18) + Vector2(cos(PI * a / 15.0) * 20, sin(PI * a / 15.0) * 18)
				_circle(img, p, 2, gold)
			_circle(img, Vector2(32, 42), 8, dark)
			_circle(img, Vector2(32, 42), 6, c)
		"ring":
			_circle(img, Vector2(32, 38), 16, gold.darkened(0.3))
			_circle(img, Vector2(32, 38), 12, gold)
			_circle(img, Vector2(32, 38), 8, Color(0.09, 0.07, 0.05))
			_circle(img, Vector2(32, 20), 8, dark)
			_circle(img, Vector2(32, 20), 6, c)
		"belt":
			_rect(img, Rect2(6, 26, 52, 12), dark)
			_rect(img, Rect2(6, 28, 52, 8), c)
			_rect(img, Rect2(26, 23, 12, 18), gold)
			_rect(img, Rect2(29, 26, 6, 12), c.darkened(0.3))
		"potion", "potion_large":
			var r := 13.0 if kind == "potion" else 17.0
			_rect(img, Rect2(27, 10, 10, 12), Color(0.8, 0.85, 0.9))
			_rect(img, Rect2(26, 7, 12, 5), wood)
			_circle(img, Vector2(32, 54 - r), r + 2, Color(0.75, 0.82, 0.88))
			_circle(img, Vector2(32, 54 - r), r, c)
			_circle(img, Vector2(27, 48 - r), r * 0.3, Color(1, 1, 1, 0.75))
		"fang", "claw":
			var pts := [Vector2(20, 12), Vector2(34, 12), Vector2(46, 52), Vector2(40, 54)] if kind == "fang" else [Vector2(14, 16), Vector2(30, 10), Vector2(52, 30), Vector2(54, 54), Vector2(40, 32)]
			_poly(img, pts, dark)
			_poly(img, _shrink(pts, 2.0), c)
		"silk":
			for i in 5:
				_circle(img, Vector2(32, 32), 22 - i * 4, c if i % 2 == 0 else dark)
			_line(img, Vector2(32, 32), Vector2(56, 58), 2, c)
		"hide":
			var h := [Vector2(14, 16), Vector2(26, 10), Vector2(40, 12), Vector2(52, 20), Vector2(48, 46), Vector2(36, 54), Vector2(20, 52), Vector2(10, 38)]
			_poly(img, h, dark)
			_poly(img, _shrink(h, 3.0), c)
		"feather":
			_line(img, Vector2(14, 56), Vector2(48, 10), 2, lite)
			for i in 9:
				var p := Vector2(16, 53).lerp(Vector2(46, 13), float(i) / 8.0)
				_line(img, p, p + Vector2(-10, -4), 4, c)
				_line(img, p, p + Vector2(6, 8), 4, dark)
		"herb":
			_line(img, Vector2(32, 58), Vector2(32, 26), 3, dark)
			for k in 5:
				var a := -PI * 0.5 + (k - 2) * 0.55
				var tip := Vector2(32, 34) + Vector2.from_angle(a) * 24.0
				_poly(img, [Vector2(32, 36), Vector2(32, 36).lerp(tip, 0.5) + Vector2.from_angle(a + PI * 0.5) * 6.0, tip, Vector2(32, 36).lerp(tip, 0.5) - Vector2.from_angle(a + PI * 0.5) * 6.0], c if k % 2 == 0 else lite)
			_circle(img, Vector2(32, 18), 4, Color(0.95, 0.95, 1.0))
		"crate":
			_rect(img, Rect2(12, 20, 40, 34), dark)
			_rect(img, Rect2(14, 22, 36, 30), c)
			_line(img, Vector2(14, 22), Vector2(50, 52), 3, dark)
			_line(img, Vector2(50, 22), Vector2(14, 52), 3, dark)
			_rect(img, Rect2(10, 14, 44, 8), lite)
		"coin":
			for i in 3:
				var cc := Vector2(26 + i * 6, 42 - i * 10)
				_circle(img, cc, 13, c.darkened(0.35))
				_circle(img, cc, 11, c)
				_circle(img, cc, 5, c.lightened(0.3))
		_:
			_rect(img, Rect2(16, 20, 32, 32), dark)
			_rect(img, Rect2(18, 22, 28, 28), c)
			_rect(img, Rect2(26, 14, 12, 8), c.darkened(0.2))
	return img


# ------------------------------------------------------------- primitives
static func _poly(img: Image, pts: Array, col: Color) -> void:
	var p := PackedVector2Array(pts)
	var r := Rect2(p[0], Vector2.ZERO)
	for v in p:
		r = r.expand(v)
	for y in range(maxi(0, int(r.position.y)), mini(S, int(r.end.y) + 1)):
		for x in range(maxi(0, int(r.position.x)), mini(S, int(r.end.x) + 1)):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), p):
				_blend(img, x, y, col)


static func _circle(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(maxi(0, int(c.y - r - 1)), mini(S, int(c.y + r + 2))):
		for x in range(maxi(0, int(c.x - r - 1)), mini(S, int(c.x + r + 2))):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= r + 0.5:
				_blend(img, x, y, Color(col, col.a * clampf(r + 0.5 - d, 0.0, 1.0)))


static func _rect(img: Image, r: Rect2, col: Color) -> void:
	_poly(img, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], col)


static func _line(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var n := (b - a).orthogonal().normalized() * w * 0.5
	_poly(img, [a + n, b + n, b - n, a - n], col)


static func _arc(c: Vector2, r: float, a0: float, a1: float) -> Array:
	var out: Array = []
	for i in 17:
		out.append(c + Vector2.from_angle(lerpf(a0, a1, i / 16.0)) * r)
	return out


static func _shrink(pts: Array, d: float) -> Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= pts.size()
	var out: Array = []
	for p in pts:
		out.append(p + (c - p).normalized() * d)
	return out


static func _blend(img: Image, x: int, y: int, col: Color) -> void:
	img.set_pixel(x, y, img.get_pixel(x, y).blend(col))
