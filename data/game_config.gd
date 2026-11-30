class_name GameConfig
extends Resource
## ゲーム全体の調整パラメータと、そこから決まる値（加減速量・スコア・ランク等）の計算を持つデータリソース

@export_group("Game Session")
## 難易度・プリセットの表示名
@export var mode_label: String = "むずかしい"
## 1プレイの制限時間（秒）
@export_range(30.0, 300.0, 5.0) var game_duration_sec: float = 60.0
## フィーバー発動に必要な連続正解コンボ数
@export_range(5, 50, 1) var fever_combo_threshold: int = 12

@export_group("Conveyor & Rhythm")
## 画面上の判定枠中心X座標（1280基準）
@export var judge_zone_x: float = 780.0
## コンベアーのY座標（720基準）
@export var conveyor_y: float = 415.0
## 判定枠の片側許容幅（ピクセル）
@export_range(50.0, 140.0, 5.0) var judge_half_width: float = 104.0
## ジャスト拍（ON-BEAT）ボーナスの片側許容幅（ピクセル）
@export_range(15.0, 60.0, 2.0) var perfect_half_width: float = 36.0
## 1拍あたりのひよこ間隔（ピクセル）
@export_range(160.0, 300.0, 5.0) var beat_spacing_px: float = 225.0
## コンベアーの最低BPM（開始時の速度。ミスしてもこれより遅くならない）
@export_range(70.0, 130.0, 2.0) var min_run_bpm: float = 100.0
## 右キー長押し中の加速量（BPM/秒）。上限はなく、離すとその速度を維持する。実際の値は get_accel_bpm_per_sec() で取得する
@export_range(0.5, 20.0, 0.5) var accel_bpm_per_sec: float = 4.0
## ミス・流し落とし時の減速量（BPM）。実際の値は get_miss_bpm_penalty() で取得する
@export_range(0.0, 100.0, 1.0) var miss_bpm_penalty: float = 20.0
## 加速量・減速量をこのプリセットから引き継ぐ（未設定なら自身の値を使う）
@export var speed_change_source: GameConfig
## 加速量・減速量に掛ける倍率（かんたんは「むずかしい」の 0.5 倍）
@export_range(0.1, 2.0, 0.05) var speed_change_scale: float = 1.0
## 開始時にひよこを置かない助走拍数（最初のひよこはこの次の拍で判定枠中央に届く）
@export_range(0, 16, 1) var lead_in_beats: int = 4

@export_group("Scoring")
## 基本仕分けスコア
@export var base_sort_score: int = 100
## ON-BEAT（ジャスト拍）成功時の追加スコア（タイミングはおまけ程度に留める）
@export var on_beat_bonus_score: int = 10
## フィーバー時のスコア倍率（連続正解のご褒美はこの倍率に一本化）
@export var fever_score_multiplier: float = 2.0
## 1スコアあたりの換算出荷単価（リザルト演出用）
@export var yen_per_score: float = 1.2

@export_group("Rank")
## ランク SSS / SS / S / A / B に必要なスコア（決め方は docs/game_design.md のランク基準を参照）
@export var rank_sss_score: int = 38000
@export var rank_ss_score: int = 32000
@export var rank_s_score: int = 25000
@export var rank_a_score: int = 18000
@export var rank_b_score: int = 10000

@export_group("Feel & Juice")
## 正解時の微ヒットストップ時間（秒）
@export_range(0.0, 0.08, 0.005) var correct_hitstop_sec: float = 0.028
## ミス時のヒットストップ時間（秒）
@export_range(0.0, 0.15, 0.005) var miss_hitstop_sec: float = 0.065
## 正解時の画面微振動の強さ（ピクセル）
@export_range(0.0, 12.0, 0.5) var correct_shake_strength: float = 3.0
## ミス時の画面振動の強さ（ピクセル）
@export_range(0.0, 24.0, 0.5) var miss_shake_strength: float = 11.0

@export_group("Wave Difficulty")
## 同時に付く装飾（お邪魔要素）の最大数（0にすると常に装飾なし）
@export_range(0, 2, 1) var max_accessories: int = 2
## 導入フェーズ（装飾0個）の終了秒数
@export var wave_intro_end_sec: float = 10.0
## 中盤フェーズ（装飾最大1個）の終了秒数
@export var wave_mid_end_sec: float = 30.0
## 終盤フェーズ（装飾最大2個）の開始秒数以降はフル難度
@export var wave_climax_start_sec: float = 48.0


func get_accel_bpm_per_sec() -> float:
	return _get_speed_change_source().accel_bpm_per_sec * speed_change_scale


func get_miss_bpm_penalty() -> float:
	return _get_speed_change_source().miss_bpm_penalty * speed_change_scale


func get_sort_score(is_on_beat: bool, is_fever: bool) -> int:
	## 正解 1 匹あたりの獲得スコア
	var beat_bonus: int = on_beat_bonus_score if is_on_beat else 0
	var raw_points: float = float(base_sort_score + beat_bonus)
	if is_fever:
		raw_points *= fever_score_multiplier
	return int(roundf(raw_points))


func get_rank_thresholds() -> Array[int]:
	## 上位ランクから順の必要スコア（SSS, SS, S, A, B）
	return [rank_sss_score, rank_ss_score, rank_s_score, rank_a_score, rank_b_score]


func get_rank_index(score: int) -> int:
	## 0 = SSS, 1 = SS, 2 = S, 3 = A, 4 = B, 5 = C
	var thresholds: Array[int] = get_rank_thresholds()
	for i: int in range(thresholds.size()):
		if score >= thresholds[i]:
			return i
	return thresholds.size()


func get_theoretical_max_bpm() -> float:
	## 制限時間中ずっと右キーを押し続け、ノーミスだった場合に到達する BPM
	return min_run_bpm + get_accel_bpm_per_sec() * game_duration_sec


func _get_speed_change_source() -> GameConfig:
	return speed_change_source if speed_change_source != null else self
