class_name GameHud
extends Control
## プレイ中のHUD（オス・メスの見本・残り時間・難易度・スコア・コンボ・BPMゲージ・操作バッジ）
## ゲームロジックを一切持たず、Mainからの更新メソッド呼び出しとボタン操作の通知のみを担当する。

signal mute_toggled

const CHICK_SCENE: PackedScene = preload("res://entities/chick/chick.tscn")
const OUTLINE_COLOR: Color = Color(0.29, 0.18, 0.23)
const MALE_COLOR: Color = Color(0.20, 0.56, 0.84)
const FEMALE_COLOR: Color = Color(0.88, 0.30, 0.54)
const ACCEL_COLOR: Color = Color(0.52, 0.38, 0.80)
const MALE_KEY_TEXT: String = "♂ オス  [↑ / W]"
const FEMALE_KEY_TEXT: String = "♀ メス  [↓ / S]"
const ACCEL_KEY_TEXT: String = "▶ 加速  [→ / D]"

const SCREEN_WIDTH: float = 1280.0
const HUD_MARGIN: Vector2 = Vector2(18.0, 14.0)
const LEGEND_PANEL_SIZE: Vector2 = Vector2(340.0, 134.0)
const LEGEND_FONT_SIZE: int = 18
const LEGEND_CHICK_HOLDER_SIZE: Vector2 = Vector2(96.0, 84.0)
const LEGEND_CHICK_POSITION: Vector2 = Vector2(58.0, 47.0)
const LEGEND_CHICK_SCALE: float = 0.65
const TIMER_PANEL_SIZE: Vector2 = Vector2(160.0, 66.0)
const SCORE_PANEL_SIZE: Vector2 = Vector2(350.0, 134.0)
const MODE_FONT_SIZE: int = 14
const MODE_TAG_RADIUS: int = 10
const MODE_TAG_MARGIN_X: float = 10.0
const KEY_BADGE_SIZE: Vector2 = Vector2(204.0, 46.0)
const KEY_BADGE_BG_COLOR: Color = Color(1.0, 1.0, 1.0, 0.94)

var _mode_label: Label
var _mode_style: StyleBoxFlat
var _score_label: Label
var _combo_label: Label
var _timer_label: Label
var _bpm_label: Label
var _bpm_bar: ProgressBar
var _mute_button: Button
var _male_chute_badge: PanelContainer
var _female_chute_badge: PanelContainer
var _accel_badge: PanelContainer

var _combo_pop_scale: float = 1.0
var _is_fever: bool = false
var _is_accel_active: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _process(delta: float) -> void:
	if _combo_pop_scale > 1.005:
		_combo_pop_scale = lerpf(_combo_pop_scale, 1.0, minf(1.0, delta * 12.0))
		if _combo_label != null:
			_combo_label.scale = Vector2(_combo_pop_scale, _combo_pop_scale)


func reset_hud(config: GameConfig, mode_color: Color) -> void:
	_is_fever = false
	if _mode_label != null:
		_mode_label.text = config.mode_label
		_mode_style.bg_color = mode_color
	update_score_and_combo(0, 0, false)
	update_timer(config.game_duration_sec)
	_set_accel_active(false)
	_position_key_badges(config)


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


func update_timer(remaining_sec: float) -> void:
	var clamped: float = maxf(0.0, remaining_sec)
	var mins: int = int(clamped) / 60
	var secs: int = int(clamped) % 60
	if _timer_label != null:
		_timer_label.text = "%02d:%02d" % [mins, secs]
		if clamped <= 10.0:
			_timer_label.add_theme_color_override("font_color", Color(1.0, 0.26, 0.36))
		else:
			_timer_label.add_theme_color_override("font_color", OUTLINE_COLOR)


func update_speed(current_bpm: float, heat_ratio: float, is_advancing: bool) -> void:
	if _bpm_label != null:
		_bpm_label.text = "BPM %d" % int(roundf(current_bpm))
	if _bpm_bar != null:
		_bpm_bar.value = heat_ratio * 100.0
	_set_accel_active(is_advancing)


func set_mute_state(muted: bool) -> void:
	if _mute_button != null:
		_mute_button.text = "音: OFF (M)" if muted else "音: ON (M)"


## 加速キーを押している間だけ、加速バッジを塗りつぶす
func _set_accel_active(active: bool) -> void:
	if _accel_badge == null or active == _is_accel_active:
		return
	_is_accel_active = active
	var style := _accel_badge.get_theme_stylebox(&"panel") as StyleBoxFlat
	style.bg_color = ACCEL_COLOR if active else KEY_BADGE_BG_COLOR
	var label := _accel_badge.get_child(0) as Label
	label.add_theme_color_override("font_color", Color.WHITE if active else ACCEL_COLOR)


func _position_key_badges(config: GameConfig) -> void:
	var chute_badge_x: float = config.judge_zone_x - KEY_BADGE_SIZE.x * 0.5
	if _male_chute_badge != null:
		_male_chute_badge.position = Vector2(chute_badge_x, config.conveyor_y - 275.0)
	if _female_chute_badge != null:
		_female_chute_badge.position = Vector2(chute_badge_x, config.conveyor_y + 185.0)
	if _accel_badge != null:
		_accel_badge.position = Vector2(SCREEN_WIDTH - HUD_MARGIN.x - KEY_BADGE_SIZE.x, config.conveyor_y)


func _build_ui() -> void:
	# --- 1. 左上：オス・メスの見本 ---
	var legend_panel := _make_card_panel(Color(1.0, 0.99, 0.96, 0.94), Color(0.94, 0.76, 0.64))
	legend_panel.position = HUD_MARGIN
	legend_panel.custom_minimum_size = LEGEND_PANEL_SIZE
	add_child(legend_panel)

	var legend_hbox := HBoxContainer.new()
	legend_panel.add_child(legend_hbox)
	legend_hbox.add_child(_make_legend_item(ChickProfile.Sex.MALE, MALE_KEY_TEXT, MALE_COLOR))
	legend_hbox.add_child(_make_legend_item(ChickProfile.Sex.FEMALE, FEMALE_KEY_TEXT, FEMALE_COLOR))

	# --- 2. 上中央：タイマー ---
	var timer_panel := _make_card_panel(Color(1.0, 0.99, 0.97, 0.95), Color(1.0, 0.68, 0.78))
	timer_panel.position = Vector2((SCREEN_WIDTH - TIMER_PANEL_SIZE.x) * 0.5, HUD_MARGIN.y)
	timer_panel.custom_minimum_size = TIMER_PANEL_SIZE
	add_child(timer_panel)

	_timer_label = _make_label("00:00", 36, OUTLINE_COLOR)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_panel.add_child(_timer_label)

	# --- 3. 右上：難易度・音ボタン／スコア・コンボ／BPMメーター ---
	var right_panel := _make_card_panel(Color(1.0, 0.99, 0.97, 0.95), Color(0.54, 0.85, 0.82))
	right_panel.position = Vector2(SCREEN_WIDTH - HUD_MARGIN.x - SCORE_PANEL_SIZE.x, HUD_MARGIN.y)
	right_panel.custom_minimum_size = SCORE_PANEL_SIZE
	add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 4)
	right_panel.add_child(right_vbox)

	var top_row := HBoxContainer.new()
	right_vbox.add_child(top_row)
	top_row.add_child(_make_mode_tag())

	_mute_button = Button.new()
	_mute_button.text = "音: ON (M)"
	_mute_button.focus_mode = Control.FOCUS_NONE
	_mute_button.add_theme_font_size_override("font_size", 12)
	_mute_button.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_mute_button.pressed.connect(_on_mute_pressed)
	top_row.add_child(_mute_button)

	var score_row := HBoxContainer.new()
	right_vbox.add_child(score_row)

	score_row.add_child(_make_label("SCORE", 14, Color(0.55, 0.38, 0.45)))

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

	# --- 4. 操作バッジ（上＝オス、下＝メス、右＝加速） ---
	_male_chute_badge = _make_key_badge(MALE_KEY_TEXT, MALE_COLOR)
	add_child(_male_chute_badge)
	_female_chute_badge = _make_key_badge(FEMALE_KEY_TEXT, FEMALE_COLOR)
	add_child(_female_chute_badge)
	_accel_badge = _make_key_badge(ACCEL_KEY_TEXT, ACCEL_COLOR)
	add_child(_accel_badge)


func _make_legend_item(sex: ChickProfile.Sex, heading: String, title_col: Color) -> VBoxContainer:
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var heading_label := _make_label(heading, LEGEND_FONT_SIZE, title_col)
	heading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(heading_label)

	var icon_holder := Control.new()
	icon_holder.custom_minimum_size = LEGEND_CHICK_HOLDER_SIZE
	icon_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var preview: Chick = CHICK_SCENE.instantiate() as Chick
	var p := ChickProfile.new()
	p.sex = sex
	preview.set_preview_profile(p)
	preview.position = LEGEND_CHICK_POSITION
	preview.scale = Vector2.ONE * LEGEND_CHICK_SCALE
	icon_holder.add_child(preview)
	vbox.add_child(icon_holder)
	return vbox


func _make_mode_tag() -> PanelContainer:
	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_style = StyleBoxFlat.new()
	_mode_style.set_corner_radius_all(MODE_TAG_RADIUS)
	_mode_style.content_margin_left = MODE_TAG_MARGIN_X
	_mode_style.content_margin_right = MODE_TAG_MARGIN_X
	tag.add_theme_stylebox_override("panel", _mode_style)

	_mode_label = _make_label("", MODE_FONT_SIZE, Color.WHITE)
	tag.add_child(_mode_label)
	return tag


func _make_key_badge(text: String, accent_col: Color) -> PanelContainer:
	var panel := _make_card_panel(KEY_BADGE_BG_COLOR, accent_col)
	panel.custom_minimum_size = KEY_BADGE_SIZE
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
