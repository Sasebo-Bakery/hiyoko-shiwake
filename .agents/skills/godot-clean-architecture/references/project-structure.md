# Project Structure & Prototyping Guidelines Reference

本プロジェクトのディレクトリ構成、命名規則、およびプロトタイピングとクリーン設計の両立方針です。

## 1. Feature-Based（機能ベース）ディレクトリ構成

ファイル種別（`scripts/`, `scenes/`）で分断せず、機能・責務単位（Co-location）で関連ファイルをまとめる構成を採用しています。

```text
res://
├── assets/          # 共有アセット（フォント、テーマ等）
├── data/            # Resource定義 (.gd) とプリセット (.tres)
├── docs/            # 仕様書・設計ドキュメント
├── effects/         # 視覚エフェクトレイヤー
├── entities/        # 個別エンティティ（シーン・スクリプト・専用描画）
├── main/            # ルートオーケストレーター (main.tscn / main.gd)
├── systems/         # ゲームプレイシステム（conveyor, spawner, rhythm_audio 等）
└── ui/              # HUD、タイトル・リザルト等のオーバーレイ画面
```

※ 新機能を追加する際は、上記の既存ディレクトリ構成と責務マップ（`AGENTS.md`）に沿って配置すること。

## 2. 命名規則（Godot 公式準拠）

| 対象 | 規約 | 例 |
| :--- | :--- | :--- |
| フォルダ・ファイル名 | `snake_case` | `conveyor_system.gd`, `game_hud.tscn` |
| ノード名（シーンツリー） | `PascalCase` | `ConveyorSystem`, `GameHud`, `PopEffectLayer` |
| `class_name` / `enum` 名 | `PascalCase` | `class_name GameConfig`, `enum Sex` |
| 変数・関数・シグナル | `snake_case` | `belt_speed`, `pulse_beat()`, `chick_missed` |
| 定数・`enum` 値 | `CONSTANT_CASE` | `OUTLINE_COLOR`, `Sex.MALE` |
| プライベート変数・関数 | `_` プレフィックス | `_belt_beat_pos`, `_on_beat_step_reached()` |

## 3. プロトタイピングとクリーン設計のバランス

プロトタイピング時でも「後から直すコストが高い構造的負債」だけは最初から避け、逆に「今は不要な過剰設計」は省く。

### プロトタイピングでも必ず守ること（譲れないライン）
- **静的型付け**: 後から型を付けるのはコストが高く、バグの温床になるため最初から書く。
- **Call Down, Signal Up**: 親参照のスパゲッティを作らない。
- **ロジックとUIの分離**: ゲーム処理に UI ノードを直結しない。
- **差し替え可能な公開インターフェース**: 仮のベクター描画（`_draw()`）やプロシージャル音源であっても、公開メソッド・プロパティ境界を保ち、本番アセットへ無痛で差し替えられるようにする。

### プロトタイピングでは割り切ってよいこと（YAGNI）
- 状態が少ない段階でのフル StateMachine 導入（`enum` + `match` で十分）。
- 1箇所でしか使わない処理の無理な汎用コンポーネント化。
- 本番アセット導入前のコード描画やプロシージャル音声。

### リファクタリングを検討するサイン
- 同じロジックを2箇所以上にコピペしたくなった → **共通ヘルパー／コンポーネント化**
- 1つのスクリプトが肥大化し、複数の責務を持ち始めた → **責務分割**
- パラメータ調整のためにコードを何度も書き換えている → **`Resource`（`.tres`）化**
