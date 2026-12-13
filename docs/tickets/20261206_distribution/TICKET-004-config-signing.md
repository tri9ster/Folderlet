# TICKET-004: 識別子と署名の設定を xcconfig へ

## 概要

アプリの識別子と署名の設定を、`project.pbxproj` から `Config/` の xcconfig に移す。
識別子を公開用の `io.github.tri9ster.Folderlet` に変え、チームの番号は Git の外(`Config/Signing.xcconfig`)に置く。
ソースからビルドする人が、証明書なしでビルドできるようにする。

## ステータス

- [x] 作業中
- [x] 動作確認済み
- [x] 完了

## 依存関係

TICKET-001、TICKET-011(名前を変えるときは、識別子も変わる)

## 現状

2026-12-06 時点。

- 署名は自動(`CODE_SIGN_STYLE = Automatic`)で、チームの番号と識別子が `project.pbxproj` に直接書いてある。
- 動作環境は macOS 26.2、版は 1.0(`MARKETING_VERSION`)。
- サンドボックスの権限は、利用者が選んだファイルの読み書きと、アプリのブックマークだけ。プロビジョニングプロファイルは要らない。

## 対応方針・作業手順

1. `Config/Project.xcconfig` を作る(SimpleEqualizer の `Config/Project.xcconfig` を手本にする)。
   - `PRODUCT_BUNDLE_IDENTIFIER = io.github.tri9ster.Folderlet`、`CODE_SIGN_STYLE = Manual`、`CODE_SIGN_IDENTITY = -`、
     `ENABLE_APP_SANDBOX = YES`、`CODE_SIGN_ENTITLEMENTS`、`MARKETING_VERSION`、`MACOSX_DEPLOYMENT_TARGET`、`#include? "Signing.xcconfig"`。
2. `Config/Signing.xcconfig.example` を作る(開発用の証明書とチームの番号、配布物用の証明書の名前の見本。値は入れない)。
3. 利用者が `Config/Signing.xcconfig` を作り、自分の値を入れる。
4. `project.pbxproj` の各ターゲットに xcconfig をつなぎ、`DEVELOPMENT_TEAM` と識別子の行を消す。
   テストの識別子は `io.github.tri9ster.FolderletTests`、`io.github.tri9ster.FolderletUITests` にする。
5. `FolderMenuDelegate.swift` のペーストボードの名前を、`Bundle.main.bundleIdentifier` から作るように直す。
6. テストのファイルの先頭のコメントから、作成者の名前を消す。
   `NSHumanReadableCopyright`(いまは空)に著作権の表記を入れるかを、利用者と決める。
7. 版の番号と、動作環境の最小の版を、利用者と決める。
8. Debug と Release でビルドし、自動テストを走らせる。

## 影響ファイル

- `Config/Project.xcconfig`、`Config/Signing.xcconfig.example`、`Folderlet.xcodeproj/project.pbxproj`、
  `Folderlet/FolderMenuDelegate.swift`、`FolderletTests/*.swift`、`FolderletUITests/*.swift`

## 動作確認項目

- [x] `Config/Signing.xcconfig` がなくても、Debug と Release のビルドが通る(その場かぎりの署名)。
- [x] `codesign -d --entitlements - <アプリ>` で、識別子とサンドボックスの権限が正しい。
- [x] Git に入るファイルに、古い識別子とチームの番号が残っていない(`grep` で 0 件)。
- [x] 利用者が、新しい識別子のアプリでフォルダを登録し直し、アプリを終了して開き直しても残ることを確かめた。

## 実施結果

2026-12-12。

- 利用者が決めたこと: 版は 0.1、動作環境は macOS 26.2 以降のまま、著作権の表記は `© 2026 tri9ster`。
- 設定を2つの xcconfig に分けた。手本の SimpleEqualizer は1つのファイルをアプリのターゲットだけにつないでいるが、ここではテストも同じ署名にしたい
  (テストはアプリの中に読み込まれるので、署名がそろっていないと読み込めないことがある)。
  - `Config/Project.xcconfig`: プロジェクト全体(ターゲットの上の段)につなぐ。版、動作環境、署名。
  - `Config/App.xcconfig`: アプリのターゲットだけにつなぐ。識別子、権限、著作権の表記。
    はじめは1つのファイルを全体につないでいたが、`/code-review` で、テストにもアプリの権限が付くと指摘され、分けた。
- `project.pbxproj` から、チームの番号、署名の方式、版、動作環境、権限の設定、アプリの識別子の行を消した。
  テストの識別子は `io.github.tri9ster.FolderletTests`、`io.github.tri9ster.FolderletUITests` にした。
- `ENABLE_USER_SELECTED_FILES` が `readonly` のままだった。権限のファイル(`Folderlet.entitlements`)は読み書きなので、`readwrite` に合わせた
  (できたアプリの権限は、前と同じ読み書き)。
- `Config/Signing.xcconfig.example` を作った(Signing.xcconfig は Project.xcconfig から読むので、テストにも効く)。`Config/Signing.xcconfig` は、まだない(利用者が作る)。
- ターミナルのサービスに渡すペーストボードの名前を、`Bundle.main.bundleIdentifier` から作るようにした。
- テストの3つのファイルの先頭から「Created by」の行を消した。
- `Config/Signing.xcconfig` がない状態で、Debug と Release のビルドが通り、`FolderletTests` が通った(テストはひな形の1件だけ)。
- Release のアプリ: 識別子 `io.github.tri9ster.Folderlet`、その場かぎりの署名、チームの番号なし、版 0.1、動作環境 26.2。
  権限はサンドボックス、利用者が選んだファイルの読み書き、アプリのブックマーク。ほかに `get-task-allow`(Xcode がその場かぎりの署名で足すもの)が入る。
  配布物では、TICKET-006 のスクリプトで、権限のファイルだけを付けて署名し直す。
- Git に入るファイルに、古い識別子とチームの番号は残っていない(`git grep` で 0 件)。
- 2026-12-12: 利用者が画面で確かめた。前に登録したフォルダは消え、登録し直したフォルダは中をたどれてファイルを開ける。アプリを終了して開き直しても、登録したフォルダと設定が残る。
- 同じ日に、除外タブの見出しの下に注記(`settings.excludeNames.hiddenNote`、日英)を足した。「隠しファイルを表示」がオフのときは「.」で始まる名前がすべて隠れ、除外リストから消しても見えないことが、画面からは分かりにくかったため。利用者が画面で確かめた。
