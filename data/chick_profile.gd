class_name ChickProfile
extends Resource
## 個々のひよこの性別・装飾・色味バリエーションを保持するデータ

enum Sex {
	MALE,
	FEMALE,
}

enum HeadAccessory {
	NONE,
	CAT_EARS,
	STRAWBERRY_BERET,
	MINI_CROWN,
	RIBBON_HEADBAND,
}

enum TailAccessory {
	NONE,
	FRILL_PANTS,
	POLKA_BOW,
}

enum WingAccessory {
	NONE,
	FRILL_CAPE,
	CANDY_POUCH,
}

@export var sex: Sex = Sex.MALE
@export var head_accessory: HeadAccessory = HeadAccessory.NONE
@export var tail_accessory: TailAccessory = TailAccessory.NONE
@export var wing_accessory: WingAccessory = WingAccessory.NONE
## 微妙な体色の個性（基本はかわいいひよこイエローの範囲）
@export var body_tint: Color = Color(1.0, 0.91, 0.38)
## ほっぺの色
@export var cheek_color: Color = Color(1.0, 0.56, 0.68, 0.75)


func get_hidden_trait_count() -> int:
	var count: int = 0
	if head_accessory != HeadAccessory.NONE:
		count += 1
	if tail_accessory != TailAccessory.NONE:
		count += 1
	if wing_accessory != WingAccessory.NONE:
		count += 1
	return count


func is_fair() -> bool:
	## 3つの特徴（トサカ・尻尾・羽）のうち、最低1つは必ず視認できることを保証する
	return get_hidden_trait_count() <= 2


func has_visible_head() -> bool:
	return head_accessory == HeadAccessory.NONE


func has_visible_tail() -> bool:
	return tail_accessory == TailAccessory.NONE


func has_visible_wing() -> bool:
	return wing_accessory == WingAccessory.NONE
