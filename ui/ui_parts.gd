class_name UiParts
extends RefCounted
## HUD とダイアログで共用する、色・役割別のフォント・小さな部品の作成関数

const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)
const SUB_TEXT_COLOR: Color = Color(0.55, 0.38, 0.45)
## 説明文・SCORE（項目名）
const TEXT_FONT: Font = preload("res://assets/fonts/MPLUSRounded1c-ExtraBold-subset.ttf")
## 見出し・カウントダウン・コンボ・BPM・成績
const POP_FONT: Font = preload("res://assets/fonts/pop_font.tres")
## タイマー・スコア・最高スコア・決定ボタン
const NUMBER_FONT: Font = preload("res://assets/fonts/number_font.tres")
## RANK・Speed Up（フォント自体に色があるため、文字色は白を指定する）
const COLOR_FONT: Font = preload("res://assets/fonts/Honk-Regular-subset.ttf")
## 操作キーの矢印
const SYMBOL_FONT: Font = preload("res://assets/fonts/DelaGothicOne-Regular-subset.ttf")


static func make_label(text: String, font_size: int, color: Color, font: Font) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func make_centered_label(text: String, font_size: int, color: Color, font: Font) -> Label:
	var label := make_label(text, font_size, color, font)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


## 文字に濃い縁取りを付ける
static func add_outline(label: Label, outline_size: int) -> void:
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", outline_size)


static func make_centered_row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	return row


static func make_column(separation: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", separation)
	return column


## 枠線のない、単色の角丸
static func make_flat_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style
