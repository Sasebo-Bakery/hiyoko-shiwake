class_name UiParts
extends RefCounted
## HUD とダイアログで共用する、色・役割別のフォント・小さな部品の作成関数

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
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
## 矢印・♂♀（この記号だけを収録）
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


## 記号を部品の中央に描く。outline_size を指定すると、濃い縁取りを付ける
## 文字の高さではなく実際の形を基準にし、記号ごとの上下のずれをなくす。
static func draw_centered_symbol(target: Control, symbol: String, font_size: int, color: Color = Color.WHITE, outline_size: int = 0) -> void:
	var text_server: TextServer = TextServerManager.get_primary_interface()
	var font_rid: RID = SYMBOL_FONT.get_rids()[0]
	var glyph: int = text_server.font_get_glyph_index(font_rid, font_size, symbol.unicode_at(0), 0)
	var points: PackedVector3Array = text_server.font_get_glyph_contours(font_rid, font_size, glyph)["points"]
	var bounds := Rect2(points[0].x, points[0].y, 0.0, 0.0)
	for point: Vector3 in points:
		bounds = bounds.expand(Vector2(point.x, point.y))
	var draw_pos: Vector2 = target.size * 0.5 - bounds.get_center()
	if outline_size > 0:
		target.draw_string_outline(SYMBOL_FONT, draw_pos, symbol, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, outline_size, OUTLINE_COLOR)
	target.draw_string(SYMBOL_FONT, draw_pos, symbol, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


## 枠線のない、単色の角丸
static func make_flat_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style


## 装飾なしの見本ひよこ
static func make_preview_chick(sex: ChickProfile.Sex, position: Vector2, scale: float) -> Chick:
	var profile := ChickProfile.new()
	profile.sex = sex
	var chick: Chick = CHICK_SCENE.instantiate() as Chick
	chick.set_preview_profile(profile)
	chick.position = position
	chick.scale = Vector2.ONE * scale
	return chick
