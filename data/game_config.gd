class_name GameConfig
extends Resource
## ゲーム全体の調整パラメータを保持するデータリソース（外出し設定）

@export_group("Game Session")
## 難易度・プリセットの表示名
@export var mode_label: String = "ふつう"
## 1プレイの制限時間（秒）
@export_range(30.0, 300.0, 5.0) var game_duration_sec: float = 90.0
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
## 右キー押下直後の最低走行BPM
@export_range(70.0, 130.0, 2.0) var min_run_bpm: float = 98.0
## 右キー押し続け時の最高BPM
@export_range(130.0, 220.0, 2.0) var max_run_bpm: float = 172.0
## 右キー長押しで最低→最高BPMに達する加速レート（ratio/秒）
@export_range(0.03, 0.25, 0.01) var accel_ratio_per_sec: float = 0.085
## 右キーを離したときの停止ブレーキの強さ（ratio/秒）
@export_range(1.0, 8.0, 0.2) var stop_brake_rate: float = 4.2
## 右キーを離している間の加速ゲージ自然低下レート（ratio/秒）
@export_range(0.05, 1.0, 0.05) var idle_heat_decay_per_sec: float = 0.35
## ミス・流し落とし時の加速ゲージ低下量（0.0〜1.0）
@export_range(0.1, 1.0, 0.05) var miss_heat_penalty: float = 0.55

@export_group("Scoring")
## 基本仕分けスコア
@export var base_sort_score: int = 100
## コンボ1あたりの加算スコア
@export var combo_step_score: int = 10
## コンボ加算の上限回数
@export var combo_bonus_cap: int = 30
## ON-BEAT（ジャスト拍）成功時の追加スコア
@export var on_beat_bonus_score: int = 50
## フィーバー時のスコア倍率
@export var fever_score_multiplier: float = 1.5
## 1スコアあたりの換算出荷単価（リザルト演出用）
@export var yen_per_score: float = 1.2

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
@export var wave_intro_end_sec: float = 15.0
## 中盤フェーズ（装飾最大1個）の終了秒数
@export var wave_mid_end_sec: float = 45.0
## 終盤フェーズ（装飾最大2個）の開始秒数以降はフル難度
@export var wave_climax_start_sec: float = 72.0
