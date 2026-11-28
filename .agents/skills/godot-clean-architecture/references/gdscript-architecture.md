# GDScript Architecture & Patterns Reference

Godot 4 (GDScript 2.0) における型安全・データ駆動・状態管理のベストプラクティスです。

## 1. GDScript コーディング規約と記述順序

Godot 公式スタイルガイドに準拠し、スクリプト内の要素は以下の順序で並べる：

1. `@tool` / `@icon` / `@static_unload`
2. `class_name`
3. `extends`
4. Docstring (`## ...`)
5. `signal`
6. `enum`
7. `const`
8. `@export` 変数
9. パブリック変数 (`var ...`)
10. プライベート変数 (`var _...`)
11. `@onready` 変数
12. 組み込み仮想メソッド (`_init`, `_enter_tree`, `_ready`, `_process`, `_physics_process`, `_draw`, `_unhandled_input`)
13. パブリックメソッド
14. プライベートメソッド (`func _...`) / シグナルハンドラ (`func _on_...`)

### 型付けと安全性
- すべての変数・引数・戻り値（`-> void` を含む）に型を明記する。
- コレクションは必ず型付き配列 `Array[Type]` や型付き辞書 `Dictionary[KeyType, ValueType]` を使用する。
- 外部から注入される `@export` ノードや `Resource` を使用する前に、`assert()` やガード節で `null` チェック（または単体実行用フォールバック）を行う。

## 2. `Resource` によるデータ駆動設計

ゲームバランスや設定値はカスタム `Resource`（`GameConfig` 等）として定義する。

```gdscript
class_name GameConfig
extends Resource

@export_group("Timing")
@export var session_duration_sec: float = 60.0
@export_range(60.0, 240.0, 1.0) var base_bpm: float = 110.0
```

### `Resource` 運用時の注意
- **共有インスタンスの罠**: `.tres` リソースはデフォルトで全インスタンス間で共有される。ランタイムで値を書き換える場合は `.duplicate()` するか、ランタイム状態は別変数に保持する。
- **インスペクタ編集**: `@export_group`, `@export_subgroup`, `@export_range` を活用し、エディタ上で調整しやすい設計にする。

## 3. 状態管理

- 状態が数個の段階では `enum` + `match` でシンプルに管理する（過剰な StateMachine クラス分割はしない）。
- 1つのスクリプトが肥大化し、状態ごとの振る舞いが複雑になった場合にのみ責務分割を検討する。

## 4. Autoload の指針

- 親子・兄弟間で解決できる通信に Autoload や `EventBus` を使わない（データフローが追いにくくなるため、ローカルな通信は `Main` 経由の `signal` とメソッド呼び出しを使う）。
- Autoload を導入するのは、シーンをまたいで永続化が必要な横断的関心事（例：セーブデータ管理 `SaveManager`）が明確に必要になった場合のみとする。

## 5. 描画・入力・パフォーマンスの基本

- ゲームプレイ入力は `_unhandled_input(event)` または入力アクション（`Input.is_action_just_pressed()` 等）で処理し、UI 入力と干渉しないようにする。
- `_draw()` 内で日本語を描画する際、`ThemeDB.fallback_font` は文字化けするため、必ずプロジェクトの日本語フォントリソース（`preload("res://assets/kawaii_font.tres")`）を使用する。
- 頻繁に参照するシーンやフォントは `preload()` で事前読み込みし、`_process()` 内での毎フレーム検索や `load()` を避ける。
- 文字列比較が頻繁な識別子（アクション名・状態名・ID）には `StringName`（`&"sort_male"`）を使用する。
