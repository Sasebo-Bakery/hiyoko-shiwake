class_name OverlayScreens
extends Control
## タイトル画面とリザルト画面を管理するオーバーレイUI
## 桜井流原則（最初の導入を短く直感的に／リザルトは要点を絞って即リトライ）を実装。

signal start_requested(use_easy_mode: bool)
signal retry_requested
signal title_requested

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)
## GameConfig.get_rank_index() の順（SSS, SS, S, A, B, C）
const RANK_TEXTS: Array[String] = [
	"ランク SSS 【神の目ひよこ鑑別士】",
	"ランク SS 【カリスマ鑑別マスター】",
	"ランク S 【敏腕ベテラン鑑別士】",
	"ランク A 【いちにんまえ鑑別士】",
	"ランク B 【ひとりだちぴよスタッフ】",
	"ランク C 【みならいひよこ係】",
]
const NORMAL_MODE_COLOR: Color = Color(1.0, 0.54, 0.36)
const EASY_MODE_COLOR: Color = Color(0.28, 0.76, 0.68)
const RESULT_MODE_FONT_SIZE: int = 20
const RESULT_MODE_COLOR: Color = Color(0.95, 0.45, 0.24)
const STAT_MIN_WIDTH: float = 150.0
const STAT_CAPTION_FONT_SIZE: int = 16
const STAT_VALUE_FONT_SIZE: int = 30
const STAT_CAPTION_COLOR: Color = Color(0.55, 0.38, 0.45)

var _title_root: ColorRect
var _result_root: ColorRect

var _normal_mode_btn: Button
var _easy_mode_btn: Button
var _easy_selected: bool = false

var _result_mode_label: Label
var _rank_label: Label
var _result_score_label: Label
var _success_value_label: Label
var _miss_value_label: Label
var _max_combo_value_label: Label
var _max_bpm_value_label: Label
var _display_score: float = 0.0
var _target_score: int = 0
var _counting_result: bool = false
var _preview_chicks: Array[Chick] = []
var _preview_pulse_timer: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_title_screen()
	_build_result_screen()
	show_title()


func _process(delta: float) -> void:
	# タイトルのプレビューひよこを可愛く揺らす
	if _title_root != null and _title_root.visible:
		_preview_pulse_timer += delta
		if _preview_pulse_timer >= 0.52:
			_preview_pulse_timer -= 0.52
			for ch: Chick in _preview_chicks:
				ch.pulse_beat(0.8)

	# リザルトスコアの気持ちいい高速カウントアップ演出（桜井 #198）
	if _counting_result and _result_root != null and _result_root.visible:
		var step: float = maxf(240.0, float(_target_score) * 2.4) * delta
		_display_score = minf(float(_target_score), _display_score + step)
		var shown: int = int(roundf(_display_score))
		_set_result_score(shown)
		if shown >= _target_score:
			_counting_result = false


func show_title() -> void:
	visible = true
	_title_root.visible = true
	_result_root.visible = false
	_counting_result = false


func is_easy_selected() -> bool:
	return _easy_selected


func set_easy_selected(easy: bool) -> void:
	_easy_selected = easy
	_refresh_mode_buttons()


func show_result(
	score: int,
	correct_count: int,
	miss_count: int,
	max_combo: int,
	max_bpm: float,
	mode_label: String,
	rank_index: int
) -> void:
	visible = true
	_title_root.visible = false
	_result_root.visible = true

	_target_score = score
	_display_score = 0.0
	_counting_result = true

	_result_mode_label.text = mode_label
	_rank_label.text = RANK_TEXTS[rank_index]
	_set_result_score(0)
	_success_value_label.text = str(correct_count)
	_miss_value_label.text = str(miss_count)
	_max_combo_value_label.text = str(max_combo)
	_max_bpm_value_label.text = str(roundi(max_bpm))


func hide_all() -> void:
	visible = false
	_title_root.visible = false
	_result_root.visible = false
	_counting_result = false


func _build_title_screen() -> void:
	_title_root = ColorRect.new()
	_title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_root.color = Color(1.0, 0.95, 0.92, 0.78)
	add_child(_title_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_root.add_child(center)

	var card := _make_big_card(Color(1.0, 0.99, 0.97, 0.98), Color(1.0, 0.56, 0.72), Vector2(780.0, 540.0))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	_add_centered_label(vbox, "ひよこ仕分け FACTORY ♪", 42, Color(0.95, 0.36, 0.56))

	# プレビューひよこ2体（オス vs メス）
	var compare_hbox := HBoxContainer.new()
	compare_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	compare_hbox.add_theme_constant_override("separation", 24)
	vbox.add_child(compare_hbox)

	compare_hbox.add_child(_make_preview_card(ChickProfile.Sex.MALE, "♂ オス  [↑ / W]", "・トサカ\n・ツンツンしっぽ\n・オレンジの羽", Color(0.24, 0.62, 0.90), Color(0.92, 0.97, 1.0)))
	compare_hbox.add_child(_make_preview_card(ChickProfile.Sex.FEMALE, "♀ メス  [↓ / S]", "・ピンクのリボン\n・ふわふわしっぽ\n・ハートの羽", Color(0.92, 0.34, 0.58), Color(1.0, 0.93, 0.96)))

	# モード切替（むずかしい / かんたん）
	var mode_hbox := HBoxContainer.new()
	mode_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	mode_hbox.add_theme_constant_override("separation", 16)
	vbox.add_child(mode_hbox)

	_normal_mode_btn = _make_mode_button("むずかしい")
	_normal_mode_btn.pressed.connect(func() -> void: set_easy_selected(false))
	mode_hbox.add_child(_normal_mode_btn)

	_easy_mode_btn = _make_mode_button("かんたん")
	_easy_mode_btn.pressed.connect(func() -> void: set_easy_selected(true))
	mode_hbox.add_child(_easy_mode_btn)

	_refresh_mode_buttons()

	_add_centered_label(vbox, "[→ / D] を押している間はベルトが加速！", 15, OUTLINE_COLOR)

	var btn_wrap := CenterContainer.new()
	vbox.add_child(btn_wrap)

	var start_btn := _make_action_button("スタート！ (Space / Enter)", Color(1.0, 0.46, 0.66))
	start_btn.pressed.connect(func() -> void: start_requested.emit(_easy_selected))
	btn_wrap.add_child(start_btn)


func _build_result_screen() -> void:
	_result_root = ColorRect.new()
	_result_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_root.color = Color(0.25, 0.16, 0.22, 0.55)
	add_child(_result_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_root.add_child(center)

	var card := _make_big_card(Color(1.0, 0.99, 0.96, 0.98), Color(1.0, 0.72, 0.32), Vector2(740.0, 465.0))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	_result_mode_label = _add_centered_label(vbox, "", RESULT_MODE_FONT_SIZE, RESULT_MODE_COLOR)

	_rank_label = _add_centered_label(vbox, "", 26, Color(0.88, 0.30, 0.56))

	_result_score_label = _add_centered_label(vbox, "", 54, OUTLINE_COLOR)

	var stats_hbox := HBoxContainer.new()
	stats_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(stats_hbox)

	_success_value_label = _add_result_stat(stats_hbox, "SUCCESS")
	_miss_value_label = _add_result_stat(stats_hbox, "MISS")
	_max_combo_value_label = _add_result_stat(stats_hbox, "MAX COMBO")
	_max_bpm_value_label = _add_result_stat(stats_hbox, "MAX BPM")

	var btn_hbox := HBoxContainer.new()
	btn_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hbox.add_theme_constant_override("separation", 18)
	vbox.add_child(btn_hbox)

	var retry_btn := _make_action_button("もういちど遊ぶ！ (Space / R)", Color(0.32, 0.76, 0.72))
	retry_btn.pressed.connect(func() -> void: retry_requested.emit())
	btn_hbox.add_child(retry_btn)

	var title_btn := _make_action_button("タイトルへ (Esc)", Color(0.76, 0.66, 0.72))
	title_btn.custom_minimum_size = Vector2(210.0, 62.0)
	title_btn.add_theme_font_size_override("font_size", 20)
	title_btn.pressed.connect(func() -> void: title_requested.emit())
	btn_hbox.add_child(title_btn)


## 項目名と数値を縦に並べた成績欄を追加し、数値のラベルを返す
func _add_result_stat(parent: HBoxContainer, caption: String) -> Label:
	var stat_vbox := VBoxContainer.new()
	stat_vbox.custom_minimum_size.x = STAT_MIN_WIDTH
	parent.add_child(stat_vbox)

	_add_centered_label(stat_vbox, caption, STAT_CAPTION_FONT_SIZE, STAT_CAPTION_COLOR)

	return _add_centered_label(stat_vbox, "", STAT_VALUE_FONT_SIZE, OUTLINE_COLOR)


func _set_result_score(score: int) -> void:
	# 3桁ごとにカンマを入れる
	var digits: String = str(score)
	for i: int in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ",")
	_result_score_label.text = "%s pt" % digits


func _refresh_mode_buttons() -> void:
	if _normal_mode_btn == null or _easy_mode_btn == null:
		return
	_apply_mode_button_style(_normal_mode_btn, not _easy_selected, NORMAL_MODE_COLOR)
	_apply_mode_button_style(_easy_mode_btn, _easy_selected, EASY_MODE_COLOR)


func _make_mode_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(300.0, 44.0)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 16)
	return btn


func _apply_mode_button_style(btn: Button, active: bool, active_col: Color) -> void:
	var bg_col: Color = active_col if active else Color(0.94, 0.91, 0.89)
	var txt_col: Color = Color.WHITE if active else OUTLINE_COLOR
	btn.add_theme_color_override("font_color", txt_col)

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = OUTLINE_COLOR if active else Color(0.76, 0.70, 0.72)
	sb.set_border_width_all(3 if active else 2)
	sb.set_corner_radius_all(14)

	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = bg_col.lightened(0.08)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", sb)


func _make_preview_card(sex: ChickProfile.Sex, title_text: String, desc_text: String, border_col: Color, bg_col: Color) -> PanelContainer:
	var panel := _make_big_card(bg_col, border_col, Vector2(315.0, 185.0))
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	panel.add_child(hbox)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(128.0, 150.0)
	var ch: Chick = CHICK_SCENE.instantiate() as Chick
	var prof := ChickProfile.new()
	prof.sex = sex
	ch.set_preview_profile(prof)
	ch.position = Vector2(72.0, 92.0)
	ch.scale = Vector2(0.82, 0.82)
	holder.add_child(ch)
	_preview_chicks.append(ch)
	hbox.add_child(holder)

	var tvbox := VBoxContainer.new()
	tvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tvbox.add_theme_constant_override("separation", 6)
	tvbox.add_child(_make_label(title_text, 20, border_col))
	tvbox.add_child(_make_label(desc_text, 16, OUTLINE_COLOR))
	hbox.add_child(tvbox)
	return panel


func _make_big_card(bg_col: Color, border_col: Color, min_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 24.0
	sb.content_margin_right = 24.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _make_action_button(text: String, bg_col: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(340.0, 62.0)
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_color_override("font_color", Color.WHITE)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_col
	normal.border_color = OUTLINE_COLOR
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(18)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg_col.lightened(0.12)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg_col.darkened(0.10)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	return btn


func _add_centered_label(parent: Container, text: String, font_size: int, color: Color) -> Label:
	var lbl := _make_label(text, font_size, color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(lbl)
	return lbl


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl
