# Scene & Node Design Reference

Godot 4 におけるクリーンなシーン構成・ノード間通信・`.tscn` 編集のガイドラインです。

## 1. Call Down, Signal Up パターン

親と子の通信は一方向に保ちます。

```gdscript
# 良い例: 子ノード（UI やシステム）はシグナルで通知するのみ
signal start_requested(config: GameConfig)

func _on_start_button_pressed() -> void:
	start_requested.emit(_selected_config)
```

```gdscript
# 良い例: 親ノード（Main オーケストレーター）が子を接続・制御する
@onready var _overlay: OverlayScreens = %OverlayScreens
@onready var _hud: GameHud = %GameHud

func _ready() -> void:
	_overlay.start_requested.connect(_on_start_requested)

func _on_start_requested(config: GameConfig) -> void:
	_hud.reset_display()
```

### 兄弟ノード間の連携
- 兄弟ノード同士は直接参照しない。
- **親ノード（オーケストレーター）** が一方のシグナルを受け取り、もう一方のメソッドを呼び出すか、親から `@export` で必要な参照を注入する。

## 2. 安全なノード参照

ノードの階層変更に強い参照方法を優先する。

| 優先度 | 方法 | 用途 |
| :--- | :--- | :--- |
| 1 | `@export var config: GameConfig` | 外部リソースやコンポーネント間の依存注入 |
| 2 | `@onready var _hud: GameHud = %GameHud` | 同一シーン内の固定パーツ（Scene Unique Name を設定） |
| 3 | `@onready var _label: Label = $Label` | 直下の子ノード（階層が浅く変わらない場合のみ） |
| 禁止 | `get_parent()` / `get_node("../../...")` | 階層変更で即座に壊れるため使用しない |

## 3. UI とゲームロジックの分離

- ゲームロジックやシステムは UI ノードの存在を知らない。
- UI（`GameHud`, `OverlayScreens` 等）にスコア計算や判定ロジックを書かず、親から更新メソッドを呼んで表示だけを更新する。
- UI からのユーザー操作（ボタン押下など）は `signal` で親へ通知し、ロジック側で処理する。

## 4. `.tscn` / `.tres` ファイルを直接編集する際の注意点

テキストとして `.tscn` や `.tres` を生成・編集する場合は、破損を防ぐため以下を厳守する：
- **最小限の手編集**: 複雑なシーンツリーやアニメーションを手書きせず、コード側で `@export` や `instantiate()` を使って組み立てられる部分は GDScript で制御する。
- **IDの整合性**: `[ext_resource]` や `[sub_resource]` を追加・削除したら、参照側の `ExtResource("id")` / `SubResource("id")` および `load_steps` と整合させる。
- **新規ファイル作成時**: Godot エディタが自動採番する `uid://` を捏造しない（省略すれば Godot 4 がインポート時に自動で割り当てる）。既存の `uid://` はむやみに書き換えない。
- **Git 追跡**: `*.uid` および `*.import` ファイルは削除・`.gitignore` せず、チーム間で共有する。
