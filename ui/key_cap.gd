class_name KeyCap
extends PanelContainer
## キーボードのキーの絵。画面に出す操作キーはすべてこの部品で表す
## 見た目の比率は共通で、高さだけを場所に合わせて変える。

const CAP_COLOR: Color = Color.WHITE
const BORDER_COLOR: Color = Color(0.74, 0.70, 0.72)
const BORDER_WIDTH: int = 2
const DEFAULT_HEIGHT: float = 44.0
# 以下はキーの高さに対する比率
const WIDTH_RATIO: float = 1.05
const RADIUS_RATIO: float = 0.2
const FONT_RATIO: float = 0.5


func _init(key: String, color: Color, height: float = DEFAULT_HEIGHT) -> void:
	custom_minimum_size = Vector2(height * WIDTH_RATIO, height)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var style := UiParts.make_flat_style(CAP_COLOR, roundi(height * RADIUS_RATIO))
	style.border_color = BORDER_COLOR
	style.set_border_width_all(BORDER_WIDTH)
	add_theme_stylebox_override("panel", style)

	add_child(UiParts.make_centered_label(key, roundi(height * FONT_RATIO), color))
