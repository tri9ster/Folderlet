# 開発時の失敗・問題・技術的知見

開発過程で直面した課題、試行錯誤、および学んだ技術的な知見をまとめたドキュメント。

---

## 1. NSMenu のモーダルイベントループによる制約

### 1.1 コンテキストメニュー実装の失敗

#### 目標
メニュー項目上で右クリック（副ボタン）でコンテキストメニューを表示する。

#### 試行したアプローチと結果

**試行1: rightMouseUp**
- メニュー項目のカスタムビューで`rightMouseUp(with:)`をオーバーライド
- **結果: 失敗** — NSMenuのモーダルイベントループが右クリックイベントをカスタムビューに配信しない

**試行2: rightMouseDown**
- `rightMouseDown(with:)`に変更
- **結果: 失敗** — 同じ理由。NSMenuのモーダルループは左クリック関連イベントのみ配信

**試行3: Timer.scheduledTimer（長押し）**
- `mouseDown`内で0.5秒の`Timer.scheduledTimer`を使用
- 長押しでコンテキストメニューを表示する設計
- **結果: 失敗** — `Timer.scheduledTimer`はデフォルトの`.default` RunLoopモードに追加されるが、NSMenuのモーダルループでは発火しない

**試行4: RunLoop.current.add(timer, forMode: .common)**
- Timerを`.common`モードでRunLoopに追加
- **結果: 失敗** — NSMenuのモーダルRunLoopが`.common`モードでもTimerを発火させない

**試行5: window.nextEvent（同期イベントトラッキング）**
- `mouseDown`内で`window.nextEvent(matching:until:inMode:dequeue:)`を使用
- 50msごとにポーリングし、0.5秒経過で長押し判定
- **結果: 失敗** — `nextEvent`がNSMenu内のwindowで期待通りに動作しない

#### 技術的な根本原因
NSMenuはモーダルイベントループを使用しており、以下の制約がある:
1. 右クリックイベントはカスタムビューに配信されない
2. Timer（すべてのRunLoopモード）が発火しない
3. GCD（DispatchQueue.main.async）がcancelTracking後も実行されない可能性
4. nextEventベースの同期ループも期待通りに動作しない

#### 解決案
サブメニュー方式でコンテキストメニュー機能を実現する。
- 「Open This Folder」の横にサブメニューとして各アクション項目を配置
- `NSMenuDelegate`を使った遅延読み込みパターン
- 既存の`FilePreviewMenuDelegate`と同様のアーキテクチャ

---

### 1.2 メニュー内検索機能の失敗と知見

#### 目標
メニューバーのメニュー内で、全登録フォルダ横断のファイル検索機能を提供する。

#### 試行したアプローチと結果

**試行1: NSSearchField in NSMenuItem.view**
- NSSearchFieldをNSMenuItem.viewとして設定し、メニュー上部に検索バーを配置
- **結果: 失敗** — 文字入力しようとするとアプリがフリーズ
- **原因**: NSMenuのモーダルイベントループとNSTextField（first responder）の競合によるデッドロック

**試行2: カスタムNSView + NSEvent.addLocalMonitorForEvents**
- NSSearchFieldを使わず、カスタムNSViewで検索テキストを`draw(_:)`で描画
- `NSEvent.addLocalMonitorForEvents(matching: .keyDown)`でキー入力を監視
- メニュー項目のisHidden/insertItem/removeItemで検索結果を動的に表示
- **結果: 失敗** — 文字入力できずフリーズ
- **原因**: イベントモニター内でメニュー項目の追加・削除を行うとレイアウト更新とモーダルループが競合

**試行3: NSPanel フローティング検索ウィンドウ**
- メニューに「検索…(⌘F)」項目を配置
- クリックでメニューが閉じた後、`DispatchQueue.main.async`で独立したNSPanel（フローティングウィンドウ）を表示
- NSSearchFieldとNSTableViewで構成
- **結果: 動作するが実用性に欠ける**
  - テキスト入力・検索自体は正常に動作
  - ただし全登録フォルダを再帰的にファイルシステム検索するため、フォルダ内のファイル数が多い場合に時間がかかる

#### NSMenuのモーダルイベントループの制約表

| 操作                                    | 結果                                           |
| --------------------------------------- | ---------------------------------------------- |
| NSTextField/NSSearchFieldへのフォーカス | フリーズ                                       |
| QLPreviewPanel.makeKeyAndOrderFront     | フリーズ                                       |
| イベントモニター内でのメニュー項目変更  | フリーズ                                       |
| NSPanel/NSWindow表示                    | フリーズ（モーダルループ内から直接呼んだ場合） |

#### 安全にできる操作
- NSTrackingAreaによるマウスホバー検知
- mouseDown/mouseUp/mouseDraggedハンドリング（NSViewのオーバーライド）
- mouseUpからの`cancelTracking()`呼び出し（通常のメニューイベントフローの一部）
- `draw(_:)`での描画更新

#### 将来の改善案
NSPanel方式自体は動作するので、検索速度の問題を解決できれば実用化可能:
1. **Spotlight/NSMetadataQuery使用**: ファイルシステム直接走査ではなくSpotlightインデックスを使用
2. **インデックスのキャッシュ**: 登録フォルダのファイル一覧を起動時・変更検知時にキャッシュ
3. **バックグラウンドスレッド + デバウンス**: 検索をバックグラウンドスレッドで実行、入力にデバウンス（300ms程度）

---

## 2. ペースト（コピー）/移動 機能の実装での失敗と学び

### 2.1 App Sandbox とファイル書き込み権限（最大の障壁）

#### 問題
最初の実装では `FileManager.copyItem(at:to:)` / `moveItem(at:to:)` を直接呼んだが、
「"TEMP"へのアクセス権がないため、コピーできませんでした」というエラーが発生。

#### 原因の特定過程（3段階の試行錯誤）

**試行1: `startAccessingSecurityScopedResource()` の追加**
- コピー元/コピー先のURLに対して `startAccessingSecurityScopedResource()` を呼んだ
- **失敗理由**: クリップボード経由のURLは Security-Scoped Bookmark ではないため、この呼び出しは無効
- **さらに悪い副作用**: コピー先の `folderURL` に対して `stop/startAccessingSecurityScopedResource()` を呼ぶと、`FolderManager` が保持している元のアクセス権を壊す可能性がある（Security-Scoped アクセスは参照カウント方式ではない）

**試行2: NSOpenPanel で Powerbox アクセスを取得**
- コピー元ファイルの親フォルダを `NSOpenPanel` で選択させ、Powerbox 経由のアクセス権を取得
- `grantedURL.appendingPathComponent(fileName)` でアクセス権付きURLを構築して使用
- **失敗理由**: `NSOpenPanel` から返されるURLのPowerboxアクセス権が、`appendingPathComponent()` で作成した派生URLに適切に引き継がれなかった

**試行3: Entitlements + Bookmark マイグレーション（成功）**
- 根本原因は **既存の Security-Scoped Bookmark が `read-only` entitlement 時代に作成されていた**こと
- Entitlements を `read-write` に変更しても、Bookmark 自体の権限レベルは作成時のまま
- 解決策: `migrateBookmarksIfNeeded()` で書き込み不可のフォルダを検出し、`NSOpenPanel` で再選択を求めてBookmarkを新規作成

#### 学んだ重要な原則

1. **Security-Scoped Bookmark の権限は作成時に固定される**
   - Entitlements を後から変更しても既存Bookmarkの権限は変わらない

2. **Bookmark のマイグレーション機構が必要**
   - Entitlements の権限レベルを上げた場合は、既存ユーザーのBookmarkを再作成する仕組みが必要

3. **`startAccessingSecurityScopedResource()` はBookmark由来のURLにのみ有効**
   - クリップボードや任意のファイルパスからのURLには効果なし

### 2.2 クリップボードのファイル存在チェック（`fileExists` の罠）

#### 問題
`fileURLsFromPasteboard()` で `FileManager.fileExists(atPath:)` を使ってフィルタリングしていたが、
サンドボックス外のファイルに対しては常に `false` が返り、メニューが常にグレーアウトしていた。

#### 解決
`fileExists` チェックを `isFileURL` チェックに変更。
ファイルの実在確認はサンドボックスの制約上不可能なため、
URLがファイルスキームであることだけを確認する方針に変更。

### 2.3 ファイル操作後のメニュー更新

#### 問題
コピー/移動が成功しても、Folderlet のメニューを開き直すとコピーしたファイルが表示されなかった。

#### 原因
`FolderMenuDelegate` の `isPopulated` フラグによるキャッシュ。
一度メニューを構築すると `isPopulated = true` のまま保持され、再構築されない。

#### 解決
`performFileOperation` の末尾で `invalidate()` を呼び、`isPopulated = false` にリセット。
次回メニュー表示時に `menuNeedsUpdate` で最新内容から再構築される。

(2026-12-13 追記: いまはサブメニューを開くたびに読み直すので、`invalidate()` と `isPopulated` はなくなった。)

---

## 3. Xcode のライブ診断エラー

### 3.1 症状
エディタ上で「Cannot find type 'XXX' in scope」のようなエラーが表示されるが、ビルドは成功する。

### 3.2 原因
Xcodeのライブ診断（エディタのリアルタイム解析）が、他ファイルで定義された型を一時的に認識できていない。
`@MainActor` や Strict Concurrency 設定が有効なプロジェクトで発生しやすい。

### 3.3 対処法
- **Product → Clean Build Folder**（Shift+Cmd+K）を実行
- Xcodeを一度閉じて再度開く
- ビルド（Cmd+B）を実行してインデックスを更新

### 3.4 判断基準
ビルド（Cmd+B）が成功するなら、ライブ診断のエラーは無視して問題ない。

---

## 4. メニューのアイコン(2026-12-13)

### 4.1 macOS 27 で、メニューの項目の画像が出ない

- 症状: `NSMenuItem.image` にアイコンを入れても、メニューに出なかった。
- 原因: macOS 27 では、メニューの項目の画像が既定で出ない。
- 対処: `preferredImageVisibility = .visible`(macOS 27 から)を入れる。`if #available(macOS 27.0, *)` で囲む。
- 教訓: 画像を入れたのに出ないときは、まず OS の既定の見せ方を疑う。歯車などの記号のアイコンは、いまも出していない(直していない)。

### 4.2 配布版でだけ、画像のファイルのアイコンが出ない

- 症状: Xcode の Debug では、画像のファイルのアイコンが、その画像を縮めたものになった。dmg から入れた配布版(自己署名、Release)では、ふつうのアイコンのままだった。
  同じ配布版でも、ファイルのサブメニューのサムネール(大きいほう)は出ていた。
- 原因(推測): QuickLook に `.thumbnail` だけを頼むと、配布版では作れずに失敗していた。サブメニューのサムネールは `.all` で頼んでいて、アイコンなどで代わりが返っていた。
- 対処: アプリの中の ImageIO(`CGImageSourceCreateThumbnailAtIndex`)で縮める。読めない形式だけ、QuickLook に `.all` で頼む。
- 教訓: QuickLook の結果は、署名やビルドの形で変わることがある。画面の確認は、配る形(dmg)でも行う。

