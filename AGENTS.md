# AGENTS.md — 開発・AIエージェント向けガイドライン

このドキュメントは、`hiyoko-shiwake`（Peep Peep Shift）の共同開発者および AI コーディングエージェントが、設計意図とアーキテクチャを壊さずに仕様追加・調整・実装を行うためのルールブックです。

詳細仕様は [`docs/game_design.md`](./docs/game_design.md) を参照してください。

---

## 1. プロジェクト概要と「絶対に守る体験の核」

- **ジャンル**: ベルトコンベアー × リズム同期 × 2 種類のひよこの仕分けスコアアタック
- **体験の灯台（コンセプト）**:
  1. **加速のリスク＆リターン**: `→/D` 長押しでコンベアーと BGM が加速（上限なし）して高得点＆爽快感が増すが判断がシビアになる。離すと速度を維持し、減速はミス時のみ。押しっぱなしでは捌けない速さになるため、離すタイミングと再加速が戦略になる。
  2. **ビート完全同期とゴキゲンな鳴き声**: コンベアー進行がそのまま音楽の拍を刻み、正確な仕分け鳴き声が BGM の調に溶け込みながらコンボで駆け上がる気持ちよさ。
  3. **かわいさ × 公平な視覚パズル**: 3 部位の特徴（頭・尻尾・羽）のうち装飾で隠れるのは最大 2 部位までとし、**常に最低 1 部位は視認可能（`ChickProfile.is_fair() == true`）** を厳守する。
  4. **視認性・手応え・即リトライ**: 背景に埋もれない濃い縁取り（`OUTLINE_COLOR`）、色だけでなくシルエット差による判別性、1 フレーム反応・微ヒットストップ・短いリトライ導線。

---

## 2. 技術スタック・環境情報

- **Godot Version**: `4.7.x`（`GL Compatibility`）
- **解像度・ストレッチ**: `1280 x 720` / `window/stretch/mode="canvas_items"` / `aspect="keep"`
- **言語**: GDScript 2.0（厳格な静的型付け必須）
- **メインシーン**: `res://main/main.tscn`
- **配布形態**: itch.io 向け Web ビルド（`export_presets.cfg` の `Web` プリセット）。音声同期を変更したら Web ビルドでも確認する。
- **入力アクション**（`project.godot` 定義済み）:
  - `belt_advance`: `Right`, `D`
  - `sort_male`: `Up`, `W`
  - `sort_female`: `Down`, `S`
  - `confirm`: `Enter`, テンキー `Enter`, `Space`（開始・リトライ。`Esc` はブラウザのフルスクリーン解除と重なるため割り当てない）
  - `restart`: `R`（カウントダウン中・プレイ中だけ、カウントダウンからやり直す）
- **画面の文字**: 英語と記号だけを使い、日本語は表示しない。2 種類のひよこに名前や記号は付けない。仕分けと加速の操作キーは `KeyArrow` の矢印（濃い縁取り付き・キー型の外枠なし）だけで表す（HUD の加速中だけは `AccelChevrons` に替える）。仕分け結果は文字を出さず、音・エフェクト・ひよこの動きで伝える。
- **フォント**: 同梱フォント（`assets/fonts/`）だけを使う。`SystemFont` は Web で使えないため使わない。Label の作成でも `_draw()` でも、`UiParts` の役割別の定数（`TEXT_FONT` / `POP_FONT` / `NUMBER_FONT` / `COLOR_FONT` / `SYMBOL_FONT`）を指定する。割り当ては `docs/game_design.md` を参照。
  - 同梱フォントを使うテーマをプロジェクト設定の `theme/custom` に設定しない（フォントのインポートより先に読み込まれ、CI の初回インポートが失敗する）。
  - ファイル名に `-subset` が付くフォントには、使う文字だけが入っている（M PLUS・Honk は ASCII、Dela Gothic One は `←↑→↓♂♀`）。ほかの文字を使うときは、元のフォントからサブセットを作り直す。文字の不足に PC でも気づけるよう、フォントのインポート設定は `allow_system_fallback=false` にする。
  - **ライセンス**: Rammetto One は予約フォント名（RFN）があるため、サブセット化や形式変換などの改変をしない。Luckiest Guy も無改変で使う。上下位置の調整は `FontVariation` で行う。フォントを追加・変更・改変したら `assets/fonts/FONT_LICENSES.txt` も更新する（著作権・商標表示は配布元の原文どおり、`Source` はコミットを固定した URL、`Modifications` は改変内容、ライセンスは全文を書く）。フォント内の著作権・商標・ライセンス情報は、改変時も削除しない。このファイルは、書き出し時に `addons/font_license_export/` が出力先へコピーする。コピーに失敗しても Godot は正常終了するため、書き出しは README の確認付きコマンドで行う。

---

## 3. アーキテクチャと責務マップ

Feature-Based 構成を採用しています。責務をまたぐ実装を混ぜないでください。

| パス | クラス | 単一責務 |
| --- | --- | --- |
| `data/game_config.gd` | `GameConfig` | 速度・BPM・時間・判定幅・スコア・ランク・ウェーブ等の調整パラメータ `Resource` と、そこから決まる値（1 匹の得点・ランク等）の計算 |
| `data/default_game_config.tres` | — | ゲームで使う設定値 |
| `data/chick_profile.gd` | `ChickProfile` | ひよこ 1 体の種類・装飾・色味と公平性チェック (`is_fair()`) |
| `entities/chick/chick.gd` | `Chick` | ひよこ 1 体の状態・kawaii ベクター描画・ビート揺れ・飛行演出 |
| `systems/spawner/chick_spawner.gd` | `ChickSpawner` | 経過時間と `GameConfig` に応じた公平な `ChickProfile` 生成 |
| `systems/conveyor/conveyor_system.gd` | `ConveyorSystem` | ベルト加減速、ビート座標 (`_belt_beat_pos`)、ひよこ隊列、判定枠・上下シュート描画 |
| `systems/rhythm_audio/synth_sound_bank.gd` | `SynthSoundBank` | ミス効果音のプロシージャル `AudioStreamWAV` 生成（後で実音源へ差し替え前提） |
| `systems/rhythm_audio/rhythm_audio_system.gd` | `RhythmAudioSystem` | ベルト拍に同期した BGM ループ再生（タイムストレッチ・フィーバーレイヤー重ね）、コンボ段階別の鳴き声再生、全体の音量設定 |
| `systems/save/best_score_store.gd` | `BestScoreStore` | 最高スコアの読み書き（`user://best_score.cfg`）。失敗してもゲームの進行を妨げない |
| `assets/audio/hiyoko_shiwake_bgm.ogg` | — | 通常 BGM 音源（Ogg Vorbis、98 BPM・カノン進行 8 小節ちょうどに切り詰め、インポート設定 `loop=true`） |
| `assets/audio/hiyoko_shiwake_bgm_fever.ogg` | — | フィーバー中に重ねるドラム＋バックシンセのレイヤー（テンポ・長さ・頭出しは通常 BGM と同一） |
| `assets/audio/chirps/{male,female}_N.wav` | — | 仕分け時の鳴き声（`male` は上、`female` は下へ仕分けるひよこ。コンボ段階 N ごとの音程） |
| `default_bus_layout.tres` | — | オーディオバス構成。`BGM` バスの `AudioEffectPitchShift` で速度変更による音程変化を打ち消す |
| `effects/pop_effect_layer.gd` | `PopEffectLayer` | ヒットリング・星紙吹雪の描画（ヒットストップ中も動く） |
| `effects/stage_background.gd` | `StageBackground` | 背景の描画（波形の地、ベルトの拍に合わせて 3 層で流れる模様、フィーバー中のイコライザーと跳ねる動き） |
| `ui/game_hud.gd` | `GameHud` | プレイ中 HUD（2 種類のひよこの見本と仕分けキー、加速表示、タイマー、スコア、コンボ、BPM ゲージ、音量バー） |
| `ui/ui_parts.gd` | `UiParts` | HUD・ダイアログで共用する色・役割別のフォントと、小さな部品（ラベル・文字の縁取り・縦並び・中央揃えの横並び・単色の角丸）の作成関数 |
| `ui/key_arrow.gd` | `KeyArrow` | 仕分け・加速キーを表す矢印（HUD・開始ダイアログで共用） |
| `ui/sort_sample.gd` | `SortSample` | 見本ひよこの右に仕分けキーの矢印を並べた見本。種類ごとのキーと色もここで決める（HUD の凡例・開始ダイアログで共用） |
| `ui/accel_chevrons.gd` | `AccelChevrons` | 加速中に、ベルトの拍に合わせて流れる `＞` の描画（HUD で使用） |
| `ui/grayscale.gdshader` | — | 色付きフォントをグレーにするシェーダー（加速していないときの `Speed Up` で使用） |
| `ui/modal_dialog.gd` | `ModalDialog` | 開始・リザルト共用のダイアログ（暗幕・白いカード・見出し・決定ボタン・開閉のフェード）。表示中は背後の HUD へのマウス入力を遮る |
| `ui/overlay_screens.gd` | `OverlayScreens` | 開始ダイアログとリザルトの中身（2 種類のひよこの見本と操作／ランク・スコア・最高スコア・成績・即リトライ）、カウントダウン、画面の切り替え |
| `addons/font_license_export/` | — | 書き出し時に `assets/fonts/FONT_LICENSES.txt` を出力先へコピーするエディタプラグイン（ゲームには含めない） |
| `main/main.gd` | `Main` | ルート調停（セッション状態、拍に合わせたカウントダウンの進行、スコア集計、最高スコアの更新、コンボ/フィーバー管理、ヒットストップ、画面振動） |

### ノード間通信（Call Down, Signal Up）

```text
Main (Orchestrator)
 ├── calls down ──▶ StageBackground
 ├── calls down ──▶ ConveyorSystem ──signals──▶ chick_missed / speed_updated
 ├── calls down ──▶ RhythmAudioSystem
 ├── calls down ──▶ PopEffectLayer
 ├── calls down ──▶ GameHud        ──signals──▶ volume_changed
 └── calls down ──▶ OverlayScreens ──signals──▶ start_requested
```

---

## 4. コーディング・設計ルール（厳守事項）

1. **Call Down, Signal Up**:
   - 子ノードから `get_parent()` や `get_node("../../...")` で親・兄弟を参照することを禁止する。
   - 子から親への通知は必ず `signal`、同一シーン内参照は Scene Unique Name（`%NodeName`）または `@export` を使う。
2. **厳格な静的型付け**:
   - すべての変数・引数・戻り値（`-> void` 含む）・配列（`Array[Chick]` 等）に明示的な型を記述する。
   - 型推論 `:=` は右辺から型が一意に定まる場合のみ使う。
3. **自己完結シーン（Self-Contained Scenes）**:
   - すべての `.tscn` は単体実行（`F6`）しても `null` クラッシュしないよう、未注入の `@export` に対するフォールバックまたはガード節を持つ。
4. **データ駆動設計（マジックナンバー禁止）**:
   - ゲームバランスに関わる数値はスクリプトへ直書きせず、`GameConfig`（`.tres`）へ `@export` 追加して調整可能にする。
   - ランタイムで `.tres` のプロパティを書き換えない（必要なら `.duplicate()` か別変数を使う）。
5. **UI とロジックの分離**:
   - `GameHud` / `OverlayScreens` にスコア計算や判定ロジックを書かない。得点・ランクは `GameConfig` の関数で求め、`Main` が結果を渡す。
6. **Autoload 最小化**:
   - 現在 Autoload は未使用。ローカルな親子通信で済むものを安易に Autoload / EventBus 化しない。
7. **`.tscn` / `.tres` と Git の扱い**:
   - 新規 `.tscn` / `.tres` をテキスト作成する際、`uid://` を捏造しない（省略すれば Godot インポート時に自動採番される）。
   - `*.uid` および `*.import` ファイルは削除・`.gitignore` せず、Git で追跡する。
   - 複雑なアニメーションや動的レイアウトを `.tscn` に手書きせず、コードまたはエディタで安全に構築する。
8. **ゲーム手触り（桜井流原則）**:
   - **正解時のヒットストップで拍の時計を止めない**: BGM はベルトの拍座標で鳴るため、ベルトを止めると拍がずれてリズム入力が崩れる。正解時は `Chick.hold_pose()` で仕分けたひよこだけを止める。
   - **ヒットストップ中はエフェクトを止めない**: ミス時に `Main._process` で `_conveyor.set_process(false)` しても `PopEffectLayer` と `Chick` 演出は動き続ける設計を維持する。
   - **ノーリアクション禁止**: 空振り入力やボタン押下にも小さくても必ず音・視覚反応を返す。
   - **判定は見た目よりやや広め**: ストレスを避けるため、判定枠の許容範囲にわずかな余白を持たせている。

---

## 5. 機能追加・変更のレシピ

### A. ゲームパラメータを調整／追加したいとき
1. 新パラメータが必要なら `data/game_config.gd` に `@export` を追加する。
2. `data/default_game_config.tres` に値を反映する。
3. `docs/game_design.md` のパラメータ表も同期更新する。

### B. ひよこの新しい装飾・特徴を追加したいとき
1. `data/chick_profile.gd` の該当 `enum`（`HeadAccessory` / `TailAccessory` / `WingAccessory`）に値を追加する。
2. `entities/chick/chick.gd` の `_draw_*_accessory()` に描画を追加する（必ず対象の特徴部位を視覚的に覆い隠し、`OUTLINE_COLOR` の縁取りを付ける）。
3. `systems/spawner/chick_spawner.gd` の抽選リストに追加する。
4. `ChickProfile.is_fair()` が常に `true`（隠れる部位は最大 2 箇所）であることを維持する。

### C. プロシージャル音源・ベクター描画を本番アセットへ差し替えたいとき
- **BGM**: `RhythmAudioSystem.bgm_stream`（フィーバーレイヤーは `bgm_fever_layer_stream`）/ `bgm_source_bpm` を差し替える。2 本は `AudioStreamSynchronized` で同期再生するため、テンポ・長さ・頭出しを揃える。音源は「先頭＝1 小節目の頭」「長さ＝`BGM_LOOP_BARS` 小節ちょうど（末尾の残響はカット）」の Ogg Vorbis にし、インポート設定で `loop=true` にする。キーやコード進行を変える場合は鳴き声の音程も見直す。
- **鳴き声**: `assets/audio/chirps/{male,female}_N.wav` を差し替える。`RhythmAudioSystem` は `_0` から存在する番号まで順に読み込むため、段階数を変えてもコード変更は不要。
- **ミス効果音**: `SynthSoundBank` は `AudioStreamWAV` プロパティを提供する構造になっている。本番 `.wav` / `.ogg` へ切り替える際は、`SynthSoundBank`（または `RhythmAudioSystem`）のストリーム参照先を `AudioStream` リソースへ差し替えるだけで他システムを変更せず移行できる。
- **グラフィック**: `Chick` の `_draw()` を `Sprite2D` / `AnimatedSprite2D` / パーツレイヤー構成に置き換えても、`setup()`, `pulse_beat()`, `launch_sorted()`, `hold_pose()`, `launch_drop_off()` の公開インターフェースを維持すれば `ConveyorSystem` や `Main` の変更は不要。`Chick` は UI の見本にも使うため、パーツの重ね順は `z_index` ではなく子ノードの順番で決める。

### D. 仕様・UI を追加したときのドキュメント更新ルール
- ルール・操作・パラメータ・ファイル構成を変更したら、必要に応じて `README.md`、`AGENTS.md`、`docs/game_design.md` も同じ PR / コミットで更新すること。

---

## 6. 変更後の検証チェックリスト（必須）

実装・修正後は、以下を確認してから完了とすること。

1. **クラス登録 & ヘッドレス起動チェック（Godot CLI が利用可能な場合）**:
   ```powershell
   # 1) 新規 class_name / リソースをスキャン（新規クラス追加時は必須）
   godot --headless --path . --import

   # 2) メインシーンの読み込み・型エラーがないか確認
   godot --headless --path . --quit-after 15
   ```
   ※ Windows 環境で PATH が通っていない場合、`Godot_v4.7.2-stable_win64_console.exe` 等の実行ファイルパスを指定する。
2. **禁止依存（アンチパターン）チェック**:
   ```powershell
   Select-String -Path ".\**\*.gd" -Pattern "get_parent|\.\./"
   ```
   ヒット 0 件であること。
3. **単体シーン整合性チェック**:
   - 変更・追加した `.tscn` / `.tres` の `ext_resource` ID・`load_steps`・プロパティ名に矛盾がないか確認する。
4. **プロトタイプ境界の明示**:
   - 仮実装や暫定パラメータを残した場合はコード内に `# TODO:` を明記し、PR / 報告で共有する。

---

## 7. 現在のプロトタイプ境界（未実装・今後の拡張領域）

- ビジュアルはすべてコード描画（`_draw()`）、ミス効果音はプロシージャル `AudioStreamWAV`（`SynthSoundBank`）による仮実装。
- BGM の速度変更は Godot 標準 `AudioEffectPitchShift` によるタイムストレッチ。高速域の音質・遅延は要検証。
- 音量の保存と BGM／効果音別の音量設定、キーコンフィグ UI、ゲームパッド対応、開始ダイアログ／リザルト専用 BGM は未実装。
- オートモード（プレイ中の `T` キー。画面に ON/OFF は表示されない）は開発用の機能で、最終的に削除する。
