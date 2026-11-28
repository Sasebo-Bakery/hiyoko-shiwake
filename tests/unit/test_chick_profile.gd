extends "res://tests/unit/test_case.gd"


func _execute() -> void:
	var p := ChickProfile.new()
	expect(p.get_hidden_trait_count() == 0, "Default profile should have 0 hidden traits")
	expect(p.is_fair(), "Profile with 0 accessories must be fair")
	expect(p.has_visible_head() and p.has_visible_tail() and p.has_visible_wing(), "All traits should be visible initially")

	p.head_accessory = ChickProfile.HeadAccessory.MINI_CROWN
	expect(p.get_hidden_trait_count() == 1, "Hidden trait count should be 1")
	expect(not p.has_visible_head(), "Head should be marked hidden when wearing head accessory")
	expect(p.is_fair(), "Profile with 1 accessory must be fair")

	p.tail_accessory = ChickProfile.TailAccessory.FRILL_PANTS
	expect(p.get_hidden_trait_count() == 2, "Hidden trait count should be 2")
	expect(not p.has_visible_tail(), "Tail should be marked hidden when wearing tail accessory")
	expect(p.is_fair(), "Profile with 2 accessories must be fair")

	p.wing_accessory = ChickProfile.WingAccessory.FRILL_CAPE
	expect(p.get_hidden_trait_count() == 3, "Hidden trait count should be 3")
	expect(not p.has_visible_wing(), "Wing should be marked hidden when wearing wing accessory")
	expect(not p.is_fair(), "Profile with 3 hidden traits must NOT be fair")
