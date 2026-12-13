# ペースト（コピー）/移動 機能の実装ログ

## 概要

フォルダアクションに「ここにペースト（コピー）」と「ここに移動」の2つのアクションを追加。
クリップボード上のファイルを対象フォルダにコピーまたは移動する機能。

## 変更ファイル

- `FolderMenuDelegate.swift` — ペースト/移動アクション、確認ダイアログ、同名ファイル処理
- `FolderManager.swift` — `isUnderAccessedFolder()`, `migrateBookmarksIfNeeded()` 追加
- `Folderlet.entitlements` — `read-only` → `read-write` に変更
- `StatusBarController.swift` — 起動時の Bookmark マイグレーション呼び出し
- `Localizable.xcstrings` — 新規ローカライズ文字列（EN/JA）

---

## 実装で困難だった点・失敗した内容

### 1. App Sandbox とファイル書き込み権限（最大の障壁）

#### 問題
最初の実装では `FileManager.copyItem(at:to:)` / `moveItem(at:to:)` を直接呼んだが、
「"TEMP"へのアクセス権がないため、コピーできませんでした」というエラーが発生。

#### 原因の特定過程（3段階の試行錯誤）

**試行1: `startAccessingSecurityScopedResource()` の追加（失敗）**
- コピー元/コピー先のURLに対して `startAccessingSecurityScopedResource()` を呼んだ
- **失敗理由**: クリップボード経由のURLは Security-Scoped Bookmark ではないため、この呼び出しは無効
- **さらに悪い副作用**: コピー先の `folderURL` に対して `stop/startAccessingSecurityScopedResource()` を呼ぶと、`FolderManager` が保持している元のアクセス権を壊す可能性がある（Security-Scoped アクセスは参照カウント方式ではない）

**試行2: NSOpenPanel で Powerbox アクセスを取得（失敗）**
- コピー元ファイルの親フォルダを `NSOpenPanel` で選択させ、Powerbox 経由のアクセス権を取得
- `grantedURL.appendingPathComponent(fileName)` でアクセス権付きURLを構築して使用
- **失敗理由**: `NSOpenPanel` から返されるURLのPowerboxアクセス権が、`appendingPathComponent()` で作成した派生URLに適切に引き継がれなかった（またはサンドボックスの制約が想定以上に厳しかった）

**試行3: Entitlements + Bookmark マイグレーション（成功）**
- 根本原因は **既存の Security-Scoped Bookmark が `read-only` entitlement 時代に作成されていた**こと
- Entitlements を `read-write` に変更しても、Bookmark 自体の権限レベルは作成時のまま
- 解決策: `migrateBookmarksIfNeeded()` で書き込み不可のフォルダを検出し、`NSOpenPanel` で再選択を求めてBookmarkを新規作成

#### 学び
- **Security-Scoped Bookmark の権限は作成時に固定される** — Entitlements を後から変更しても既存Bookmarkの権限は変わらない
- **Bookmark のマイグレーション機構が必要** — Entitlements の権限レベルを上げた場合は、既存ユーザーのBookmarkを再作成する仕組みが必要
- **`startAccessingSecurityScopedResource()` はBookmark由来のURLにのみ有効** — クリップボードや任意のファイルパスからのURLには効果なし

### 2. クリップボードのファイル存在チェック（`fileExists` の罠）

#### 問題
`fileURLsFromPasteboard()` で `FileManager.fileExists(atPath:)` を使ってフィルタリングしていたが、
サンドボックス外のファイルに対しては常に `false` が返り、メニューが常にグレーアウトしていた。

#### 解決
`fileExists` チェックを `isFileURL` チェックに変更。ファイルの実在確認はサンドボックスの制約上不可能なため、
URLがファイルスキームであることだけを確認する方針に変更。

### 3. ファイル操作後のメニュー更新

#### 問題
コピー/移動が成功しても、Folderlet のメニューを開き直すとコピーしたファイルが表示されなかった。

#### 原因
`FolderMenuDelegate` の `isPopulated` フラグによるキャッシュ。
一度メニューを構築すると `isPopulated = true` のまま保持され、再構築されない。

#### 解決
`performFileOperation` の末尾で `invalidate()` を呼び、`isPopulated = false` にリセット。
次回メニュー表示時に `menuNeedsUpdate` で最新内容から再構築される。

---

## 実装の最終形

### ファイル操作フロー
1. ユーザーが「ここにペースト（コピー）」or「ここに移動」をクリック
2. 確認アラートが表示（ファイル名一覧と宛先フォルダ名を表示）
3. 同名ファイルが存在する場合、上書き確認アラートが追加表示
   - 「上書き」→ 既存削除後に同名で配置
   - 「両方残す」→ `filename 2.ext` のようなサフィックス付きで配置
4. 操作完了後、メニューキャッシュを `invalidate()` で無効化

### クリップボードにファイルがない場合
メニュー項目をグレーアウト（`isEnabled = false`）

### Bookmark マイグレーション
- アプリ起動時に `migrateBookmarksIfNeeded()` が実行される
- `FileManager.isWritableFile` で書き込み権限をテスト
- 書き込み不可のフォルダがあれば `NSOpenPanel` で再選択を求め、read-write Bookmark を新規作成
- 一度マイグレーションが完了すれば、以降は再選択は不要

---

## 追加したローカライズキー

| キー | EN | JA |
|---|---|---|
| `context.pasteHere` | Paste Here (Copy) | ここにペースト（コピー） |
| `context.moveHere` | Move Here | ここに移動 |
| `alert.paste.title` | Paste Files | ファイルを貼り付け |
| `alert.paste.message` | Copy the following files to ...? | 以下のファイルを...にコピーしますか？ |
| `alert.paste.yes` | Paste | 貼り付け |
| `alert.paste.no` | Cancel | キャンセル |
| `alert.paste.error` | Failed to copy ... | ...のコピーに失敗しました |
| `alert.move.title` | Move Files | ファイルを移動 |
| `alert.move.message` | Move the following files to ...? | 以下のファイルを...に移動しますか？ |
| `alert.move.yes` | Move | 移動 |
| `alert.move.no` | Cancel | キャンセル |
| `alert.move.error` | Failed to move ... | ...の移動に失敗しました |
| `alert.overwrite.title` | File Already Exists | 同名のファイルが存在します |
| `alert.overwrite.message` | ... already exists. Overwrite? | ...はすでに存在します。上書きしますか？ |
| `alert.overwrite.yes` | Overwrite | 上書き |
| `alert.overwrite.no` | Keep Both | 両方残す |
| `alert.fileOperation.errorTitle` | Error | エラー |
| `openPanel.grantAccess` | Grant access to ... | ...へのアクセスを許可してください |
| `openPanel.migrateAccess` | Folderlet needs read & write access to ... | Folderletに...への読み書きアクセスが必要です |
| `openPanel.grant` | Grant Access | アクセスを許可 |
