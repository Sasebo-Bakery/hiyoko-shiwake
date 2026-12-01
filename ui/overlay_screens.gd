class_name OverlayScreens
extends Control
## 開始ダイアログ・カウントダウン・リザルト画面を管理するオーバーレイUI
## 桜井流原則（最初の導入を短く直感的に／リザルトは要点を絞って即リトライ）を実装。

## 開始・リトライのボタンが押された
signal start_requested

## GameConfig.get_rank_index() の順（SSS, SS, S, A, B, C）
const RANK_NAMES: Array[String] = ["SSS", "SS", "S", "A", "B", "C"]
const START_TEXT: String = "Sort the chicks!"
const START_HINT_TEXT: String = "Accessories may hide some features."
const START_HINT_FONT_SIZE: int = 18
const START_BUTTON_TEXT: String = "START"
const RETRY_BUTTON_TEXT: String = "RETRY"
const GO_TEXT: String = "GO!"
const START_DIALOG_WIDTH: float = 640.0
const RESULT_DIALOG_WIDTH: float = 740.0
const PREVIEW_PULSE_INTERVAL_SEC: float = 0.52
const PREVIEW_PULSE_STRENGTH: float = 0.8
const PREVIEW_SIZE: Vector2 = Vector2(264.0, 152.0)
const PREVIEW_SEPARATION: int = 24
const PREVIEW_CHICK_POSITION: Vector2 = Vector2(122.0, 80.0)
const PREVIEW_CHICK_SCALE: float = 1.1
const PREVIEW_KEY_POSITION: Vector2 = Vector2(200.0, 48.0)
const PREVIEW_BADGE_POSITION: Vector2 = Vector2(12.0, 0.0)
const ACCEL_ROW_SEPARATION: int = 12
const ACCEL_FONT_SIZE: int = 28
const COUNTDOWN_FONT_SIZE: int = 160
const COUNTDOWN_OUTLINE_SIZE: int = 32
const COUNTDOWN_COLOR: Color = Color(1.0, 0.80, 0.22)
const COUNTDOWN_POP_SCALE: float = 1.4
const COUNTDOWN_POP_SEC: float = 0.2
const STAT_MIN_WIDTH: float = 150.0
const STAT_CAPTION_FONT_SIZE: int = 16
const STAT_VALUE_FONT_SIZE: int = 30
const SUB_TEXT_COLOR: Color = Color(0.55, 0.38, 0.45)

var _start_dialog: ModalDialog
var _result_dialog: ModalDialog
var _countdown_label: Label
var _countdown_tween: Tween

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
	# プレイ中に背後の HUD の音量バーを操作できるよう、マウス入力を遮らない（ダイアログ表示中は ModalDialog が遮る）
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_start_dialog()
	_build_result_screen()
	_build_countdown_label()
	_show_only(_start_dialog)


func _process(delta: float) -> void:
	# 開始ダイアログのプレビューひよこを可愛く揺らす
	if _start_dialog.visible:
		_preview_pulse_timer += delta
		if _preview_pulse_timer >= PREVIEW_PULSE_INTERVAL_SEC:
			_preview_pulse_timer -= PREVIEW_PULSE_INTERVAL_SEC
			for ch: Chick in _preview_chicks:
				ch.pulse_beat(PREVIEW_PULSE_STRENGTH)

	# リザルトスコアの気持ちいい高速カウントアップ演出（桜井 #198）
	if _counting_result:
		var step: float = maxf(240.0, float(_target_score) * 2.4) * delta
		_display_score = minf(float(_target_score), _display_score + step)
		var shown: int = int(roundf(_display_score))
		_set_result_score(shown)
		if shown >= _target_score:
			_counting_result = false


func show_countdown(count: int) -> void:
	## カウントの数字を弾ませて表示する（0 は GO!）
	_show_only(_countdown_label)
	_countdown_label.text = str(count) if count > 0 else GO_TEXT
	_countdown_label.scale = Vector2.ONE * COUNTDOWN_POP_SCALE
	if _countdown_tween != null:
		_countdown_tween.kill()
	_countdown_tween = create_tween()
	_countdown_tween.tween_property(_countdown_label, "scale", Vector2.ONE, COUNTDOWN_POP_SEC).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func show_result(
	score: int,
	correct_count: int,
	miss_count: int,
	max_combo: int,
	max_bpm: float,
	rank_index: int
) -> void:
	_show_only(_result_dialog)

	_target_score = score
	_display_score = 0.0

	_result_dialog.set_title("RANK %s" % RANK_NAMES[rank_index])
	_set_result_score(0)
	_success_value_label.text = str(correct_count)
	_miss_value_label.text = str(miss_count)
	_max_combo_value_label.text = str(max_combo)
	_max_bpm_value_label.text = str(roundi(max_bpm))


func hide_all() -> void:
	_show_only(null)


## 指定した画面だけを表示する（null ならすべて隠す）
func _show_only(target: Control) -> void:
	var dialogs: Array[ModalDialog] = [_start_dialog, _result_dialog]
	for dialog: ModalDialog in dialogs:
		if dialog == target:
			dialog.open()
		else:
			dialog.close()
	_countdown_label.visible = target == _countdown_label
	_counting_result = target == _result_dialog


func _build_start_dialog() -> void:
	_start_dialog = _add_dialog(START_TEXT, START_BUTTON_TEXT, START_DIALOG_WIDTH)
	var content: VBoxContainer = _start_dialog.get_content()

	_add_centered_label(content, START_HINT_TEXT, START_HINT_FONT_SIZE, SUB_TEXT_COLOR)

	# プレビューひよこ2体（オス vs メス）
	var compare_hbox := UiParts.make_centered_row(PREVIEW_SEPARATION)
	content.add_child(compare_hbox)
	compare_hbox.add_child(_make_preview(ChickProfile.Sex.MALE, GameHud.MALE_SYMBOL, GameHud.MALE_KEY, GameHud.MALE_COLOR))
	compare_hbox.add_child(_make_preview(ChickProfile.Sex.FEMALE, GameHud.FEMALE_SYMBOL, GameHud.FEMALE_KEY, GameHud.FEMALE_COLOR))

	var accel_row := UiParts.make_centered_row(ACCEL_ROW_SEPARATION)
	content.add_child(accel_row)
	accel_row.add_child(UiParts.make_label(GameHud.ACCEL_TEXT, ACCEL_FONT_SIZE, GameHud.ACCEL_COLOR))
	accel_row.add_child(KeyCap.new(GameHud.ACCEL_KEY, GameHud.ACCEL_COLOR))


func _build_countdown_label() -> void:
	_countdown_label = UiParts.make_centered_label("", COUNTDOWN_FONT_SIZE, COUNTDOWN_COLOR)
	_countdown_label.add_theme_color_override("font_outline_color", UiParts.OUTLINE_COLOR)
	_countdown_label.add_theme_constant_override("outline_size", COUNTDOWN_OUTLINE_SIZE)
	_countdown_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_countdown_label.pivot_offset_ratio = Vector2(0.5, 0.5)
	add_child(_countdown_label)


func _build_result_screen() -> void:
	_result_dialog = _add_dialog("", RETRY_BUTTON_TEXT, RESULT_DIALOG_WIDTH)
	var vbox: VBoxContainer = _result_dialog.get_content()

	_result_score_label = _add_centered_label(vbox, "", 54, UiParts.OUTLINE_COLOR)

	var stats_hbox := HBoxContainer.new()
	stats_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(stats_hbox)

	_success_value_label = _add_result_stat(stats_hbox, "SUCCESS")
	_miss_value_label = _add_result_stat(stats_hbox, "MISS")
	_max_combo_value_label = _add_result_stat(stats_hbox, "MAX COMBO")
	_max_bpm_value_label = _add_result_stat(stats_hbox, "MAX BPM")


func _add_dialog(title: String, button_text: String, min_width: float) -> ModalDialog:
	var dialog := ModalDialog.new(title, button_text, min_width)
	dialog.confirmed.connect(func() -> void: start_requested.emit())
	add_child(dialog)
	return dialog


## 項目名と数値を縦に並べた成績欄を追加し、数値のラベルを返す
func _add_result_stat(parent: HBoxContainer, caption: String) -> Label:
	var stat_vbox := VBoxContainer.new()
	stat_vbox.custom_minimum_size.x = STAT_MIN_WIDTH
	parent.add_child(stat_vbox)

	_add_centered_label(stat_vbox, caption, STAT_CAPTION_FONT_SIZE, SUB_TEXT_COLOR)

	return _add_centered_label(stat_vbox, "", STAT_VALUE_FONT_SIZE, UiParts.OUTLINE_COLOR)


func _set_result_score(score: int) -> void:
	# 3桁ごとにカンマを入れる
	var digits: String = str(score)
	for i: int in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ",")
	_result_score_label.text = "%s pt" % digits


## ひよこ・性別バッジ・操作キーをまとめた見本
func _make_preview(sex: ChickProfile.Sex, symbol: String, key: String, color: Color) -> Control:
	var preview := Control.new()
	preview.custom_minimum_size = PREVIEW_SIZE

	var ch: Chick = UiParts.make_preview_chick(sex, PREVIEW_CHICK_POSITION, PREVIEW_CHICK_SCALE)
	preview.add_child(ch)
	_preview_chicks.append(ch)

	var key_cap := KeyCap.new(key, color)
	key_cap.position = PREVIEW_KEY_POSITION
	preview.add_child(key_cap)

	var badge := SymbolBadge.new(symbol, color)
	badge.position = PREVIEW_BADGE_POSITION
	preview.add_child(badge)
	return preview


func _add_centered_label(parent: Container, text: String, font_size: int, color: Color) -> Label:
	var lbl := UiParts.make_centered_label(text, font_size, color)
	parent.add_child(lbl)
	return lbl
