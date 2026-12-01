class_name GameHud
extends Control
## プレイ中のHUD（オス・メスの見本と操作キー・残り時間・音量バー・スコア・コンボ・BPMゲージ・シュートの丸バッジ）
## ゲームロジックを一切持たず、Mainからの更新メソッド呼び出しと音量操作の通知のみを担当する。

signal volume_changed(volume: float)

const MALE_COLOR: Color = Color(0.20, 0.56, 0.84)
const FEMALE_COLOR: Color = Color(0.88, 0.30, 0.54)
## 速さに関わる表示（加速の枠と矢印・BPM の文字とゲージ）で共用する色
const SPEED_COLOR: Color = Color(0.16, 0.58, 0.54)
const MALE_SYMBOL: String = "♂"
const FEMALE_SYMBOL: String = "♀"
const ACCEL_TEXT: String = "Speed Up"
# 画面には矢印キーだけを表示する（W / S / D でも操作できる）
const MALE_KEY: String = "↑"
const FEMALE_KEY: String = "↓"
const ACCEL_KEY: String = "→"

const SCREEN_WIDTH: float = 1280.0
const HUD_MARGIN: Vector2 = Vector2(18.0, 14.0)
## 開始ダイアログと重ならない幅
const LEGEND_PANEL_WIDTH: float = 290.0
const LEGEND_SEPARATION: int = 8
const LEGEND_CHICK_HOLDER_SIZE: Vector2 = Vector2(96.0, 84.0)
const LEGEND_CHICK_POSITION: Vector2 = Vector2(58.0, 47.0)
const LEGEND_CHICK_SCALE: float = 0.65
const TIMER_PANEL_SIZE: Vector2 = Vector2(190.0, 78.0)
const TIMER_FONT_SIZE: int = 36
const TIMER_FORMAT: String = "%02d:%02d"
## 数字の幅が変わってもタイマーが左右に揺れないよう、1 文字ごとに固定する幅
const TIMER_DIGIT_WIDTH: float = 35.0
const TIMER_COLON_WIDTH: float = 16.0
## 残り時間がこの秒数以下になったら、タイマーの色を変える
const TIMER_URGENT_SEC: float = 10.0
const TIMER_URGENT_COLOR: Color = Color(1.0, 0.26, 0.36)
const SCORE_PANEL_SIZE: Vector2 = Vector2(350.0, 140.0)
const SCORE_PANEL_SEPARATION: int = 4
const SCORE_CAPTION_FONT_SIZE: int = 14
const SCORE_FONT_SIZE: int = 28
const COMBO_FONT_SIZE: int = 26
const COMBO_OUTLINE_SIZE: int = 8
## オス・メス・速さの色と被らない色
const COMBO_COLOR: Color = Color(1.0, 0.56, 0.18)
const BPM_FONT_SIZE: int = 20
const VOLUME_STEP: float = 0.05
const VOLUME_SLIDER_WIDTH: float = 140.0
const VOLUME_BAR_HEIGHT: float = 8.0
const VOLUME_GRABBER_SIZE: int = 16
const SPEAKER_ICON_SIZE: Vector2 = Vector2(24.0, 20.0)
const SPEAKER_LINE_WIDTH: float = 2.5
const BAR_BG_COLOR: Color = Color(0.92, 0.88, 0.86)
const BPM_BAR_HEIGHT: float = 14.0
## シュートの差し込み口を除いた部分の中央（コンベアーのY座標からの距離）
const MALE_CHUTE_BADGE_OFFSET_Y: float = -244.0
const FEMALE_CHUTE_BADGE_OFFSET_Y: float = 224.0
const KEY_ROW_HEIGHT: float = 36.0
const KEY_ROW_SEPARATION: int = 8
const ACCEL_FONT_SIZE: int = 36
const ACCEL_BADGE_BG_COLOR: Color = Color(1.0, 1.0, 1.0, 0.94)
const ACCEL_ACTIVE_BG_COLOR: Color = Color(0.54, 0.85, 0.82)
const PANEL_BG_COLOR: Color = Color(1.0, 0.99, 0.97, 0.95)

var _score_label: Label
var _combo_label: Label
var _timer_row: HBoxContainer
var _timer_chars: Array[Label] = []
var _bpm_label: Label
var _bpm_bar: ProgressBar
var _male_chute_badge: SymbolBadge
var _female_chute_badge: SymbolBadge
var _accel_badge: PanelContainer
var _accel_arrow: KeyArrow

var _combo_pop_scale: float = 1.0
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


func reset_hud(config: GameConfig) -> void:
	update_score_and_combo(0, 0, false)
	update_timer(config.game_duration_sec)
	update_speed(config.min_run_bpm, 0.0, false)
	_position_chute_badges(config)


func update_score_and_combo(score: int, combo: int, bounce: bool) -> void:
	if _score_label != null:
		_score_label.text = "%d pt" % score
	if _combo_label != null:
		_combo_label.visible = combo >= 2
		_combo_label.text = "%d COMBO!" % combo
		if bounce and _combo_label.visible:
			_combo_pop_scale = 1.32


func update_timer(remaining_sec: float) -> void:
	var clamped: float = maxf(0.0, remaining_sec)
	var mins: int = int(clamped) / 60
	var secs: int = int(clamped) % 60
	if _timer_row != null:
		var text: String = TIMER_FORMAT % [mins, secs]
		for i: int in _timer_chars.size():
			_timer_chars[i].text = text[i]
		_timer_row.modulate = TIMER_URGENT_COLOR if clamped <= TIMER_URGENT_SEC else UiParts.OUTLINE_COLOR


func update_speed(current_bpm: float, heat_ratio: float, is_advancing: bool) -> void:
	if _bpm_label != null:
		_bpm_label.text = "BPM %d" % int(roundf(current_bpm))
	if _bpm_bar != null:
		_bpm_bar.value = heat_ratio * 100.0
	_set_accel_active(is_advancing)


## 加速キーを押している間だけ、加速バッジの背景をミント色にする
func _set_accel_active(active: bool) -> void:
	if _accel_badge == null or active == _is_accel_active:
		return
	_is_accel_active = active
	var style := _accel_badge.get_theme_stylebox(&"panel") as StyleBoxFlat
	style.bg_color = ACCEL_ACTIVE_BG_COLOR if active else ACCEL_BADGE_BG_COLOR
	_accel_arrow.self_modulate = UiParts.OUTLINE_COLOR if active else SPEED_COLOR


func _position_chute_badges(config: GameConfig) -> void:
	_center_badge(_male_chute_badge, Vector2(config.judge_zone_x, config.conveyor_y + MALE_CHUTE_BADGE_OFFSET_Y))
	_center_badge(_female_chute_badge, Vector2(config.judge_zone_x, config.conveyor_y + FEMALE_CHUTE_BADGE_OFFSET_Y))


func _center_badge(badge: SymbolBadge, center: Vector2) -> void:
	if badge != null:
		badge.position = center - badge.custom_minimum_size * 0.5


func _build_ui() -> void:
	# --- 1. 左上：オス・メスの見本と操作キー／加速キー ---
	var legend_panel := _make_card_panel()
	legend_panel.position = HUD_MARGIN
	legend_panel.custom_minimum_size.x = LEGEND_PANEL_WIDTH
	add_child(legend_panel)

	var legend_vbox := UiParts.make_column(LEGEND_SEPARATION)
	legend_panel.add_child(legend_vbox)

	var legend_hbox := HBoxContainer.new()
	legend_vbox.add_child(legend_hbox)
	legend_hbox.add_child(_make_legend_item(ChickProfile.Sex.MALE, MALE_SYMBOL, MALE_KEY, MALE_COLOR))
	legend_hbox.add_child(_make_legend_item(ChickProfile.Sex.FEMALE, FEMALE_SYMBOL, FEMALE_KEY, FEMALE_COLOR))

	_accel_badge = _make_accel_badge()
	legend_vbox.add_child(_accel_badge)

	# --- 2. 上中央：タイマー ---
	var timer_panel := _make_card_panel()
	timer_panel.position = Vector2((SCREEN_WIDTH - TIMER_PANEL_SIZE.x) * 0.5, HUD_MARGIN.y)
	timer_panel.custom_minimum_size = TIMER_PANEL_SIZE
	add_child(timer_panel)

	_timer_row = UiParts.make_centered_row(0)
	timer_panel.add_child(_timer_row)
	for character: String in TIMER_FORMAT % [0, 0]:
		var label := UiParts.make_centered_label(character, TIMER_FONT_SIZE, Color.WHITE, UiParts.NUMBER_FONT)
		label.custom_minimum_size.x = TIMER_COLON_WIDTH if character == ":" else TIMER_DIGIT_WIDTH
		_timer_row.add_child(label)
		_timer_chars.append(label)

	# --- 3. 右上：音量バー／スコア・コンボ／BPMメーター ---
	var right_panel := _make_card_panel()
	right_panel.position = Vector2(SCREEN_WIDTH - HUD_MARGIN.x - SCORE_PANEL_SIZE.x, HUD_MARGIN.y)
	right_panel.custom_minimum_size = SCORE_PANEL_SIZE
	add_child(right_panel)

	var right_vbox := UiParts.make_column(SCORE_PANEL_SEPARATION)
	right_panel.add_child(right_vbox)

	right_vbox.add_child(_make_volume_row())

	var score_row := HBoxContainer.new()
	right_vbox.add_child(score_row)

	score_row.add_child(UiParts.make_label("SCORE", SCORE_CAPTION_FONT_SIZE, UiParts.SUB_TEXT_COLOR, UiParts.TEXT_FONT))

	_score_label = UiParts.make_label("0 pt", SCORE_FONT_SIZE, UiParts.OUTLINE_COLOR, UiParts.NUMBER_FONT)
	score_row.add_child(_score_label)

	# スコアの桁が増えてもはみ出さないよう、コンボは BPM と同じ段の右側に置く
	var speed_row := HBoxContainer.new()
	right_vbox.add_child(speed_row)

	_bpm_label = UiParts.make_label("BPM", BPM_FONT_SIZE, SPEED_COLOR, UiParts.POP_FONT)
	speed_row.add_child(_bpm_label)

	# コンテナは並べ直すときに子の拡大率を 1 に戻すため、コンボは間に枠を挟んで拡大する
	var combo_holder := Control.new()
	combo_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combo_holder.custom_minimum_size.y = UiParts.POP_FONT.get_height(COMBO_FONT_SIZE)
	combo_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_row.add_child(combo_holder)

	_combo_label = UiParts.make_label("", COMBO_FONT_SIZE, COMBO_COLOR, UiParts.POP_FONT)
	UiParts.add_outline(_combo_label, COMBO_OUTLINE_SIZE)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	# 拡大してもパネルからはみ出さないよう、右端を基準にする
	_combo_label.pivot_offset_ratio = Vector2(1.0, 0.5)
	combo_holder.add_child(_combo_label)

	_bpm_bar = ProgressBar.new()
	_bpm_bar.min_value = 0.0
	_bpm_bar.max_value = 100.0
	_bpm_bar.show_percentage = false
	_bpm_bar.custom_minimum_size = Vector2(0.0, BPM_BAR_HEIGHT)
	_bpm_bar.add_theme_stylebox_override("background", _make_bar_style(BAR_BG_COLOR, BPM_BAR_HEIGHT))
	_bpm_bar.add_theme_stylebox_override("fill", _make_bar_style(SPEED_COLOR, BPM_BAR_HEIGHT))
	right_vbox.add_child(_bpm_bar)

	# --- 4. 上下のシュートの丸バッジ（上＝オス、下＝メス） ---
	_male_chute_badge = SymbolBadge.new(MALE_SYMBOL, MALE_COLOR)
	add_child(_male_chute_badge)
	_female_chute_badge = SymbolBadge.new(FEMALE_SYMBOL, FEMALE_COLOR)
	add_child(_female_chute_badge)


## 操作の内容（丸バッジまたは文字）と矢印を横に並べた操作表示
func _make_key_row(action: Control, arrow: KeyArrow) -> HBoxContainer:
	var row := UiParts.make_centered_row(KEY_ROW_SEPARATION)
	row.add_child(action)
	row.add_child(arrow)
	return row


func _make_legend_item(sex: ChickProfile.Sex, symbol: String, key: String, color: Color) -> VBoxContainer:
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	vbox.add_child(_make_key_row(SymbolBadge.new(symbol, color, KEY_ROW_HEIGHT), KeyArrow.new(key, color, KEY_ROW_HEIGHT)))

	var icon_holder := Control.new()
	icon_holder.custom_minimum_size = LEGEND_CHICK_HOLDER_SIZE
	icon_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_holder.add_child(UiParts.make_preview_chick(sex, LEGEND_CHICK_POSITION, LEGEND_CHICK_SCALE))
	vbox.add_child(icon_holder)
	return vbox


func _make_volume_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END

	var icon := Control.new()
	icon.custom_minimum_size = SPEAKER_ICON_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.draw.connect(_draw_speaker_icon.bind(icon))
	row.add_child(icon)

	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = VOLUME_STEP
	slider.value = slider.max_value
	# 矢印キーは仕分けと加速に使うため、フォーカスさせずマウスだけで操作する
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size.x = VOLUME_SLIDER_WIDTH
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill_style := _make_bar_style(UiParts.OUTLINE_COLOR, VOLUME_BAR_HEIGHT)
	slider.add_theme_stylebox_override("slider", _make_bar_style(BAR_BG_COLOR, VOLUME_BAR_HEIGHT))
	slider.add_theme_stylebox_override("grabber_area", fill_style)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_style)
	var grabber := _make_grabber_texture()
	slider.add_theme_icon_override("grabber", grabber)
	slider.add_theme_icon_override("grabber_highlight", grabber)
	slider.value_changed.connect(func(value: float) -> void: volume_changed.emit(value))
	row.add_child(slider)
	return row


## 背景に埋もれないよう濃く縁取った、音量バーの丸いつまみ
func _make_grabber_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.6, 0.7, 0.9, 1.0])
	gradient.colors = PackedColorArray([Color.WHITE, UiParts.OUTLINE_COLOR, UiParts.OUTLINE_COLOR, Color(UiParts.OUTLINE_COLOR, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = VOLUME_GRABBER_SIZE
	texture.height = VOLUME_GRABBER_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _draw_speaker_icon(icon: Control) -> void:
	var center_y: float = SPEAKER_ICON_SIZE.y * 0.5
	icon.draw_colored_polygon(PackedVector2Array([
		Vector2(1.0, center_y - 4.0),
		Vector2(5.0, center_y - 4.0),
		Vector2(11.0, center_y - 9.0),
		Vector2(11.0, center_y + 9.0),
		Vector2(5.0, center_y + 4.0),
		Vector2(1.0, center_y + 4.0),
	]), UiParts.OUTLINE_COLOR)
	for radius: float in [5.0, 10.0]:
		icon.draw_arc(Vector2(11.0, center_y), radius, -PI * 0.25, PI * 0.25, 12, UiParts.OUTLINE_COLOR, SPEAKER_LINE_WIDTH, true)


## 音量バーと BPM ゲージで共用する、両端の丸いバーの見た目
func _make_bar_style(color: Color, height: float) -> StyleBoxFlat:
	var style := UiParts.make_flat_style(color, roundi(height * 0.5))
	style.content_margin_top = height * 0.5
	style.content_margin_bottom = height * 0.5
	return style


func _make_accel_badge() -> PanelContainer:
	var label := UiParts.make_label(ACCEL_TEXT, ACCEL_FONT_SIZE, Color.WHITE, UiParts.COLOR_FONT)
	_accel_arrow = KeyArrow.new(ACCEL_KEY, SPEED_COLOR, KEY_ROW_HEIGHT)
	var badge := _make_card_panel(ACCEL_BADGE_BG_COLOR, SPEED_COLOR)
	badge.add_child(_make_key_row(label, _accel_arrow))
	return badge


func _make_card_panel(bg_col: Color = PANEL_BG_COLOR, border_col: Color = UiParts.OUTLINE_COLOR) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiParts.make_flat_style(bg_col, 16)
	sb.border_color = border_col
	sb.set_border_width_all(3)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", sb)
	return panel
