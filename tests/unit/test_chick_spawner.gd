extends "res://tests/unit/test_case.gd"


func _execute() -> void:
	var default_cfg := ResourceLoader.load("res://data/default_game_config.tres") as GameConfig
	var easy_cfg := ResourceLoader.load("res://data/easy_game_config.tres") as GameConfig
	expect(default_cfg != null and easy_cfg != null, "Required GameConfig presets failed to load")
	if default_cfg == null or easy_cfg == null:
		return

	var spawner := ChickSpawner.new()
	var first: ChickProfile = spawner.create_profile(0.0, default_cfg)
	var second: ChickProfile = spawner.create_profile(1.0, default_cfg)
	expect(first.sex == ChickProfile.Sex.MALE, "First spawned chick should be MALE")
	expect(second.sex == ChickProfile.Sex.FEMALE, "Second spawned chick should be FEMALE")

	# 全ウェーブ時間帯を通して、必ず1部位以上が視認可能であることを検証
	var sample_times: Array[float] = [0.0, 10.0, 20.0, 40.0, 60.0, 85.0]
	for t: float in sample_times:
		for _i: int in range(50):
			var profile: ChickProfile = spawner.create_profile(t, default_cfg)
			expect(profile.is_fair(), "Spawned chick at %.1fs violated fairness (hidden=%d)" % [t, profile.get_hidden_trait_count()])

	# reset() 後も初回オス・2回目メスになり、かんたんモードでは装飾が付かないことを検証
	spawner.reset()
	var easy_first: ChickProfile = spawner.create_profile(80.0, easy_cfg)
	var easy_second: ChickProfile = spawner.create_profile(80.0, easy_cfg)
	expect(easy_first.sex == ChickProfile.Sex.MALE, "After reset(), first chick should be MALE")
	expect(easy_second.sex == ChickProfile.Sex.FEMALE, "After reset(), second chick should be FEMALE")
	expect(easy_first.get_hidden_trait_count() == 0, "Easy mode chick must have 0 accessories")
	for _i: int in range(48):
		var easy_profile: ChickProfile = spawner.create_profile(80.0, easy_cfg)
		expect(easy_profile.get_hidden_trait_count() == 0, "Easy mode chick must have 0 accessories")
