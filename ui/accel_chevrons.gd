class_name AccelChevrons
extends Control
## 加速中に左から右へ流れる、縁取り付きの「＞」
## 渡された拍の位置だけで描くため、拍が止まれば流れも止まる。

const CHEVRON_COUNT: int = 4
## 隣の「＞」との間隔。1 拍でこの距離だけ進む
const CHEVRON_STEP: float = 28.0
## 左端の「＞」が右端まで流れる距離
const TRAVEL_WIDTH: float = CHEVRON_STEP * CHEVRON_COUNT
const CHEVRON_SIZE: Vector2 = Vector2(26.0, 38.0)
## 「＞」の線の横幅
const CHEVRON_THICKNESS: float = 12.0
const CHEVRON_OUTLINE_WIDTH: float = 4.0

var _color: Color
var _beat_pos: float = 0.0


func _init(color: Color) -> void:
	_color = color
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(TRAVEL_WIDTH + CHEVRON_SIZE.x, CHEVRON_SIZE.y)


func set_beat_pos(beat_pos: float) -> void:
	_beat_pos = beat_pos
	queue_redraw()


func _draw() -> void:
	var phase: float = fposmod(_beat_pos, 1.0)
	for i: int in CHEVRON_COUNT:
		var x: float = (float(i) + phase) * CHEVRON_STEP
		# 両端では透明にし、拍の変わり目で途切れて見えないようにする
		var alpha: float = minf(1.0, minf(x, TRAVEL_WIDTH - x) / CHEVRON_STEP)
		_draw_chevron(x, alpha)


func _draw_chevron(x: float, alpha: float) -> void:
	# 縁取りのつなぎ目が角に出ないよう、上辺の途中から一周する
	var points := PackedVector2Array([
		Vector2(x + CHEVRON_THICKNESS * 0.5, 0.0),
		Vector2(x + CHEVRON_THICKNESS, 0.0),
		Vector2(x + CHEVRON_SIZE.x, CHEVRON_SIZE.y * 0.5),
		Vector2(x + CHEVRON_THICKNESS, CHEVRON_SIZE.y),
		Vector2(x, CHEVRON_SIZE.y),
		Vector2(x + CHEVRON_SIZE.x - CHEVRON_THICKNESS, CHEVRON_SIZE.y * 0.5),
		Vector2(x, 0.0),
	])
	draw_colored_polygon(points, Color(_color, alpha))
	points.append(points[0])
	draw_polyline(points, Color(UiParts.OUTLINE_COLOR, alpha), CHEVRON_OUTLINE_WIDTH, true)
