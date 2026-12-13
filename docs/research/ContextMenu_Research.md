# コンテキストメニュー実装調査

## 目標
メニュー項目上で右クリック（副ボタン）でコンテキストメニューを表示する。

## 試行したアプローチと結果

### アプローチ1: rightMouseUp
- メニュー項目のカスタムビューで`rightMouseUp(with:)`をオーバーライド
- **結果: 失敗** — NSMenuのモーダルイベントループが右クリックイベントをカスタムビューに配信しない

### アプローチ2: rightMouseDown
- `rightMouseDown(with:)`に変更
- **結果: 失敗** — 同じ理由。NSMenuのモーダルループは左クリック関連イベントのみ配信

### アプローチ3: Timer.scheduledTimer（長押し）
- `mouseDown`内で0.5秒の`Timer.scheduledTimer`を使用
- 長押しでコンテキストメニューを表示する設計
- **結果: 失敗** — `Timer.scheduledTimer`はデフォルトの`.default` RunLoopモードに追加されるが、NSMenuのモーダルループでは発火しない

### アプローチ4: RunLoop.current.add(timer, forMode: .common)
- Timerを`.common`モードでRunLoopに追加
- **結果: 失敗** — NSMenuのモーダルRunLoopが`.common`モードでもTimerを発火させない（またはNSMenuが独自のイベントループを使用している可能性）

### アプローチ5: window.nextEvent（同期イベントトラッキング）
- `mouseDown`内で`window.nextEvent(matching:until:inMode:dequeue:)`を使用
- 50msごとにポーリングし、0.5秒経過で長押し判定
- `cancelTracking()` + `DispatchQueue.main.async`でコンテキストメニュー表示
- **結果: 失敗** — `nextEvent`がNSMenu内のwindowで期待通りに動作しない可能性。またはcancelTracking後のDispatchQueue.main.asyncも実行されない可能性

## 技術的な根本原因
NSMenuはモーダルイベントループを使用しており、以下の制約がある:
1. 右クリックイベントはカスタムビューに配信されない
2. Timer（すべてのRunLoopモード）が発火しない
3. GCD（DispatchQueue.main.async）がcancelTracking後も実行されない可能性
4. nextEventベースの同期ループも期待通りに動作しない

## 結論
NSMenu内のカスタムビューで右クリック/長押しによるコンテキストメニューの表示は、NSMenuのモーダルイベントループの制約により実現困難。

## 次のアプローチ（採用予定）
ファイルプレビュー実装と同じパターンで、**サブメニュー方式**でコンテキストメニュー機能を実現する。
- 「Open This Folder」の横にサブメニューとして各アクション項目を配置
- `NSMenuDelegate`を使った遅延読み込みパターン
- 既存の`FilePreviewMenuDelegate`と同様のアーキテクチャ
