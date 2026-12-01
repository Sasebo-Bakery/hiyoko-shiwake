class_name SymbolBadge
extends Panel
## オス・メスの記号を入れた丸いバッジ。画面に出す ♂ / ♀ はすべてこの部品で表す
## 見た目の比率は共通で、直径だけを場所に合わせて変える。

const DEFAULT_DIAMETER: float = 52.0
# 以下はバッジの直径に対する比率
const OUTLINE_RATIO: float = 0.077
const FONT_RATIO: float = 0.62


func _init(symbol: String, color: Color, diameter: float = DEFAULT_DIAMETER) -> void:
	custom_minimum_size = Vector2.ONE * diameter
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var style := UiParts.make_flat_style(color, roundi(diameter * 0.5))
	style.border_color = UiParts.OUTLINE_COLOR
	style.set_border_width_all(roundi(diameter * OUTLINE_RATIO))
	add_theme_stylebox_override("panel", style)

	var label := UiParts.make_centered_label(symbol, roundi(diameter * FONT_RATIO), Color.WHITE)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(label)
