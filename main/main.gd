class_name Main
extends Node
## ゲーム全体を調停するルートオーケストレーター（Call Down, Signal Up）
## セッション状態、スコア・コンボ・フィーバー判定、微ヒットストップ、画面振動を統括する。

enum SessionState {
	READY,
	COUNTDOWN,
	PLAYING,
	RESULT,
}

@export var config: GameConfig = preload("res://data/default_game_config.tres")

@onready var _stage_root: Node2D = %StageRoot
@onready var _background: StageBackground = %StageBackground
@onready var _conveyor: ConveyorSystem = %ConveyorSystem
@onready var _effects: PopEffectLayer = %PopEffectLayer
@onready var _audio: RhythmAudioSystem = %RhythmAudioSystem
@onready var _hud: GameHud = %GameHud
@onready var _overlays: OverlayScreens = %OverlayScreens

var _state: SessionState = SessionState.READY
var _countdown_beats: int = 0
var _remaining_sec: float = 0.0
var _elapsed_sec: float = 0.0
var _score: int = 0
var _best_score: int = 0
var _combo: int = 0
var _max_combo: int = 0
var _correct_count: int = 0
var _miss_count: int = 0
var _max_bpm: float = 0.0
var _is_fever: bool = false
# TODO: 開発用のため最終的に削除する（T キー・ConveyorSystem.get_centered_chick()・関連ドキュメントも含む）
## 開発用オートモード（判定枠中央に来たひよこを自動で正しく仕分ける。→は手動のまま）
var _is_auto_play: bool = false

# ミス時ヒットストップ＆画面振動（エフェクトは止めずにコンベアーだけ一瞬止める）
var _hitstop_timer: float = 0.0
var _shake_strength: float = 0.0
var _shake_vertical_only: bool = false


func _ready() -> void:
	if config == null:
		config = GameConfig.new()
	_conveyor.config = config
	_best_score = BestScoreStore.load_score()

	_conveyor.chick_missed.connect(_on_chick_missed)
	_conveyor.speed_updated.connect(_on_speed_updated)
	_hud.volume_changed.connect(_audio.set_master_volume)
	_overlays.start_requested.connect(_start_game)

	_hud.reset_hud(config)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return

	match _state:
		SessionState.READY, SessionState.RESULT:
			if event.is_action_pressed(&"confirm"):
				_start_game()
		SessionState.COUNTDOWN, SessionState.PLAYING:
			if event.is_action_pressed(&"sort_male"):
				_handle_sort_input(ChickProfile.Sex.MALE)
			elif event.is_action_pressed(&"sort_female"):
				_handle_sort_input(ChickProfile.Sex.FEMALE)
			elif event.is_action_pressed(&"restart"):
				_start_game()
			elif event is InputEventKey:
				var key_ev := event as InputEventKey
				if key_ev.pressed and key_ev.keycode == KEY_T:
					_is_auto_play = not _is_auto_play


func _process(delta: float) -> void:
	_update_screen_shake(delta)

	if _state == SessionState.COUNTDOWN:
		_update_countdown()
	if _state != SessionState.PLAYING:
		return

	# 右キー／Dキーの長押し状態をコンベアーへ伝える
	var advancing: bool = Input.is_action_pressed(&"belt_advance")
	_conveyor.set_advancing(advancing)

	# ミス時のヒットストップ中はコンベアーのみ一瞬止めて手応えを強調（エフェクトは動かし続ける）
	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		_conveyor.set_process(false)
		_audio.pause_bgm()
		return
	elif not _conveyor.is_processing():
		_conveyor.set_process(true)

	if _is_auto_play:
		var auto_chick: Chick = _conveyor.get_centered_chick()
		if auto_chick != null:
			_handle_sort_input(auto_chick.profile.sex)

	# タイマー更新
	_elapsed_sec += delta
	_remaining_sec = maxf(0.0, config.game_duration_sec - _elapsed_sec)
	_conveyor.set_session_elapsed(_elapsed_sec)
	_hud.update_timer(_remaining_sec)

	if _remaining_sec <= 0.0:
		_finish_game()


func _start_game() -> void:
	_state = SessionState.COUNTDOWN
	_countdown_beats = 0
	_remaining_sec = config.game_duration_sec
	_elapsed_sec = 0.0
	_score = 0
	_combo = 0
	_max_combo = 0
	_correct_count = 0
	_miss_count = 0
	_max_bpm = 0.0
	_set_fever(false)
	_hitstop_timer = 0.0
	_shake_strength = 0.0
	_stage_root.position = Vector2.ZERO

	_effects.clear_all()
	_audio.stop_bgm()
	_conveyor.set_process(true)
	_conveyor.start_session(config)
	_hud.visible = true
	_hud.reset_hud(config)
	_update_countdown()


func _update_countdown() -> void:
	## 助走の拍に合わせてカウントダウンを進め、助走が終わったらタイマーと加速を有効にする
	var remaining_beats: int = config.lead_in_beats - int(floorf(_conveyor.get_belt_beat_pos()))
	if remaining_beats <= 0:
		_state = SessionState.PLAYING
		_overlays.hide_all()
	elif remaining_beats != _countdown_beats:
		_countdown_beats = remaining_beats
		# 最後の 1 拍が GO!（0）になるように、残り拍数から 1 を引く
		_overlays.show_countdown(remaining_beats - 1)


func _finish_game() -> void:
	_state = SessionState.RESULT
	_conveyor.set_process(true)
	_conveyor.stop_session()
	_audio.stop_bgm()
	_hud.visible = false

	var is_new_record: bool = _score > _best_score
	if is_new_record:
		_best_score = _score
		BestScoreStore.save_score(_best_score)

	_overlays.show_result(
		_score,
		_correct_count,
		_miss_count,
		_max_combo,
		_max_bpm,
		config.get_rank_index(_score),
		_best_score,
		is_new_record
	)


func _handle_sort_input(chosen_sex: ChickProfile.Sex) -> void:
	var result: Dictionary = _conveyor.attempt_sort(chosen_sex)
	var world_pos: Vector2 = result["world_pos"]

	if not bool(result["found"]):
		return

	if bool(result["correct"]):
		var is_on_beat: bool = bool(result["on_beat"])
		var sorted_chick: Chick = result["chick"] as Chick
		var sex: ChickProfile.Sex = sorted_chick.profile.sex
		_correct_count += 1
		_combo += 1
		_max_combo = maxi(_max_combo, _combo)

		var entered_fever: bool = false
		if not _is_fever and _combo >= config.fever_combo_threshold:
			_set_fever(true)
			entered_fever = true
			_effects.spawn_fever_burst(Vector2(640.0, 260.0))

		_score += config.get_sort_score(is_on_beat, _is_fever)

		_audio.play_sort_chirp(sex, _combo)
		_effects.spawn_correct_burst(world_pos, sex == ChickProfile.Sex.MALE, is_on_beat, _is_fever)
		_hud.update_score_and_combo(_score, _combo, true)

		# 正解時の気持ちよい小ヒットストップ＋縦微振動（桜井 #047 / #103）
		# 拍の時計（ベルト・BGM）は止めず、仕分けたひよこだけを止めてリズム同期を保つ
		sorted_chick.hold_pose(config.correct_hitstop_sec * (1.3 if (is_on_beat or entered_fever) else 1.0))
		_trigger_shake(config.correct_shake_strength * (1.5 if is_on_beat else 1.0), true)
	else:
		_miss_count += 1
		_break_combo()
		_audio.play_wrong_sort()
		_effects.spawn_miss_burst(world_pos)
		_hitstop_timer = config.miss_hitstop_sec
		_trigger_shake(config.miss_shake_strength, false)


func _break_combo() -> void:
	_combo = 0
	if _is_fever:
		_set_fever(false)
	_hud.update_score_and_combo(_score, 0, false)


func _set_fever(fever: bool) -> void:
	_is_fever = fever
	_background.set_fever(fever)
	_conveyor.set_fever(fever)
	_audio.set_fever(fever)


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


func _on_chick_missed(_chick: Chick, world_pos: Vector2) -> void:
	if _state != SessionState.PLAYING:
		return
	_miss_count += 1
	_break_combo()
	_audio.play_drop_miss()
	_effects.spawn_miss_burst(world_pos)
	_trigger_shake(config.miss_shake_strength * 0.85, false)


func _on_speed_updated(current_bpm: float, heat_ratio: float, is_advancing: bool) -> void:
	_max_bpm = maxf(_max_bpm, current_bpm)
	# コンベアー更新直後の拍位置で同期する（Main._process はコンベアーより先に走り1フレーム古いため）
	var belt_beat_pos: float = _conveyor.get_belt_beat_pos()
	_background.sync_belt(belt_beat_pos, config.beat_spacing_px, heat_ratio)
	_hud.update_speed(current_bpm, heat_ratio, is_advancing, belt_beat_pos)
	_audio.sync_bgm(belt_beat_pos, current_bpm)
