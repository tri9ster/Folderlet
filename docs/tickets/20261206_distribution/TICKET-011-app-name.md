# TICKET-011: アプリの名前を決める

## 概要

Mac App Store に、同じ名前の「FolderDock」という別のアプリがある(TICKET-003 で分かった)。
公開の前に、名前をこのままにするか、変えるかを決める。変えるなら、新しい名前と、変える範囲を決める。
識別子(`io.github.tri9ster.FolderDock`)は一度配ったら変えられないので、TICKET-004 より前に決める。

## ステータス

- [x] 作業中
- [x] 動作確認済み
- [x] 完了

## 依存関係

TICKET-003。004(識別子)より前に終える。

## 現状

2026-12-07 時点。

- 同じ名前のアプリ: Mac App Store の「FolderDock」(別の開発者。Dock に iOS 風のフォルダを足す。有料、macOS 14 以降)。働きは違う。
- 「FolderDock」が出てくる場所(docs を除く): `project.pbxproj`(ターゲット、スキーム、製品の名前、識別子)、文字列カタログ(11 か所)、
  `StatusBarController.swift`(ツールチップなど)、`FolderMenuDelegate.swift`、`FolderDockApp.swift`、テストの2つのフォルダ、
  ホームページ(`site/` の4ファイル)、CLAUDE.md、リポジトリの名前(`FolderDockForMac`)。
- まだ配っていないので、いまなら識別子もリポジトリの名前も、利用者への影響なしに変えられる。

## 対応方針・作業手順

1. 利用者と、このままにするか、変えるかを決める。
2. 変えるときは、候補を利用者と出し合い、候補ごとに次を調べる(Claude が Web で調べる)。
   - Mac App Store と、Web で知られた Mac のアプリに、同じ名前や紛らわしい名前がないか。
   - GitHub に、同じ名前のリポジトリや、`tri9ster.github.io/<名前>` の行き先がふさがっていないか。
   - 英語と日本語で、読みやすく、意味が通るか。
3. 変える範囲を決める。
   - 案 A: 画面に出る名前だけを変える(`PRODUCT_NAME` または `CFBundleDisplayName`、文字列カタログ、ホームページ、README)。
     Xcode のターゲットやフォルダの名前(`FolderDock/`)は残す。作業は小さいが、ソースの中に古い名前が残る。
   - 案 B: すべてを変える(ターゲット、スキーム、フォルダ、テストの名前も)。ソースからビルドする人にも名前が揃うが、作業が大きい。
4. 決めたことを、このチケット、`docs/specification.md`、`CLAUDE.md`(公開用の識別子)、TICKET-004、007、009 に反映する。
   名前を変える作業そのものは、範囲が決まってから、このチケットか 004 で行う(どちらで行うかも、ここで決める)。

## 名前を変える作業(2026-12-07 に決めた。このチケットで行う)

識別子そのもの(`io.github.tri9ster.Folderlet`)を `Config/` に移すのは TICKET-004。ここでは名前だけを揃える。

1. フォルダとファイルの名前を `git mv` で変える。
   `FolderDock/` → `Folderlet/`、`FolderDock.xcodeproj` → `Folderlet.xcodeproj`、`FolderDockTests/` → `FolderletTests/`、
   `FolderDockUITests/` → `FolderletUITests/`、`FolderDockApp.swift` → `FolderletApp.swift`、`FolderDock.entitlements` → `Folderlet.entitlements`、
   テストの3つのファイル。
2. `project.pbxproj` の、ターゲット、製品、フォルダ、権限のファイル、`TEST_HOST`、`TEST_TARGET_NAME` の名前を変える。
   識別子は、いまの値(個人の名前が入ったもの)の `FolderDock` の部分だけを変え、公開用の値にするのは 004 に任せる。
3. コードの型の名前(`FolderDockApp`)、テストの `@testable import`、文字列カタログ、ツールチップを変える。
4. ホームページ(`site/` の4ファイル)、CLAUDE.md、docs の「FolderDock」を「Folderlet」に変える。
   ただし、過去の出来事の記録(dev-log の古い節、チケットの実施結果、failures の経緯)は、そのときの名前のまま残す。
5. Debug でビルドし、`FolderletTests` を通す。`grep -rn "FolderDock"` で、残してよいもの(記録)のほかに残りがないかを確かめる。
6. 手元のフォルダの名前(`FolderDockForMac`)は、利用者が、公開の手順(TICKET-009)のときか、その前に変える。→ 2026-12-13 に `Folderlet` に変えた(利用者の指示で Claude が変えた)。

## 影響ファイル

- このままにするとき: docs だけ(このチケット、`docs/tickets/20261206_distribution/README.md`、`docs/dev-log.md`)。
- 変えるとき: 上の「現状」に挙げたファイル。識別子、CLAUDE.md、TICKET-004、007、009。

## 動作確認項目

- [x] 名前と、変える範囲を、利用者が決めた。
- [x] 変えるとき: 候補の名前が、Mac App Store、GitHub、Web で、ほかと紛らわしくないことを調べた。
- [x] 変えるとき: CLAUDE.md の公開用の識別子と、関係するチケットを直した。
- [x] 名前を変える作業(下の「名前を変える作業」)を終え、Debug でビルドが通り、`FolderletTests` が通る。
- [x] 利用者: メニューバーのアイコンのツールチップ、「Folderlet について」、「Folderlet を終了」、設定の画面に、新しい名前が出る。

## 実施結果

2026-12-07

- 候補(FolderHop、FolderTrail、Folderlet、FolderTray、MenuFolders、Rummage など)を Web、GitHub、Homebrew で調べた。
  - Rummage: GitHub に、Finder のフォルダの中を探す Mac のメニューバーのアプリ(MIT、公証なし)がある。避けた。
  - FolderTrail: GitHub に、トレイからフォルダをたどる Windows のアプリ(開発中)がある。避けた。
  - FolderHop: GitHub に、保存のダイアログでフォルダへ跳ぶ Mac のメニューバーのアプリ(MIT、公証なし)がある。避けた。
  - FolderTray: Windows で、フォルダの中身をトレイのメニューで出すアプリに、同じ名前が多い。避けた。
  - Folderlet: Mac App Store、GitHub、Homebrew、Web で、同じ名前が見つからなかった。似た名前は Folderly(学生向け)、Folderol(フォルダの見た目を変える)で、分野が違う。
- 利用者が決めたこと:
  - 名前は **Folderlet**。識別子は `io.github.tri9ster.Folderlet`。
  - 変える範囲は**すべて**(案 B)。Xcode のプロジェクト、ターゲット、フォルダ、テストも Folderlet に揃える。作業はこのチケットで行う。
  - 公開のリポジトリの名前は **`Folderlet`**(ホームページは `tri9ster.github.io/Folderlet/`)。いまの非公開のリポジトリは `Folderlet_dev` に改める。
- 名前を変える作業(2026-12-07):
  - フォルダ、プロジェクト、ファイルの名前を `git mv` で変えた(履歴は追える)。
  - `project.pbxproj`、コード、テスト、文字列カタログ(日英 11 か所)、ホームページ(4ファイル)、CLAUDE.md、docs の「FolderDock」を「Folderlet」に変えた。
    ホームページの Issue のリンクは `github.com/tri9ster/Folderlet/issues` にした(公開のあとに有効になる)。
  - 識別子は、いまの値の `FolderDock` の部分だけを変えた。公開用の値にするのは TICKET-004。ペーストボードの名前(`FolderMenuDelegate.swift`)も同じ。
  - 残した「FolderDock」: 開発記録(dev-log)、TICKET-001〜003 とこのチケットの記録、「FolderDock から改めた」という説明、
    いまの非公開のリポジトリの名前(`FolderDockForMac`)。
  - Debug のビルドが通った。`FolderletTests` が通った(テストは見本の1件だけ)。
    できたアプリは `Folderlet.app`(`CFBundleName` と実行ファイルが Folderlet)。権限は前と同じ(サンドボックス、利用者が選んだファイルの読み書き、ブックマーク)。
  - 2026-12-12: 利用者が画面で確かめた。ツールチップ、「Folderlet について」(版 0.1)、「Folderlet を終了」、設定のウインドウの題名に Folderlet と出る。英語の表示でも同じ。
