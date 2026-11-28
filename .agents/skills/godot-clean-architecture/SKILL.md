---
name: godot-clean-architecture
description: >-
  Enforces clean, maintainable Godot 4 (GDScript) architecture during prototyping,
  feature implementation, and refactoring in this project. Use this skill whenever
  creating or modifying Godot scenes (.tscn), resources (.tres), or GDScript (.gd)
  files, or when designing gameplay systems, UI, and project structure.
---

# Godot Clean Architecture Skill

Godot 4（GDScript 2.0）プロジェクトにおいて、疎結合・保守性・差し替えやすさを担保するための設計および実装ガイドラインです。プロトタイピング段階であっても「後で捨てやすい・本番アセットへ差し替えやすい最小限のクリーン設計」を維持し、過剰な抽象化（YAGNI）とスパゲッティコードの両方を防ぎます。

プロジェクト固有の仕様・パラメータ・責務マップは [AGENTS.md](../../../AGENTS.md) を参照してください。

## Core Principles (設計の鉄則)

1. **Call Down, Signal Up（下へは呼び出し、上へはシグナル）**
   - 親ノードは子ノードのメソッドを直接呼んでよい。
   - 子ノードは親ノードや兄弟ノードに直接依存しない（`get_parent().do_something()` や `../../` パス参照を禁止）。イベント通知には必ず `signal` を使う。
2. **Single Responsibility & Composition（単一責務とコンポジション）**
   - 1つのスクリプトに複数の責務を詰め込まず、機能単位（システム・エンティティ・エフェクト・UI）で分割する。
   - 深い継承ツリーを避け、浅い階層と明確な公開インターフェースで差し替え可能にする。
3. **Self-Contained Scenes（シーンの自己完結性）**
   - すべての `.tscn` は単体で実行（`F6`）しても `null` クラッシュしないように設計する。
   - 外部への依存は `@export` で注入し、シーン内部のノード参照には Scene Unique Name（`%NodeName`）または `@export` を使用する。
4. **Data-Driven Design with `Resource`（データとロジックの分離）**
   - 速度・BPM・判定幅・スコアなどの調整パラメータはカスタム `Resource`（`GameConfig` 等、`class_name` 付き `.tres`）として分離する。スクリプト内にマジックナンバーをハードコードしない。
   - ランタイムで `.tres` のプロパティを直接書き換えない（必要なら `.duplicate()` か別変数を使う）。
5. **Strict Static Typing（厳格な静的型付け）**
   - すべての変数・引数・戻り値（`-> void` 含む）・配列に型を明記する（例：`var items: Array[Chick] = []`, `func setup(profile: ChickProfile) -> void:`）。
   - 型推論 `:=` は右辺から型が一意に定まる場合のみ使用する。
6. **Minimal Autoloads（Autoloadの最小化）**
   - ローカルな親子通信で済むものを安易に Autoload / EventBus 化しない。シーン内の連携はルートオーケストレーター（`Main`）のメソッド呼び出しと `signal` で完結させる。

## Implementation Workflow (実装時の手順)

### 1. 実装前の設計チェック
コードやシーンを書く前に、以下を簡潔に整理する：
- **責務の境界**: 新しく作るシーン／スクリプトが持つ単一の責務は何か？
- **通信方向**: どのノードが誰を呼び出し、どのシグナルを発火するか？
- **データ定義**: パラメータを `Resource`（`GameConfig` 等）や `@export` に切り出すべきか？
- **既存構成との整合**: 既存の Feature-Based ディレクトリ構成（`data/`, `entities/`, `systems/`, `effects/`, `ui/`, `main/`）と命名規則に沿っているか？

詳細なパターンが必要な場合は、作業内容に応じて以下のリファレンスを参照する：
- シーン構成・ノード間通信・`.tscn` 編集の注意点 → [scene-and-node-design.md](./references/scene-and-node-design.md)
- GDScript設計・型安全・`Resource`・状態管理 → [gdscript-architecture.md](./references/gdscript-architecture.md)
- ディレクトリ構成・命名規則・プロトタイピングと本実装のバランス → [project-structure.md](./references/project-structure.md)

### 2. 実装時の禁止事項（Anti-Patterns）
- `get_parent()` や `get_node("../../SomeNode")` のような相対パスでの親・兄弟への直接アクセス
- 1つのスクリプトに複数責務（入力・進行・判定・UI更新・音声再生など）を混在させる God Script
- 型注釈のない変数・関数、および未チェックの `null` アクセス
- `_process` / `_physics_process` 内での毎フレームのノード検索（`get_node`, `find_child`）や不要なリソースロード（`load()`）
- テキスト編集による `.tscn` / `.tres` の無根拠な書き換え（`ext_resource` IDの不整合や `uid://` の捏造）

### 3. 変更後の検証（Validation）
実装完了後、以下を確認する：
1. **静的チェック（Godot CLI）**: 利用可能な場合、クラス登録とヘッドレス起動で構文・型エラーがないか確認する。
   ```powershell
   godot --headless --path . --import
   godot --headless --path . --quit-after 15
   ```
2. **依存関係チェック**: 新規・変更スクリプトに `get_parent()` や `../` による密結合が紛れ込んでいないか確認する（0件であること）。
   ```powershell
   Select-String -Path ".\**\*.gd" -Pattern "get_parent|\.\./"
   ```
3. **シーン整合性チェック**: `.tscn` / `.tres` を直接編集した場合、`ext_resource` / `sub_resource` のID参照と `type`、および `uid://` の整合性を確認する。
4. **プロトタイプ境界の明示**: 仮実装（プレースホルダー素材、暫定パラメータ、簡易ロジック）を残した場合は、コード内の `# TODO:` と完了報告で明確に伝える。
