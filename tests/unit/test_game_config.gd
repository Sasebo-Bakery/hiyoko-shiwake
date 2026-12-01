extends "res://tests/unit/test_case.gd"

const CONFIG_PATH := "res://data/default_game_config.tres"


func _execute() -> void:
	var res: Resource = ResourceLoader.load(CONFIG_PATH)
	expect(res != null, "Failed to load resource: %s" % CONFIG_PATH)
	var cfg := res as GameConfig
	expect(cfg != null, "Resource is not GameConfig: %s" % CONFIG_PATH)
	if cfg == null:
		return

	expect(cfg.game_duration_sec > 0.0, "game_duration_sec must be > 0")
	expect(cfg.min_run_bpm > 0.0, "min_run_bpm must be > 0")
	expect(cfg.accel_bpm_per_sec > 0.0, "accel must be > 0")
	expect(cfg.miss_bpm_penalty >= 0.0, "miss penalty must be >= 0")
	expect(cfg.get_theoretical_max_bpm() > cfg.min_run_bpm, "theoretical max bpm must be > min_run_bpm")
	var thresholds: Array[int] = cfg.get_rank_thresholds()
	for i: int in range(1, thresholds.size()):
		expect(thresholds[i - 1] > thresholds[i], "rank thresholds must be strictly descending")
	expect(cfg.get_rank_index(thresholds[0]) == 0, "score at SSS threshold must be rank SSS")
	expect(cfg.get_rank_index(thresholds[-1] - 1) == thresholds.size(), "score below B threshold must be rank C")
	expect(cfg.judge_half_width > 0.0, "judge_half_width must be > 0")
	expect(cfg.perfect_half_width <= cfg.judge_half_width, "perfect_half_width must be <= judge_half_width")
