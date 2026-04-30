# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## ビルド・実行

- **ビルドは必ず Xcode MCP を使う**: `mcp__xcode__BuildProject({ tabIdentifier })`。`xcodebuild` を Bash で叩かない（Xcode UI と DerivedData の整合性が崩れるため）。
- タブ識別子が不明なら `mcp__xcode__XcodeListWindows` で取得。
- ビルドログを掘る場合は `mcp__xcode__GetBuildLog`。
- テスト: `mcp__xcode__RunAllTests` / `RunSomeTests`。
- SwiftUI プレビュー: `mcp__xcode__RenderPreview`。
- SPM 解決のみ Bash で許容: `xcodebuild -resolvePackageDependencies -project Hourglass.xcodeproj -scheme Hourglass`（Xcode MCP に同等コマンドがない場合）。
- アプリ実行はシミュレータに `xcrun simctl install booted <Hourglass.app> && xcrun simctl launch booted com.kantacky.Hourglass`。複数 DerivedData がある場合は `find /Users/.../DerivedData/Hourglass-*/Build/Products/Debug-iphonesimulator -name 'Hourglass.app' -exec stat -f '%m %N' {} \; | sort -rn | head -1` で最新を選ぶ。

## デプロイメント要件

- iOS 26.4 ターゲット (`IPHONEOS_DEPLOYMENT_TARGET = 26.4`)
- Swift 5.0、`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`
- Bundle ID: `com.kantacky.Hourglass`

## アーキテクチャ全体像

**スタック**: TCA (Composable Architecture) + SQLiteData + CoreMotion + Metal（粒子系シミュレーション）。

```
HourglassApp.init() ─┐
                     ├─ prepareDependencies { try $0.bootstrapDatabase() }   (Database/AppDatabase.swift)
                     │
                     └─ AppView(store: AppFeature.Store)
                          ├─ TabView
                          │   ├─ NavigationStack { HourglassListView }       (砂時計タブ)
                          │   │     ├─ @FetchAll で SQLite を購読
                          │   │     ├─ EditButton + List(selection:) で複数選択削除
                          │   │     ├─ Button 行タップ → Destination.detail (fullScreenCover)
                          │   │     └─ + ボタン        → Destination.add    (sheet)
                          │   └─ NavigationStack { SettingsView }            (設定タブ・空 List)
                          ├─ HourglassDetailView (Metal + CoreMotion)
                          └─ AddHourglassView   (Stepper 1...180)
```

### TCA の規約

- `@Reducer` のネスト helper enum (例: `AppFeature.Tab`, 各 reducer の `CancelID`) は **`nonisolated enum ... : Hashable, Sendable`** で宣言する。reducer は `@MainActor` 既定で隔離されているため、`Effect.cancellable(id:)` や `BindingAction` の比較に渡す型は明示的に `Sendable` にしておかないとビルドが通らない。
- 親 → 子の遷移は `@Reducer enum Destination` を用い、親 State に `@Presents var destination: Destination.State?`、Action に `case destination(PresentationAction<Destination.Action>)`、body で `.ifLet(\.$destination, action: \.destination)`。
- `@Presents` 配下の Reducer は state が nil になると TCA が自動で in-flight effect をキャンセルする。**`.onDisappear → .cancel(id:)` は書かない**（dismiss 後に `onDisappear` が遅延発火して `presentation action when destination state was absent` 警告が出る）。
- 行タップは `Button + .buttonStyle(.plain)`。`List(selection:)` + `.onTapGesture` の組合せだと選択バインディングがタップを優先消費して伝播しない。

### 永続化 (SQLiteData)

- モデルは `@Table("hourglasses")` を付けた struct (`Models/Hourglass.swift`)。
- DB 初期化は `DependencyValues.bootstrapDatabase()` extension に集約 (`Database/AppDatabase.swift`)。デバッグ時は `migrator.eraseDatabaseOnSchemaChange = true`。
- 一覧は **View 側で `@FetchAll(Hourglass.order { $0.createdAt.desc() })`** を使い、Reducer State には載せない（@FetchAll は SwiftUI DynamicProperty に依存するため）。
- 書込は Reducer 内で `@Dependency(\.defaultDatabase) var database` → `try await database.write { try Hourglass.upsert { ... }.execute(db) }`。挿入 / 削除を必ず `withErrorReporting { ... }` で包む。

### CoreMotion

- `Motion/MotionClient.swift` が `@DependencyClient` で `gravityStream: () -> AsyncStream<SIMD3<Float>>` を提供。
- `liveValue` で `CMMotionManager.startDeviceMotionUpdates`、`continuation.onTermination` で `stopDeviceMotionUpdates`。
- 詳細画面の Reducer (`HourglassDetailFeature`) が `for await g in motionClient.gravityStream() { send(.gravityChanged(g)) }` で購読し、State の `gravity: SIMD3<Float>` を更新。
- `HourglassMetalView` (UIViewRepresentable) の `updateUIView` で `renderer.currentGravity` に転送。Renderer は compute kernel の Uniforms に書き込み、粒子の `velocity += gravity * dt` を毎フレーム適用する。
- 端末座標 → 画面 NDC: **そのまま渡す**。`CMDeviceMotion.gravity` は端末上方向 +y の y-up 系で Metal NDC と一致するため、y 軸の反転は不要（直立時 `(0, -1, 0)` がそのまま「画面下方向」になる）。
- シミュレータは `isDeviceMotionAvailable == false` のため、`MotionClient.liveValue` は fallback として `(0, -1, 0)` を 1 回 yield する。

### Metal レンダリング

- `Metal/HourglassShaders.metal` — compute kernel (`hourglass_simulate`)、point-sprite vertex/fragment。
- 砂時計の壁は **slanted line による解析的 SDF**: `maxX(y) = neckHalf + (radius - neckHalf) * |y| / height`。粒子 `|x|` がこの値を超えたら法線方向へ反射 + 摩擦減衰。
- `Metal/HourglassRenderer.swift` — `MTKViewDelegate`。粒子バッファは `storageModeShared`、初期粒子は上半分にランダム配置。粒子数は約 2000。
- `Hourglass.xcodeproj` は **`PBXFileSystemSynchronizedRootGroup`** を使っているため、`Hourglass/` 配下に追加した `.swift` / `.metal` は手動で project.pbxproj に登録不要（拡張子から自動でビルドフェーズ判別）。

## ディレクトリ構成

```
Hourglass/
├── HourglassApp.swift           App エントリ (Store 生成 + bootstrapDatabase)
├── Models/                      @Table モデル
├── Database/                    bootstrapDatabase + マイグレーション
├── Motion/                      MotionClient (TCA Dependency)
├── Metal/                       Shaders.metal / Renderer / UIViewRepresentable
└── Features/                    各画面 = (Feature.swift, View.swift) ペア
    ├── App/                     TabView root
    ├── HourglassList/           一覧 / 削除 / 編集 / 遷移
    ├── AddHourglass/            sheet
    ├── HourglassDetail/         fullScreenCover (Metal + Motion)
    └── Settings/                空 List
```

## コミット規約

- 日本語、機能単位の小さなコミット。
- 各コミットメッセージは差分の意図 (Why) を 1〜2 行で記述。
- ブランチで作業する: 機能着手前に `git checkout -b feat/<topic>`、変更は都度コミット。
- `commit` skill (slash command) があるので、ユーザー指示時はそれを使う。

## SwiftUI プロジェクト固有の注意

- iOS 26.4 / Swift 5 / `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` 環境のため、Sendable 関連の型推論が厳しい。reducer ネストの enum は明示的に `Sendable` を付ける。
- `@Bindable var store: StoreOf<Feature>` を使う（legacy `ViewStore` / `WithViewStore` 禁止）。
- `BindingAction<State>` を使うときは Action を `BindableAction` に準拠 + `BindingReducer()` を body の先頭に置く。
- `.sheet(item: $store.scope(state: \.destination?.add, action: \.destination.add))` のスタイルで Destination enum をスコープする。
