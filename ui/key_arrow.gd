class_name KeyArrow
extends Control
## 操作キーを表す、濃い縁取り付きの矢印。画面に出す操作キーはすべてこの部品で表す（W / S / D は表示しないが操作には使える）
## 縁取りの比率は共通で、色と大きさだけを場所に合わせて変える。

const DEFAULT_SIZE: float = 56.0
## 一番長い矢印（文字サイズの約 0.74 倍）が部品の大きさに収まる比率
const FONT_RATIO: float = 1.3
## 部品の大きさに対する縁取りの指定値の比率（見える太さは指定値の約 1/4）
const OUTLINE_RATIO: float = 0.308

var _key: String
var _color: Color


func _init(key: String, color: Color, arrow_size: float = DEFAULT_SIZE) -> void:
	_key = key
	_color = color
	custom_minimum_size = Vector2.ONE * arrow_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


## 文字の高さではなく実際の形を基準に中央へ描き、矢印ごとの上下のずれをなくす
func _draw() -> void:
	var font: Font = UiParts.SYMBOL_FONT
	var font_size: int = roundi(custom_minimum_size.y * FONT_RATIO)
	var outline_size: int = roundi(custom_minimum_size.y * OUTLINE_RATIO)
	var text_server: TextServer = TextServerManager.get_primary_interface()
	var font_rid: RID = font.get_rids()[0]
	var glyph: int = text_server.font_get_glyph_index(font_rid, font_size, _key.unicode_at(0), 0)
	var points: PackedVector3Array = text_server.font_get_glyph_contours(font_rid, font_size, glyph)["points"]
	var bounds := Rect2(points[0].x, points[0].y, 0.0, 0.0)
	for point: Vector3 in points:
		bounds = bounds.expand(Vector2(point.x, point.y))
	var draw_pos: Vector2 = size * 0.5 - bounds.get_center()
	draw_string_outline(font, draw_pos, _key, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, outline_size, UiParts.OUTLINE_COLOR)
	draw_string(font, draw_pos, _key, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, _color)
