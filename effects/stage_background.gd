class_name StageBackground
extends Node2D
## ステージの背景（波形の地・3 層で流れる輪／丸／線・フィーバーのイコライザー）
## 渡されたベルトの拍位置だけで流れるため、ベルトが止まれば背景の流れも止まる。

enum MotifKind {
	RING,
	DOT,
	LINE,
}


class Motif:
	var kind: MotifKind
	var base_position: Vector2
	## 輪・丸の半径。線では先に添える丸の半径（0 なら添えない）
	var radius: float
	## 輪と線の太さ
	var thickness: float
	var length: float
	var is_mint: bool
	## 地の色から模様の色へ寄せる割合
	var strength: float


const VIEW_SIZE: Vector2 = Vector2(1280.0, 720.0)
## 画面振動でも端が途切れないよう、画面の外まで描く幅
const BLEED: float = 40.0
## 模様が画面外で折り返す余白。どの模様も（最大まで伸びた線と先の丸も）中心から端までがこれより短い
const WRAP_MARGIN: float = 240.0
const LAYOUT_SEED: int = 20261202

# 重なっても濃さが変わらないよう、色はすべて不透明にする
const BASE_COLOR: Color = Color(0.20, 0.69, 0.64)
## 奥（上）から順に重ねる波の色と、境目の高さ
const WAVE_COLORS: Array[Color] = [Color(0.16, 0.66, 0.61), Color(0.13, 0.62, 0.57), Color(0.10, 0.57, 0.53)]
const WAVE_TOPS: Array[float] = [150.0, 360.0, 590.0]
const WAVE_AMPLITUDE: float = 16.0
## 波を流す速さ（ベルトの移動量に対する比率）
const WAVE_PARALLAX: float = 0.05
const WAVE_LENGTH: float = 420.0
const WAVE_STEP: float = 20.0
## 波ごとに山の位置をずらす角度
const WAVE_PHASE_STEP: float = 2.1
## 波の境目をなめらかに見せる線の太さ
const WAVE_EDGE_WIDTH: float = 1.5

## 模様を流す速さ（ベルトの移動量に対する比率）。フィーバー中も 1.0 未満に保ち、ベルトより速く流さない
const PARALLAX: Dictionary[MotifKind, float] = {
	MotifKind.RING: 0.10,
	MotifKind.DOT: 0.20,
	MotifKind.LINE: 0.35,
}
const FEVER_SPEED_SCALE: float = 2.0
## フィーバー中に拍の間で跳ねる高さ（拍の頭で着地する）
const HOP_HEIGHT: Dictionary[MotifKind, float] = {
	MotifKind.RING: 16.0,
	MotifKind.DOT: 26.0,
	MotifKind.LINE: 0.0,
}
const FEVER_BLEND_SPEED: float = 4.5
## 拍の頭で輪と丸が大きくなる割合
const BEAT_PULSE_SCALE: float = 0.10

const MOTIF_WHITE: Color = Color(0.96, 1.0, 0.99)
const MOTIF_MINT: Color = Color(0.66, 0.96, 0.90)

# 輪・丸・線の半径（RADIUS）・太さ（THICKNESS）・長さ（LENGTH）・色の強さ（STRENGTH）は、（最小, 最大）の範囲から模様ごとに選ぶ

## 輪と丸を交互に置くマス目（列, 行）
const CIRCLE_GRID: Vector2i = Vector2i(6, 3)
## マスの端から空ける割合
const CIRCLE_CELL_PADDING: float = 0.18
const CIRCLE_MARGIN_Y: float = 40.0
const CIRCLE_MINT_INTERVAL: int = 3
const RING_RADIUS: Vector2 = Vector2(14.0, 28.0)
const RING_THICKNESS: Vector2 = Vector2(4.0, 6.0)
const RING_STRENGTH: Vector2 = Vector2(0.18, 0.38)
const RING_POINT_COUNT: int = 48
const DOT_RADIUS: Vector2 = Vector2(6.0, 11.0)
const DOT_STRENGTH: Vector2 = Vector2(0.24, 0.50)

const LINE_COUNT: int = 14
const LINE_MARGIN_Y: float = 48.0
const LINE_JITTER_Y: float = 14.0
## 隣の段の線と横にずらす距離と、そこに足すばらつき
const LINE_STAGGER_X: float = 247.0
const LINE_JITTER_X: float = 120.0
const LINE_LENGTH: Vector2 = Vector2(68.0, 196.0)
const LINE_THICKNESS: Vector2 = Vector2(6.0, 10.0)
const LINE_STRENGTH: Vector2 = Vector2(0.22, 0.48)
const LINE_TIP_RADIUS: Vector2 = Vector2(6.0, 8.0)
## この本数ごとに、線の先へ丸を添える
const LINE_TIP_INTERVAL: int = 3
const LINE_MINT_INTERVAL: int = 4
## 最高速での線の長さの倍率と、色を強める量
const LINE_FAST_STRETCH: float = 1.8
const LINE_FAST_STRENGTH: float = 0.2

const EQUALIZER_COLOR: Color = Color(0.33, 0.78, 0.72)
const EQUALIZER_BAR_COUNT: int = 20
## 積み上げるブロック（最大まで積んでもコンベアーの下に収まる）
const EQUALIZER_BLOCK_SIZE: Vector2 = Vector2(52.0, 13.0)
const EQUALIZER_BLOCK_STEP: float = 19.0
const EQUALIZER_BLOCK_RADIUS: int = 5
const EQUALIZER_MAX_BLOCKS: int = 8
## 拍の終わりに残る高さの割合
const EQUALIZER_REST_RATIO: float = 0.3
## バーごと・拍ごとに高さを変える角度
const EQUALIZER_BAR_PHASE: float = 1.9
const EQUALIZER_BEAT_PHASE: float = 2.4

var _motifs: Array[Motif] = []
var _equalizer_style: StyleBoxFlat
var _beat_pos: float = 0.0
## 背景を流した量（ベルトの移動量に、フィーバー中の速さを掛けて足したもの）
var _travel_px: float = 0.0
var _heat_ratio: float = 0.0
var _is_fever: bool = false
var _fever_blend: float = 0.0


func _ready() -> void:
	_equalizer_style = UiParts.make_flat_style(EQUALIZER_COLOR, EQUALIZER_BLOCK_RADIUS)
	var rng := RandomNumberGenerator.new()
	rng.seed = LAYOUT_SEED
	# 奥の輪と丸を先に追加し、手前の線を上に重ねる
	_add_circles(rng)
	_add_lines(rng)


func _process(delta: float) -> void:
	var target: float = 1.0 if _is_fever else 0.0
	if not is_equal_approx(_fever_blend, target):
		_fever_blend = move_toward(_fever_blend, target, delta * FEVER_BLEND_SPEED)
		queue_redraw()


func set_fever(fever: bool) -> void:
	_is_fever = fever


## ベルトの拍位置に合わせて背景を流す
func sync_belt(belt_beat_pos: float, beat_spacing_px: float, heat_ratio: float) -> void:
	# やり直しで拍位置が 0 に戻っても、背景は逆に流さない
	var belt_px: float = maxf(0.0, belt_beat_pos - _beat_pos) * beat_spacing_px
	_travel_px += belt_px * lerpf(1.0, FEVER_SPEED_SCALE, _fever_blend)
	_beat_pos = belt_beat_pos
	_heat_ratio = heat_ratio
	queue_redraw()


## 偏らないよう、画面をマス目に分けて 1 マスに 1 つずつ輪か丸を置く
func _add_circles(rng: RandomNumberGenerator) -> void:
	var padding := Vector2(CIRCLE_CELL_PADDING, 1.0 - CIRCLE_CELL_PADDING)
	var cell := Vector2(_get_wrap_width(), VIEW_SIZE.y - CIRCLE_MARGIN_Y * 2.0) / Vector2(CIRCLE_GRID)
	for row: int in CIRCLE_GRID.y:
		for column: int in CIRCLE_GRID.x:
			var index: int = row * CIRCLE_GRID.x + column
			var is_ring: bool = index % 2 == 0
			var cell_pos := Vector2(float(column) + _pick(rng, padding), float(row) + _pick(rng, padding))
			var motif := Motif.new()
			motif.kind = MotifKind.RING if is_ring else MotifKind.DOT
			motif.base_position = Vector2(0.0, CIRCLE_MARGIN_Y) + cell_pos * cell
			motif.radius = _pick(rng, RING_RADIUS if is_ring else DOT_RADIUS)
			motif.thickness = _pick(rng, RING_THICKNESS)
			motif.strength = _pick(rng, RING_STRENGTH if is_ring else DOT_STRENGTH)
			motif.is_mint = index % CIRCLE_MINT_INTERVAL == 0
			_motifs.append(motif)


## 上から等間隔の段に 1 本ずつ、横にずらしながら線を置く
func _add_lines(rng: RandomNumberGenerator) -> void:
	for i: int in LINE_COUNT:
		var row_y: float = lerpf(LINE_MARGIN_Y, VIEW_SIZE.y - LINE_MARGIN_Y, (float(i) + 0.5) / float(LINE_COUNT))
		var motif := Motif.new()
		motif.kind = MotifKind.LINE
		motif.base_position = Vector2(
			float(i) * LINE_STAGGER_X + rng.randf_range(0.0, LINE_JITTER_X),
			row_y + rng.randf_range(-LINE_JITTER_Y, LINE_JITTER_Y)
		)
		motif.length = _pick(rng, LINE_LENGTH)
		motif.thickness = _pick(rng, LINE_THICKNESS)
		motif.strength = _pick(rng, LINE_STRENGTH)
		motif.radius = _pick(rng, LINE_TIP_RADIUS) if i % LINE_TIP_INTERVAL == 0 else 0.0
		motif.is_mint = i % LINE_MINT_INTERVAL == 1
		_motifs.append(motif)


## （最小, 最大）の範囲から選ぶ
func _pick(rng: RandomNumberGenerator, value_range: Vector2) -> float:
	return rng.randf_range(value_range.x, value_range.y)


func _get_wrap_width() -> float:
	return VIEW_SIZE.x + WRAP_MARGIN * 2.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE).grow(BLEED), BASE_COLOR)
	for i: int in WAVE_TOPS.size():
		_draw_wave(i)
	if _fever_blend > 0.0:
		_draw_equalizer()
	for motif: Motif in _motifs:
		_draw_motif(motif)


func _draw_wave(index: int) -> void:
	var bottom: float = VIEW_SIZE.y + BLEED
	var right: float = VIEW_SIZE.x + BLEED
	var phase: float = float(index) * WAVE_PHASE_STEP
	var offset_x: float = fposmod(_travel_px * WAVE_PARALLAX, WAVE_LENGTH)
	var points := PackedVector2Array()
	var x: float = -BLEED
	while x <= right:
		var angle: float = (x - offset_x) / WAVE_LENGTH * TAU + phase
		points.append(Vector2(x, WAVE_TOPS[index] + sin(angle) * WAVE_AMPLITUDE))
		x += WAVE_STEP
	draw_polyline(points, WAVE_COLORS[index], WAVE_EDGE_WIDTH, true)
	points.append(Vector2(right, bottom))
	points.append(Vector2(-BLEED, bottom))
	draw_colored_polygon(points, WAVE_COLORS[index])


## 拍の頭で積み上がり、次の拍までに減るブロック
func _draw_equalizer() -> void:
	var bar_step: float = VIEW_SIZE.x / float(EQUALIZER_BAR_COUNT)
	var beat_phase: float = floorf(_beat_pos) * EQUALIZER_BEAT_PHASE
	var beat_ratio: float = lerpf(EQUALIZER_REST_RATIO, 1.0, _get_beat_pulse())
	for bar: int in EQUALIZER_BAR_COUNT:
		var level: float = 0.5 + 0.5 * sin(float(bar) * EQUALIZER_BAR_PHASE + beat_phase)
		var block_count: int = ceili(level * beat_ratio * _fever_blend * float(EQUALIZER_MAX_BLOCKS))
		var block_x: float = (float(bar) + 0.5) * bar_step - EQUALIZER_BLOCK_SIZE.x * 0.5
		for block: int in block_count:
			var block_y: float = VIEW_SIZE.y - float(block + 1) * EQUALIZER_BLOCK_STEP
			draw_style_box(_equalizer_style, Rect2(Vector2(block_x, block_y), EQUALIZER_BLOCK_SIZE))


func _draw_motif(motif: Motif) -> void:
	var x: float = fposmod(motif.base_position.x + _travel_px * PARALLAX[motif.kind], _get_wrap_width()) - WRAP_MARGIN
	var hop: float = sin(fposmod(_beat_pos, 1.0) * PI) * HOP_HEIGHT[motif.kind] * _fever_blend
	var center := Vector2(x, motif.base_position.y - hop)
	var radius: float = motif.radius * (1.0 + _get_beat_pulse() * BEAT_PULSE_SCALE)
	var strength: float = motif.strength
	if motif.kind == MotifKind.LINE:
		strength += LINE_FAST_STRENGTH * _heat_ratio
	var color: Color = BASE_COLOR.lerp(MOTIF_MINT if motif.is_mint else MOTIF_WHITE, strength)
	match motif.kind:
		MotifKind.RING:
			draw_arc(center, radius, 0.0, TAU, RING_POINT_COUNT, color, motif.thickness, true)
		MotifKind.DOT:
			draw_circle(center, radius, color, true, -1.0, true)
		MotifKind.LINE:
			var half := Vector2(motif.length * lerpf(1.0, LINE_FAST_STRETCH, _heat_ratio) * 0.5, 0.0)
			draw_line(center - half, center + half, color, motif.thickness, true)
			for line_end: Vector2 in [center - half, center + half]:
				draw_circle(line_end, motif.thickness * 0.5, color, true, -1.0, true)
			if motif.radius > 0.0:
				# 太い線とくっつかないよう、線の端の丸みの分も離す
				var tip_offset: float = motif.thickness * 0.5 + motif.radius * 2.0
				draw_circle(center + half + Vector2(tip_offset, 0.0), radius, color, true, -1.0, true)


## 拍の頭で 1.0 になり、次の拍までに 0.0 へ下がる値
func _get_beat_pulse() -> float:
	var remaining: float = 1.0 - fposmod(_beat_pos, 1.0)
	return remaining * remaining
