class_name Main
extends Node
## ゲーム全体を調停するルートオーケストレーター（Call Down, Signal Up）
## セッション状態、スコア・コンボ・フィーバー判定、微ヒットストップ、画面振動を統括する。

enum SessionState {
	TITLE,
	PLAYING,
	RESULT,
}

@export var config: GameConfig = preload("res://data/default_game_config.tres")
@export var easy_config: GameConfig = preload("res://data/easy_game_config.tres")

@onready var _stage_root: Node2D = %StageRoot
@onready var _conveyor: ConveyorSystem = %ConveyorSystem
@onready var _effects: PopEffectLayer = %PopEffectLayer
@onready var _audio: RhythmAudioSystem = %RhythmAudioSystem
@onready var _hud: GameHud = %GameHud
@onready var _overlays: OverlayScreens = %OverlayScreens

var _active_config: GameConfig
var _use_easy_mode: bool = false
var _state: SessionState = SessionState.TITLE
var _remaining_sec: float = 90.0
var _elapsed_sec: float = 0.0
var _score: int = 0
var _combo: int = 0
var _max_combo: int = 0
var _correct_count: int = 0
var _wrong_count: int = 0
var _drop_count: int = 0
var _max_bpm: float = 0.0
var _is_fever: bool = false

# ミス時ヒットストップ＆画面振動（エフェクトは止めずにコンベアーだけ一瞬止める）
var _hitstop_timer: float = 0.0
var _shake_strength: float = 0.0
var _shake_vertical_only: bool = false


func _ready() -> void:
	if config == null:
		config = GameConfig.new()
	if easy_config == null:
		easy_config = GameConfig.new()
		easy_config.mode_label = "かんたん"
		easy_config.max_accessories = 0
	_active_config = config

	_conveyor.beat_step_reached.connect(_on_beat_step_reached)
	_conveyor.chick_missed.connect(_on_chick_missed)
	_conveyor.speed_updated.connect(_on_speed_updated)
	_hud.mute_toggled.connect(_on_mute_toggled)
	_hud.max_speed_test_requested.connect(_on_max_speed_test_requested)
	_overlays.start_requested.connect(_on_start_requested)
	_overlays.retry_requested.connect(_start_game)
	_overlays.title_requested.connect(_return_to_title)

	_hud.visible = false
	_hud.reset_hud(_active_config.game_duration_sec, _active_config)
	_overlays.show_title()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return

	# ミュート切替（どの画面でもMキーで即切替）
	if event is InputEventKey:
		var key_ev := event as InputEventKey
		if key_ev.pressed and key_ev.keycode == KEY_M:
			_on_mute_toggled()
			return

	match _state:
		SessionState.TITLE:
			if event.is_action_pressed(&"ui_accept"):
				_on_start_requested(_overlays.is_easy_selected())
			elif event.is_action_pressed(&"ui_left"):
				_overlays.set_easy_selected(false)
			elif event.is_action_pressed(&"ui_right"):
				_overlays.set_easy_selected(true)
		SessionState.RESULT:
			if event.is_action_pressed(&"ui_accept"):
				_start_game()
			elif event.is_action_pressed(&"ui_cancel"):
				_return_to_title()
			elif event is InputEventKey:
				var key_ev := event as InputEventKey
				if key_ev.pressed and key_ev.keycode == KEY_R:
					_start_game()
		SessionState.PLAYING:
			if event.is_action_pressed(&"sort_male"):
				_handle_sort_input(ChickProfile.Sex.MALE)
			elif event.is_action_pressed(&"sort_female"):
				_handle_sort_input(ChickProfile.Sex.FEMALE)
			elif event.is_action_pressed(&"ui_cancel"):
				_return_to_title()
			elif event is InputEventKey:
				var key_ev := event as InputEventKey
				if key_ev.pressed and key_ev.keycode == KEY_T:
					_on_max_speed_test_requested()


func _process(delta: float) -> void:
	_update_screen_shake(delta)

	if _state != SessionState.PLAYING:
		return

	# 右キー／Dキーの長押し状態をコンベアーへ伝える
	var advancing: bool = Input.is_action_pressed(&"belt_advance")
	_conveyor.set_advancing(advancing)

	# ミス時のヒットストップ中はコンベアーのみ一瞬止めて手応えを強調（エフェクトは動かし続ける）
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		_conveyor.set_process(false)
		return
	elif not _conveyor.is_processing():
		_conveyor.set_process(true)

	# タイマー更新
	_elapsed_sec += delta
	_remaining_sec = maxf(0.0, _active_config.game_duration_sec - _elapsed_sec)
	_conveyor.set_session_elapsed(_elapsed_sec)
	_hud.update_timer(_remaining_sec, _elapsed_sec, _active_config)
	_audio.tick_idle(delta, true, _conveyor.is_belt_moving())

	if _remaining_sec <= 0.0:
		_finish_game()


func _on_start_requested(use_easy_mode: bool) -> void:
	_use_easy_mode = use_easy_mode
	_active_config = easy_config if _use_easy_mode else config
	_start_game()


func _return_to_title() -> void:
	_state = SessionState.TITLE
	_hitstop_timer = 0.0
	_shake_strength = 0.0
	_stage_root.position = Vector2.ZERO
	_conveyor.set_process(true)
	_conveyor.stop_session()
	_effects.clear_all()
	_hud.visible = false
	_overlays.set_easy_selected(_use_easy_mode)
	_overlays.show_title()


func _start_game() -> void:
	if _active_config == null:
		_active_config = easy_config if _use_easy_mode else config
	_state = SessionState.PLAYING
	_remaining_sec = _active_config.game_duration_sec
	_elapsed_sec = 0.0
	_score = 0
	_combo = 0
	_max_combo = 0
	_correct_count = 0
	_wrong_count = 0
	_drop_count = 0
	_max_bpm = 0.0
	_is_fever = false
	_hitstop_timer = 0.0
	_shake_strength = 0.0
	_stage_root.position = Vector2.ZERO

	_effects.clear_all()
	_audio.reset()
	_conveyor.set_process(true)
	_conveyor.start_session(_active_config)
	_hud.visible = true
	_hud.reset_hud(_active_config.game_duration_sec, _active_config)
	_overlays.hide_all()


func _finish_game() -> void:
	_state = SessionState.RESULT
	_conveyor.set_process(true)
	_conveyor.stop_session()
	_hud.visible = false
	_overlays.show_result(
		_score,
		_correct_count,
		_wrong_count,
		_drop_count,
		_max_combo,
		_max_bpm,
		_active_config.yen_per_score,
		_active_config.mode_label
	)


func _handle_sort_input(chosen_sex: ChickProfile.Sex) -> void:
	var result: Dictionary = _conveyor.attempt_sort(chosen_sex)
	var world_pos: Vector2 = result["world_pos"]

	if not bool(result["found"]):
		_audio.play_empty_tap()
		return

	if bool(result["correct"]):
		var is_on_beat: bool = bool(result["on_beat"])
		var sorted_chick: Chick = result["chick"] as Chick
		var sex: ChickProfile.Sex = sorted_chick.profile.sex
		_correct_count += 1
		_combo += 1
		_max_combo = maxi(_max_combo, _combo)

		var entered_fever: bool = false
		if not _is_fever and _combo >= _active_config.fever_combo_threshold:
			_is_fever = true
			entered_fever = true
			_conveyor.set_fever(true)
			_hud.set_fever(true)
			_audio.play_fever_start()
			_effects.spawn_fever_banner(Vector2(640.0, 260.0))

		# スコア計算
		var combo_bonus: int = mini(_combo, _active_config.combo_bonus_cap) * _active_config.combo_step_score
		var beat_bonus: int = _active_config.on_beat_bonus_score if is_on_beat else 0
		var raw_points: float = float(_active_config.base_sort_score + combo_bonus + beat_bonus)
		if _is_fever:
			raw_points *= _active_config.fever_score_multiplier
		_score += int(roundf(raw_points))

		_audio.play_sort_chirp(sex, _combo, is_on_beat)
		_effects.spawn_correct_burst(world_pos, sex == ChickProfile.Sex.MALE, is_on_beat, _is_fever)
		_hud.update_score_and_combo(_score, _combo, true)

		# 正解時の気持ちよい小ヒットストップ＋縦微振動（桜井 #047 / #103）
		# 拍の時計（ベルト・BGM）は止めず、仕分けたひよこだけを止めてリズム同期を保つ
		sorted_chick.hold_pose(_active_config.correct_hitstop_sec * (1.3 if (is_on_beat or entered_fever) else 1.0))
		_trigger_shake(_active_config.correct_shake_strength * (1.5 if is_on_beat else 1.0), true)
	else:
		_wrong_count += 1
		_break_combo()
		_audio.play_wrong_sort()
		_effects.spawn_miss_burst(world_pos, "ぎゃくっ！×")
		_hitstop_timer = _active_config.miss_hitstop_sec
		_trigger_shake(_active_config.miss_shake_strength, false)


func _break_combo() -> void:
	_combo = 0
	if _is_fever:
		_is_fever = false
		_conveyor.set_fever(false)
		_hud.set_fever(false)
	_hud.update_score_and_combo(_score, 0, false)


func _trigger_shake(strength: float, vertical_only: bool) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_vertical_only = vertical_only


func _update_screen_shake(delta: float) -> void:
	if _shake_strength <= 0.15:
		_shake_strength = 0.0
		_stage_root.position = Vector2.ZERO
		return
	var offset_x: float = 0.0 if _shake_vertical_only else randf_range(-_shake_strength, _shake_strength)
	var offset_y: float = randf_range(-_shake_strength, _shake_strength)
	_stage_root.position = Vector2(offset_x, offset_y)
	_shake_strength = maxf(0.0, _shake_strength - delta * 52.0)


func _on_beat_step_reached(global_step: int, heat_ratio: float, current_bpm: float) -> void:
	_max_bpm = maxf(_max_bpm, current_bpm)
	_audio.trigger_step(global_step, heat_ratio, _is_fever)


func _on_chick_missed(_chick: Chick, world_pos: Vector2) -> void:
	if _state != SessionState.PLAYING:
		return
	_drop_count += 1
	_break_combo()
	_audio.play_drop_miss()
	_effects.spawn_miss_burst(world_pos, "あっ…落ちた！")
	_trigger_shake(_active_config.miss_shake_strength * 0.85, false)


func _on_speed_updated(current_bpm: float, heat_ratio: float, is_advancing: bool) -> void:
	_hud.update_speed(current_bpm, heat_ratio, is_advancing)


func _on_mute_toggled() -> void:
	var next_muted: bool = not _audio.is_muted()
	_audio.set_muted(next_muted)
	_hud.set_mute_state(next_muted)


func _on_max_speed_test_requested() -> void:
	if _state != SessionState.PLAYING:
		return
	_conveyor.boost_to_max_speed()
	_audio.play_fever_start()
	_effects.spawn_custom_banner(Vector2(640.0, 290.0), "⚡ MAX BPM (%d)!! ⚡" % int(roundf(_active_config.max_run_bpm)), Color(1.0, 0.64, 0.16))
