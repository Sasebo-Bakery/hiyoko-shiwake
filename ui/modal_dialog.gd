class_name ModalDialog
extends Control
## 開始・リザルトで共用するダイアログ（暗幕・白いカード・見出し・決定ボタン）
## 短いフェードで開閉する。中身は get_content() に追加する。

signal confirmed

const DIM_COLOR: Color = Color(0.12, 0.08, 0.11, 0.8)
const FADE_SEC: float = 0.12

const CARD_COLOR: Color = Color.WHITE
const CARD_RADIUS: int = 20
const CARD_MARGIN: float = 28.0
const CONTENT_SEPARATION: int = 18
## 画面上部の HUD と重ならないよう、画面中央から下げる量
const CENTER_OFFSET_Y: float = 16.0
const TITLE_FONT_SIZE: int = 36

const BUTTON_COLOR: Color = Color(0.25, 0.70, 0.65)
const BUTTON_SIZE: Vector2 = Vector2(240.0, 54.0)
const BUTTON_RADIUS: int = 12
const BUTTON_FONT_SIZE: int = 24

var _content: VBoxContainer
var _title_label: Label
var _fade: Tween


func _init(title: String, button_text: String, min_width: float) -> void:
	# 画面全体を覆い、表示中は背後の HUD へのマウス入力を遮る
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	modulate.a = 0.0

	var dim := ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = CENTER_OFFSET_Y
	center.offset_bottom = CENTER_OFFSET_Y
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size.x = min_width
	var card_style := UiParts.make_flat_style(CARD_COLOR, CARD_RADIUS)
	card_style.set_content_margin_all(CARD_MARGIN)
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	# 中身がいつ追加されても決定ボタンが一番下になるよう、入れ物を分ける
	var column := _make_column()
	card.add_child(column)
	_title_label = UiParts.make_centered_label(title, TITLE_FONT_SIZE, UiParts.OUTLINE_COLOR)
	column.add_child(_title_label)
	_content = _make_column()
	column.add_child(_content)
	column.add_child(_make_button(button_text))


func get_content() -> VBoxContainer:
	return _content


func set_title(title: String) -> void:
	_title_label.text = title


func open() -> void:
	visible = true
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	_fade_to(1.0)


func close() -> void:
	## フェードアウトする（途中でボタンを押しても反応しない）
	if not visible:
		return
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_fade_to(0.0)
	_fade.tween_callback(hide)


func _fade_to(alpha: float) -> void:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", alpha, FADE_SEC)


func _make_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", CONTENT_SEPARATION)
	return column


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# キー操作は confirm アクションで受けるため、ボタンはフォーカスさせずクリックだけを受ける
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", BUTTON_FONT_SIZE)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", UiParts.make_flat_style(BUTTON_COLOR, BUTTON_RADIUS))
	button.add_theme_stylebox_override("hover", UiParts.make_flat_style(BUTTON_COLOR.lightened(0.12), BUTTON_RADIUS))
	button.add_theme_stylebox_override("pressed", UiParts.make_flat_style(BUTTON_COLOR.darkened(0.12), BUTTON_RADIUS))
	button.pressed.connect(func() -> void: confirmed.emit())
	return button
