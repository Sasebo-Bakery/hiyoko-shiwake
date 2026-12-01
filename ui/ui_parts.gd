class_name UiParts
extends RefCounted
## HUD とダイアログで共用する、輪郭線の色と小さな部品の作成関数

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)


static func make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func make_centered_label(text: String, font_size: int, color: Color) -> Label:
	var label := make_label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


static func make_centered_row(separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", separation)
	return row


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
