# Folderlet 技術解説

構成、処理の流れ、設計判断を書く。外から見た動作は [specification.md](specification.md)。

2026-12-06 に、いまのコードから書き起こした(配布の TICKET-002)。

## 1. ファイルの役割(`Folderlet/`)

| ファイル | 役割 |
| --- | --- |
| `FolderletApp.swift` | 入口。ウインドウを出さず、`AppDelegate` に任せる |
| `AppDelegate.swift` | 起動で `StatusBarController` を作る。終了でフォルダへのアクセスを手放す |
| `StatusBarController.swift` | メニューバーのアイコンと、いちばん上のメニュー。フォルダの追加と登録の解除、設定の画面と「について」を出す |
| `StatusBarDropZone.swift` | アイコンに重ねた透明なビュー。Finder からのフォルダのドロップを受ける |
| `FolderManager.swift` | 登録したフォルダの一覧と、セキュリティスコープ付きブックマーク(作る、戻す、直す、外す) |
| `FolderMenuDelegate.swift` | フォルダの中身のサブメニュー(`FolderMenuDelegate`)と、フォルダアクションのサブメニュー(`FolderActionsMenuDelegate`)。貼り付けと移動 |
| `FilePreviewMenuDelegate.swift` | ファイルのサブメニュー(開く、このアプリケーションで開く、サムネール、情報)。サムネールのビュー(`ThumbnailPreviewView`) |
| `SettingsManager.swift` | 設定の読み書き(UserDefaults)。画面の言語の切り替え(`String.loc`) |
| `SettingsView.swift` | 設定の画面(SwiftUI) |
| `NotificationManager.swift` | 通知 |
| `Localizable.xcstrings` | 画面の文言(英語と日本語) |
| `Folderlet.entitlements` | 権限(サンドボックス、利用者が選んだファイルの読み書き、アプリ単位のブックマーク) |
| `Info.plist` | `LSUIElement`(Dock にアイコンを出さない) |

ビルドの設定は `Config/` に置く。`Project.xcconfig` はすべてのターゲットに効く設定(版、動作環境、署名)、
`App.xcconfig` はアプリのターゲットだけの設定(識別子、権限、著作権の表記)。テストの識別子は `project.pbxproj` の各ターゲットに書く。
署名の初期値は、その場かぎりの署名。開発する人は、Git に入れない `Config/Signing.xcconfig` で自分の証明書を使う。

## 2. 処理の流れ

### 2.1 起動

1. `StatusBarController` がアイコンを出し、メニューを作る(`buildMenu`)。
2. `FolderManager.migrateBookmarksIfNeeded` が、登録したフォルダに書き込めるかを調べる。書き込めないものがあれば、開くパネルで選び直してもらう。
3. メニューを作り直し、アイコンにドロップの受け口を重ねる。

### 2.2 メニューを作る

- `buildMenu` は、そのたびに `FolderManager.restoreBookmarks` でブックマークからフォルダの URL を戻し、
  フォルダごとに空のサブメニューと `FolderMenuDelegate` を付ける。delegate は `menuDelegates` で持っておく(`NSMenu.delegate` は弱い参照のため)。
- 中身は、サブメニューが開かれるたびに `menuNeedsUpdate` で読み直す(遅れて読む。Finder などでの変更をすぐ反映するため。2026-12-13)。
  中のフォルダには、また空のサブメニューと `FolderMenuDelegate` を付ける。こうして、開いた階層だけを読む。
- アイコン(`showIcons` が入のとき): `NSMenuItem.setFileIcon(forPath:)` が `NSWorkspace` のアイコンを 16pt で付ける。
  macOS 27 では、メニューの項目の画像は既定で出ないので、`preferredImageVisibility = .visible` にする([failures.md](failures.md) の 4.1)。
  画像のファイルは `setImageThumbnailIcon(for:)` で、`ImageIconLoader` が裏で縮めた画像を作り、できたら差し替える。
  縮めるのはアプリの中の ImageIO で、読めない形式だけ QuickLook に任せる([failures.md](failures.md) の 4.2)。
  縮めた画像は、パスと更新日時を鍵に `NSCache` に覚えておく(開くたびに作り直すため)。
- 「… 他 N 個」の項目は、`Notification.Name.openSettingsFocusMaxItems` を流す。`StatusBarController` が設定の画面を開き、
  `SettingsView` が「一般」タブを選んで、最大表示数の欄に `@FocusState` でカーソルを置く。画面がすでに開いているときは `.settingsFocusMaxItems` で知らせる。
- `menuHasKeyEquivalent` で `false` を返す。返さないと、キーを押したときに NSMenu がすべてのサブメニューの `menuNeedsUpdate` を呼び、
  大きなフォルダを全部読んで固まる。
- フォルダアクションのサブメニューは、開くたびに作り直す(クリップボードにファイルがあるかで、貼り付けと移動を押せるかが変わるため)。

### 2.3 ブックマーク

- 登録: `url.bookmarkData(options: .withSecurityScope)` を UserDefaults の `folderBookmarks`(Data の配列)に足し、`startAccessingSecurityScopedResource` する。
- 起動: すべてを戻して、アクセスを始める。古くなった(stale)ものは作り直す。作り直せないものと、戻せないものは一覧から外す。
  古くないものも、作り直して中身が変わったら置き換える(権限を読むだけから読み書きに広げたときに、書き込めるようにするため)。
- 同じフォルダかどうかは、`standardizedFileURL` で比べる。
- 終了: アクセスをすべて手放す。

### 2.4 貼り付けと移動

- クリップボードからファイルの URL を読む。サンドボックスの中では `fileExists` が false を返すことがあるので、存在は確かめず、ファイルの URL かどうかだけを見る
  ([failures.md](failures.md) の 2.2)。
- 先に同じ名前があるときは、そのたびにダイアログで聞く。上書きなら先のものを消してから写す。両方残すなら「名前 2」「名前 3」…の空いている名前を探す。
- 写す・移すのは `FileManager` の `copyItem`、`moveItem`。

### 2.5 画面の言語

- `String.loc` は、設定の言語に合う `.lproj` のバンドルから文字を引く(「システム」のときは `Bundle.main`)。
- 言語を変えると、メニューを作り直し、設定の画面を `id` で作り直す。

### 2.6 設定の画面

- `NSHostingController` で SwiftUI の `SettingsView` を載せたウインドウを出す。出している間だけ、アプリを `.regular` にして Dock にアイコンを出す
  (メニューバー常駐のアプリはウインドウが前に出にくいため)。閉じたら `.accessory` に戻す。
- 値を変えたら、その場で `SettingsManager` に書き、`onMenuRebuildNeeded` でメニューを作り直す。

## 3. 保存するもの(UserDefaults)

サンドボックスのコンテナの中に置く。キー: `folderBookmarks`、`maxItems`、`excludeFolders`、`showFiles`、`showHidden`、
`showIcons`、`showFileSize`、`showModDate`、`sortOrder`、`previewWidth`、`appLanguage`、`showFolderActions`、`folderActionsPosition`、`browsePackageContents`。
ログイン時の起動は UserDefaults に置かず、`SMAppService.mainApp` の状態をそのまま使う。

## 4. 設計判断

- App Sandbox を使い、フォルダへのアクセスはセキュリティスコープ付きブックマークで行う。
  App Store には出さないが、利用者のファイルを扱うアプリなので、権限を絞っておく(2026-12-06)。
- メニューは NSMenu で作る。中身は開いた階層だけを読む(大きなフォルダでも、開くまで読まない)。
- NSMenu の中では、右クリックやタイマーが届かない。文字の入力も固まる。そのため、右クリックのメニューと検索はあきらめ、
  よく使う操作は「フォルダアクション」のサブメニューに置いた([failures.md](failures.md) の 1 章)。
