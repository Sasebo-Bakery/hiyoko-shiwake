class_name GameHud
extends Control
## プレイ中のHUD（スコア・コンボ・残り時間・BPMゲージ・上下ガイド・特徴メモカード）
## ゲームロジックを一切持たず、Mainからの更新メソッド呼び出しとボタン操作の通知のみを担当する。

signal mute_toggled
signal auto_play_toggled

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)

var _score_caption: Label
var _score_label: Label
var _combo_label: Label
var _timer_label: Label
var _wave_badge: Label
var _bpm_label: Label
var _bpm_bar: ProgressBar
var _drive_hint_panel: PanelContainer
var _drive_hint_label: Label
var _auto_play_button: Button
var _mute_button: Button
var _male_chute_badge: PanelContainer
var _female_chute_badge: PanelContainer

var _combo_pop_scale: float = 1.0
var _is_fever: bool = false
var _fever_multiplier: float = 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _process(delta: float) -> void:
	if _combo_pop_scale > 1.005:
		_combo_pop_scale = lerpf(_combo_pop_scale, 1.0, minf(1.0, delta * 12.0))
		if _combo_label != null:
			_combo_label.scale = Vector2(_combo_pop_scale, _combo_pop_scale)


func reset_hud(duration_sec: float, config: GameConfig) -> void:
	_is_fever = false
	_fever_multiplier = config.fever_score_multiplier
	if _score_caption != null:
		_score_caption.text = "SCORE [%s]" % config.mode_label
	update_score_and_combo(0, 0, false)
	update_timer(duration_sec, 0.0, config)
	_position_chute_badges(config)


func update_score_and_combo(score: int, combo: int, bounce: bool) -> void:
	if _score_label != null:
		_score_label.text = "%d pt" % score
	if _combo_label != null:
		if combo >= 2:
			_combo_label.visible = true
			_combo_label.text = "%d COMBO!" % combo
			_combo_label.add_theme_color_override(
				"font_color",
				Color(1.0, 0.34, 0.64) if _is_fever else Color(1.0, 0.56, 0.18)
			)
			if bounce:
				_combo_pop_scale = 1.32
		else:
			_combo_label.visible = false


func set_fever(fever: bool) -> void:
	_is_fever = fever
	if _wave_badge != null and fever:
		_wave_badge.text = "★ FEVER TIME x%s ★" % String.num(_fever_multiplier, 2)
		_wave_badge.add_theme_color_override("font_color", Color(1.0, 0.25, 0.58))


func update_timer(remaining_sec: float, elapsed_sec: float, config: GameConfig) -> void:
	var clamped: float = maxf(0.0, remaining_sec)
	var mins: int = int(clamped) / 60
	var secs: int = int(clamped) % 60
	if _timer_label != null:
		_timer_label.text = "%02d:%02d" % [mins, secs]
		if clamped <= 10.0:
			_timer_label.add_theme_color_override("font_color", Color(1.0, 0.26, 0.36))
		else:
			_timer_label.add_theme_color_override("font_color", OUTLINE_COLOR)

	if _wave_badge != null and not _is_fever:
		if config.max_accessories <= 0:
			_wave_badge.text = "かんたん : 装飾なし・加速を体感！"
			_wave_badge.add_theme_color_override("font_color", Color(0.22, 0.64, 0.56))
		elif elapsed_sec < config.wave_intro_end_sec:
			_wave_badge.text = "WAVE 1 : 特徴をおぼえよう！"
			_wave_badge.add_theme_color_override("font_color", Color(0.24, 0.62, 0.58))
		elif elapsed_sec < config.wave_mid_end_sec:
			_wave_badge.text = "WAVE 2 : かわいい帽子に注意！"
			_wave_badge.add_theme_color_override("font_color", Color(0.86, 0.48, 0.18))
		elif elapsed_sec < config.wave_climax_start_sec:
			_wave_badge.text = "WAVE 3 : 残った特徴を見抜こう！"
			_wave_badge.add_theme_color_override("font_color", Color(0.75, 0.35, 0.78))
		else:
			_wave_badge.text = "FINAL : ラストスパート！！"
			_wave_badge.add_theme_color_override("font_color", Color(0.95, 0.28, 0.42))


func update_speed(current_bpm: float, heat_ratio: float, is_advancing: bool) -> void:
	if _bpm_label != null:
		_bpm_label.text = "BPM %d" % int(roundf(current_bpm))
	if _bpm_bar != null:
		_bpm_bar.value = heat_ratio * 100.0
	if _drive_hint_label != null:
		if is_advancing:
			_drive_hint_label.text = "▶ 加速中！ 離すと速度キープ"
		else:
			_drive_hint_label.text = "[→ / D 長押し] ベルト加速   [↑ / W] オス   [↓ / S] メス"


func set_auto_play_state(enabled: bool) -> void:
	if _auto_play_button != null:
		_auto_play_button.text = "オート: ON (T)" if enabled else "オート: OFF (T)"


func set_mute_state(muted: bool) -> void:
	if _mute_button != null:
		_mute_button.text = "音: OFF (M)" if muted else "音: ON (M)"


func _position_chute_badges(config: GameConfig) -> void:
	if config == null:
		return
	if _male_chute_badge != null:
		_male_chute_badge.position = Vector2(config.judge_zone_x - 102.0, config.conveyor_y - 275.0)
	if _female_chute_badge != null:
		_female_chute_badge.position = Vector2(config.judge_zone_x - 102.0, config.conveyor_y + 185.0)


func _build_ui() -> void:
	# --- 1. 左上：ビジュアル特徴メモカード ---
	var legend_panel := _make_card_panel(Color(1.0, 0.99, 0.96, 0.94), Color(0.94, 0.76, 0.64))
	legend_panel.position = Vector2(18.0, 14.0)
	legend_panel.custom_minimum_size = Vector2(365.0, 134.0)
	add_child(legend_panel)

	var legend_vbox := VBoxContainer.new()
	legend_vbox.add_theme_constant_override("separation", 4)
	legend_panel.add_child(legend_vbox)

	var legend_title := _make_label("みわけかた（どれか1つ見ればOK!）", 14, Color(0.55, 0.34, 0.42))
	legend_vbox.add_child(legend_title)

	var rows_hbox := HBoxContainer.new()
	rows_hbox.add_theme_constant_override("separation", 12)
	legend_vbox.add_child(rows_hbox)

	rows_hbox.add_child(_make_mini_trait_box(ChickProfile.Sex.MALE, "♂ オス [↑/W]", "赤トサカ\nツン尻尾\nオレンジ羽", Color(0.20, 0.56, 0.84)))
	rows_hbox.add_child(_make_mini_trait_box(ChickProfile.Sex.FEMALE, "♀ メス [↓/S]", "まる頭\nまる尻尾\n白ハート羽", Color(0.88, 0.32, 0.56)))

	# --- 2. 上中央：タイマー＆ウェーブバッジ ---
	var center_panel := _make_card_panel(Color(1.0, 0.99, 0.97, 0.95), Color(1.0, 0.68, 0.78))
	center_panel.position = Vector2(490.0, 14.0)
	center_panel.custom_minimum_size = Vector2(300.0, 92.0)
	add_child(center_panel)

	var center_vbox := VBoxContainer.new()
	center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center_panel.add_child(center_vbox)

	_timer_label = _make_label("00:00", 36, OUTLINE_COLOR)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_vbox.add_child(_timer_label)

	_wave_badge = _make_label("WAVE 1 : 特徴をおぼえよう！", 14, Color(0.24, 0.62, 0.58))
	_wave_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_vbox.add_child(_wave_badge)

	# --- 3. 右上：スコア・コンボ・BPMメーター ---
	var right_panel := _make_card_panel(Color(1.0, 0.99, 0.97, 0.95), Color(0.54, 0.85, 0.82))
	right_panel.position = Vector2(912.0, 14.0)
	right_panel.custom_minimum_size = Vector2(350.0, 134.0)
	add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 4)
	right_panel.add_child(right_vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 6)
	right_vbox.add_child(top_row)

	_score_caption = _make_label("SCORE", 14, Color(0.55, 0.38, 0.45))
	_score_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_score_caption)

	_auto_play_button = Button.new()
	_auto_play_button.text = "オート: OFF (T)"
	_auto_play_button.focus_mode = Control.FOCUS_NONE
	_auto_play_button.add_theme_font_size_override("font_size", 12)
	_auto_play_button.pressed.connect(_on_auto_play_pressed)
	top_row.add_child(_auto_play_button)

	_mute_button = Button.new()
	_mute_button.text = "音: ON (M)"
	_mute_button.focus_mode = Control.FOCUS_NONE
	_mute_button.add_theme_font_size_override("font_size", 12)
	_mute_button.pressed.connect(_on_mute_pressed)
	top_row.add_child(_mute_button)

	var score_row := HBoxContainer.new()
	right_vbox.add_child(score_row)

	_score_label = _make_label("0 pt", 28, OUTLINE_COLOR)
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_row.add_child(_score_label)

	_combo_label = _make_label("0 COMBO!", 21, Color(1.0, 0.56, 0.18))
	_combo_label.pivot_offset = Vector2(55.0, 14.0)
	_combo_label.visible = false
	score_row.add_child(_combo_label)

	_bpm_label = _make_label("BPM", 14, Color(0.32, 0.58, 0.62))
	right_vbox.add_child(_bpm_label)

	_bpm_bar = ProgressBar.new()
	_bpm_bar.min_value = 0.0
	_bpm_bar.max_value = 100.0
	_bpm_bar.show_percentage = false
	_bpm_bar.custom_minimum_size = Vector2(0.0, 14.0)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.92, 0.88, 0.86)
	bg_sb.set_corner_radius_all(7)
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(1.0, 0.54, 0.72)
	fill_sb.set_corner_radius_all(7)
	_bpm_bar.add_theme_stylebox_override("background", bg_sb)
	_bpm_bar.add_theme_stylebox_override("fill", fill_sb)
	right_vbox.add_child(_bpm_bar)

	# --- 4. 上下シュート用ラベルバッジ ---
	_male_chute_badge = _make_chute_badge("♂ オス  [↑ / W]", Color(0.20, 0.56, 0.84))
	add_child(_male_chute_badge)
	_female_chute_badge = _make_chute_badge("♀ メス  [↓ / S]", Color(0.88, 0.30, 0.54))
	add_child(_female_chute_badge)

	# --- 5. 左下：操作ガイドピル ---
	_drive_hint_panel = _make_card_panel(Color(1.0, 0.99, 0.95, 0.92), Color(0.86, 0.76, 0.70))
	_drive_hint_panel.position = Vector2(18.0, 658.0)
	_drive_hint_panel.custom_minimum_size = Vector2(540.0, 44.0)
	add_child(_drive_hint_panel)

	_drive_hint_label = _make_label("[→ / D 長押し] ベルト加速   [↑ / W] オス   [↓ / S] メス", 15, OUTLINE_COLOR)
	_drive_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_drive_hint_panel.add_child(_drive_hint_label)


func _make_mini_trait_box(sex: ChickProfile.Sex, heading: String, traits_text: String, title_col: Color) -> HBoxContainer:
	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)

	var icon_holder := Control.new()
	icon_holder.custom_minimum_size = Vector2(68.0, 82.0)
	var preview: Chick = CHICK_SCENE.instantiate() as Chick
	var p := ChickProfile.new()
	p.sex = sex
	preview.set_preview_profile(p)
	preview.position = Vector2(38.0, 50.0)
	preview.scale = Vector2(0.45, 0.45)
	icon_holder.add_child(preview)
	hbox.add_child(icon_holder)

	var txt_vbox := VBoxContainer.new()
	txt_vbox.add_theme_constant_override("separation", 2)
	txt_vbox.add_child(_make_label(heading, 14, title_col))
	txt_vbox.add_child(_make_label(traits_text, 12, OUTLINE_COLOR))
	hbox.add_child(txt_vbox)
	return hbox


func _make_chute_badge(text: String, accent_col: Color) -> PanelContainer:
	var panel := _make_card_panel(Color(1.0, 1.0, 1.0, 0.94), accent_col)
	panel.custom_minimum_size = Vector2(204.0, 46.0)
	var lbl := _make_label(text, 20, accent_col)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(lbl)
	return panel


func _make_card_panel(bg_col: Color, border_col: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _on_mute_pressed() -> void:
	mute_toggled.emit()


func _on_auto_play_pressed() -> void:
	auto_play_toggled.emit()
