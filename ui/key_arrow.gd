class_name KeyArrow
extends Control
## 操作キーを表す矢印。画面に出す操作キーはすべてこの部品で表す
## 大きさは場所に合わせて変える。色は self_modulate で変えられる。

const DEFAULT_SIZE: float = 56.0
## 一番長い矢印（文字サイズの約 0.74 倍）が部品の大きさに収まる比率
const FONT_RATIO: float = 1.3

var _key: String


func _init(key: String, color: Color, arrow_size: float = DEFAULT_SIZE) -> void:
	_key = key
	self_modulate = color
	custom_minimum_size = Vector2.ONE * arrow_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	UiParts.draw_centered_symbol(self, _key, roundi(custom_minimum_size.y * FONT_RATIO))
