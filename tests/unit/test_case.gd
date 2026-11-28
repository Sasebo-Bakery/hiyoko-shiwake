extends RefCounted
## コンポーネント単体テスト用の最小基底クラス

var failures: Array[String] = []


func run() -> Array[String]:
	failures.clear()
	_execute()
	return failures


func _execute() -> void:
	pass


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
