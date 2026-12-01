class_name KeyArrow
extends Control
## 操作キーを表す、濃い縁取り付きの矢印。画面に出す操作キーはすべてこの部品で表す
## 縁取りの比率は共通で、色と大きさだけを場所に合わせて変える。

const DEFAULT_SIZE: float = 56.0
## 一番長い矢印（文字サイズの約 0.74 倍）が部品の大きさに収まる比率
const FONT_RATIO: float = 1.3
## 部品の大きさに対する縁取りの指定値の比率。見える太さは指定値の約 1/4 なので、SymbolBadge の枠の比率を 4 倍して揃える
const OUTLINE_RATIO: float = SymbolBadge.OUTLINE_RATIO * 4.0

var _key: String
var _color: Color


func _init(key: String, color: Color, arrow_size: float = DEFAULT_SIZE) -> void:
	_key = key
	_color = color
	custom_minimum_size = Vector2.ONE * arrow_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var arrow_size: float = custom_minimum_size.y
	UiParts.draw_centered_symbol(self, _key, roundi(arrow_size * FONT_RATIO), _color, roundi(arrow_size * OUTLINE_RATIO))
