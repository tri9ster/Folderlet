# TICKET-010: 何もしない設定と、使われていないコードを外す

## 概要

設定の画面の「ドラッグ&ドロップを有効にする」(`settings.dragAndDrop`)は、入れても切っても何もしない。
それに対応するコードもない(TICKET-002 で分かった)。公開する前に、スイッチと、使われていないコードを外す
(利用者が 2026-12-06 に決めた。この機能の実装の予定はない)。

## ステータス

- [x] 作業中
- [x] 動作確認済み
- [x] 完了

## 依存関係

TICKET-002。005(英語の点検)と 007(README とホームページ)より前に終える。

## 現状

2026-12-06 時点。

- `DraggableMenuItemView.swift` は、どこからも使われていない。
- 設定: `SettingsManager.dragAndDropEnabled`(キー `dragAndDropEnabled`、既定は入)、`SettingsView` のスイッチ、文字列 `settings.dragAndDrop`。
- メニューバーのアイコンへフォルダをドロップして登録する機能(`StatusBarDropZone`)は、別のもので、動いている。残す。

## 対応方針・作業手順

1. `Folderlet/DraggableMenuItemView.swift` を消す。
2. `SettingsView` のスイッチと `@State`、`SettingsManager` の `dragAndDropEnabled`(キーと既定値の登録)を消す。
3. 文字列カタログから `settings.dragAndDrop` を消す。
4. 保存済みの `dragAndDropEnabled` の値は、読まなくなるだけなので、消す処理は足さない(識別子を変える 004 で、設定はどのみち新しくなる)。
5. docs、CLAUDE.md、ホームページの記述は、TICKET-002 で消してある。消し残しがないかを確かめる。
6. Debug でビルドし、`FolderletTests` を通す。

## 影響ファイル

- `Folderlet/DraggableMenuItemView.swift`(消す)、`Folderlet/SettingsView.swift`、`Folderlet/SettingsManager.swift`、`Folderlet/Localizable.xcstrings`
- `docs/`(消し残しがあれば)

## 動作確認項目

- [x] Debug でビルドが通る。
- [x] `FolderletTests` が通る。
- [x] `grep -rn "dragAndDrop\|DraggableMenuItemView" Folderlet` が 0 件。
- [x] 利用者: 設定の画面の「一般」に、「ドラッグ&ドロップを有効にする」がない。ほかの項目が、前と同じに並び、効く。

## 実施結果

2026-12-12。

- `DraggableMenuItemView.swift` を消した(`git rm`)。
- `SettingsView` のスイッチと `@State`、`SettingsManager` の `dragAndDropEnabled`(キー、読み書き、既定値の登録)を消した。
- 文字列カタログから `settings.dragAndDrop`(英語と日本語)を消した。
- docs、CLAUDE.md、ホームページに消し残しはなかった(TICKET-002 で消してあった)。メニューバーのアイコンへのドロップ(`StatusBarDropZone`)は残した。
- Debug のビルドが通り、`FolderletTests` が通った(テストはひな形の1件だけ)。`grep -rn "dragAndDrop\|DraggableMenuItemView" Folderlet` は 0 件。
- 2026-12-12: 利用者が画面で確かめた。「ドラッグ&ドロップを有効にする」はなく、ほかの項目は前と同じ順に並んで効く。メニューバーのアイコンへのドロップで登録できる。
