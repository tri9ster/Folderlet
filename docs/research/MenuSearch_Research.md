# メニュー内検索機能 調査・実装記録

## 目標
メニューバーのメニュー内で、全登録フォルダ横断のファイル検索機能を提供する。

## 結論
NSMenuのモーダルイベントループの制約により、メニュー内でのリアルタイム検索は技術的に実現困難。独立したNSPanelによるフローティング検索ウィンドウは動作するが、ファイルシステムの再帰検索に時間がかかり実用的ではなかった。

---

## 試行したアプローチと結果

### 試行1: NSSearchField in NSMenuItem.view（失敗）
**方法**: NSSearchFieldをNSMenuItem.viewとして設定し、メニュー上部に検索バーを配置。

**結果**: 文字入力しようとするとアプリがフリーズ。

**原因**: NSMenuはモーダルイベントループで動作する。NSSearchField（NSTextField）がfirst responderになろうとすると、NSMenuのモーダルループとウィンドウシステムが競合し、デッドロックが発生する。

### 試行2: カスタムNSView + NSEvent.addLocalMonitorForEvents（失敗）
**方法**: NSSearchFieldを使わず、カスタムNSViewで検索テキストを`draw(_:)`で描画。`NSEvent.addLocalMonitorForEvents(matching: .keyDown)`でキー入力を監視し、メニュー項目のisHidden/insertItem/removeItemで検索結果を動的に表示。

**結果**: 文字入力できずフリーズ。

**原因**: イベントモニターのコールバックはNSMenuのモーダルループ内で実行される。コールバック内でメニュー項目の追加・削除・表示切替を行うと、メニューのレイアウト更新がモーダルループと競合してデッドロックする。

### 試行3: NSPanel フローティング検索ウィンドウ（動作するが実用性の問題で断念）
**方法**: メニューに「検索…(⌘F)」項目を配置。クリックでメニューが閉じた後、`DispatchQueue.main.async`で独立したNSPanel（フローティングウィンドウ）を表示。NSSearchFieldとNSTableViewで構成。

**結果**: テキスト入力・検索自体は正常に動作した。ただし、全登録フォルダを再帰的にファイルシステム検索するため、フォルダ内のファイル数が多い場合に検索結果の表示に時間がかかり、実用性に欠けた。

---

## 技術的知見: NSMenuのモーダルイベントループ

NSMenuは`[NSMenu popUpContextMenu:...]`や`NSStatusItem.menu`経由で表示されると、独自のモーダルイベントループに入る。このループ内では以下の操作が安全にできない：

| 操作 | 結果 |
|------|------|
| NSTextField/NSSearchFieldへのフォーカス | フリーズ |
| QLPreviewPanel.makeKeyAndOrderFront | フリーズ |
| イベントモニター内でのメニュー項目変更 | フリーズ |
| NSPanel/NSWindow表示 | フリーズ（モーダルループ内から直接呼んだ場合） |

**安全にできる操作:**
- NSTrackingAreaによるマウスホバー検知
- mouseDown/mouseUp/mouseDraggedハンドリング（NSViewのオーバーライド）
- mouseUpからの`cancelTracking()`呼び出し（通常のメニューイベントフローの一部）
- `draw(_:)`での描画更新

## NSPanel方式の改善案（将来の参考）

NSPanel方式自体は動作するので、検索速度の問題を解決できれば実用化可能:

1. **Spotlight/NSMetadataQuery使用**: ファイルシステム直接走査ではなくSpotlightインデックスを使用すれば高速に検索できる可能性がある
2. **インデックスのキャッシュ**: 登録フォルダのファイル一覧を起動時・変更検知時にキャッシュし、検索時はキャッシュ内を検索する
3. **バックグラウンドスレッド + デバウンス**: 検索をバックグラウンドスレッドで実行し、入力にデバウンス（300ms程度）を入れてUIの応答性を確保する
