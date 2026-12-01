class_name PopEffectLayer
extends Node2D
## ヒットマーク・紙吹雪をまとめる軽量エフェクトレイヤー
## 桜井流エフェクト原則（明るい背景でも映える濃い縁取り＋短寿命でメリハリ）を実装。

const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)

var _rings: Array[Dictionary] = []
var _confetti: Array[Dictionary] = []
var _rng: RandomNumberGenerator


func _ready() -> void:
	_rng = RandomNumberGenerator.new()
	_rng.randomize()
	z_index = 40


func spawn_correct_burst(world_pos: Vector2, is_male: bool, is_on_beat: bool, is_fever: bool) -> void:
	var accent: Color = Color(0.32, 0.78, 1.0) if is_male else Color(1.0, 0.48, 0.74)
	if is_on_beat:
		accent = Color(1.0, 0.80, 0.22)

	# 衝撃波リング（縁取り付きで明るい背景でもクッキリ）
	_rings.append({
		"pos": world_pos,
		"radius": 18.0,
		"max_radius": 95.0 if is_on_beat else 72.0,
		"age": 0.0,
		"life": 0.24,
		"color": accent,
	})

	# はじける星＆紙吹雪パーティクル（数は絞り1枚を大きく）
	var count: int = 12 if (is_on_beat or is_fever) else 7
	for i: int in range(count):
		var angle: float = TAU * float(i) / float(count) + _rng.randf_range(-0.22, 0.22)
		var speed: float = _rng.randf_range(160.0, 360.0)
		var p_col: Color = accent
		if is_fever:
			p_col = Color.from_hsv(_rng.randf(), 0.58, 1.0)
		elif i % 2 == 0:
			p_col = Color(1.0, 0.92, 0.38)
		_confetti.append({
			"pos": world_pos,
			"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -70.0),
			"rot": _rng.randf_range(0.0, TAU),
			"rot_vel": _rng.randf_range(-10.0, 10.0),
			"size": _rng.randf_range(7.0, 12.5),
			"age": 0.0,
			"life": _rng.randf_range(0.30, 0.48),
			"color": p_col,
			"is_star": i % 2 == 0,
		})
	queue_redraw()


func spawn_miss_burst(world_pos: Vector2) -> void:
	var miss_col := Color(1.0, 0.34, 0.42)
	_rings.append({
		"pos": world_pos,
		"radius": 14.0,
		"max_radius": 78.0,
		"age": 0.0,
		"life": 0.22,
		"color": miss_col,
	})

	for i: int in range(6):
		var angle: float = TAU * float(i) / 6.0
		_confetti.append({
			"pos": world_pos,
			"vel": Vector2(cos(angle), sin(angle)) * 180.0,
			"rot": 0.0,
			"rot_vel": 8.0,
			"size": 9.0,
			"age": 0.0,
			"life": 0.34,
			"color": miss_col,
			"is_star": false,
		})
	queue_redraw()


func spawn_fever_burst(world_pos: Vector2) -> void:
	for i: int in range(18):
		var angle: float = TAU * float(i) / 18.0
		_confetti.append({
			"pos": world_pos,
			"vel": Vector2(cos(angle), sin(angle)) * _rng.randf_range(220.0, 440.0),
			"rot": _rng.randf_range(0.0, TAU),
			"rot_vel": _rng.randf_range(-12.0, 12.0),
			"size": _rng.randf_range(9.0, 14.0),
			"age": 0.0,
			"life": 0.65,
			"color": Color.from_hsv(float(i) / 18.0, 0.62, 1.0),
			"is_star": true,
		})
	queue_redraw()


func clear_all() -> void:
	_rings.clear()
	_confetti.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _rings.is_empty() and _confetti.is_empty():
		return

	var i: int = _rings.size() - 1
	while i >= 0:
		var r: Dictionary = _rings[i]
		r["age"] = float(r["age"]) + delta
		if float(r["age"]) >= float(r["life"]):
			_rings.remove_at(i)
		i -= 1

	i = _confetti.size() - 1
	while i >= 0:
		var c: Dictionary = _confetti[i]
		c["age"] = float(c["age"]) + delta
		if float(c["age"]) >= float(c["life"]):
			_confetti.remove_at(i)
		else:
			var vel: Vector2 = c["vel"]
			vel.y += 560.0 * delta
			c["vel"] = vel
			c["pos"] = (c["pos"] as Vector2) + vel * delta
			c["rot"] = float(c["rot"]) + float(c["rot_vel"]) * delta
		i -= 1

	queue_redraw()


func _draw() -> void:
	# 1. リング
	for r: Dictionary in _rings:
		var t: float = clampf(float(r["age"]) / float(r["life"]), 0.0, 1.0)
		var ease_t: float = 1.0 - pow(1.0 - t, 2.5)
		var rad: float = lerpf(float(r["radius"]), float(r["max_radius"]), ease_t)
		var alpha: float = 1.0 - t
		var col: Color = r["color"]
		var pos: Vector2 = r["pos"]
		draw_arc(pos, rad, 0.0, TAU, 28, Color(OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b, alpha * 0.8), 7.5 * alpha + 1.5, true)
		draw_arc(pos, rad, 0.0, TAU, 28, Color(col.r, col.g, col.b, alpha), 4.0 * alpha + 1.0, true)

	# 2. パーティクル（濃い縁取り付き星／四角）
	for c: Dictionary in _confetti:
		var t: float = clampf(float(c["age"]) / float(c["life"]), 0.0, 1.0)
		var alpha: float = 1.0 - pow(t, 1.8)
		var sz: float = float(c["size"]) * (1.0 - t * 0.45)
		var pos: Vector2 = c["pos"]
		var rot: float = float(c["rot"])
		var col: Color = c["color"]
		draw_set_transform(pos, rot, Vector2.ONE)
		if bool(c["is_star"]):
			var star_pts := _make_star_points(sz, sz * 0.48)
			draw_colored_polygon(star_pts, Color(col.r, col.g, col.b, alpha))
			var closed := PackedVector2Array(star_pts)
			closed.append(star_pts[0])
			draw_polyline(closed, Color(OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b, alpha), 2.0, true)
		else:
			var rect := Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
			draw_rect(rect, Color(col.r, col.g, col.b, alpha), true)
			draw_rect(rect, Color(OUTLINE_COLOR.r, OUTLINE_COLOR.g, OUTLINE_COLOR.b, alpha), false, 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _make_star_points(outer_r: float, inner_r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(8)
	for i: int in range(8):
		var a: float = TAU * float(i) / 8.0
		var r: float = outer_r if i % 2 == 0 else inner_r
		pts[i] = Vector2(cos(a) * r, sin(a) * r)
	return pts
