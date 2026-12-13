# TICKET-006: 署名の方式と、配布物の作り方

## 概要

配布物(dmg)を、自己署名の証明書で署名して作るスクリプトを用意する。
開発用の証明書の署名には個人の情報が入るので、そのまま配らない(SimpleEqualizer の `docs/research/Distribution_Signing.md`)。

## ステータス

- [x] 作業中
- [x] 動作確認済み
- [x] 完了

## 依存関係

TICKET-004

## 現状

2026-12-06 時点。

- 配布物を作る手順はない。
- SimpleEqualizer の `tools/make-release.sh` と `tools/dmg-guide.txt` がそのまま手本になる。
- Folderlet はサンドボックスを使うので、署名し直すときに権限(entitlements)を付け直す必要がある(SimpleEqualizer との違い)。

## 対応方針・作業手順

1. 利用者が、キーチェーンアクセスで自己署名の証明書(コード署名用)を作る。名前は個人の情報を含まないもの(例: `Folderlet Release`)。
   SimpleEqualizer の証明書を使い回すかも、ここで決める。
2. `Config/Signing.xcconfig` に `RELEASE_SIGN_IDENTITY` を書く(利用者)。
3. `tools/make-release.sh` を、SimpleEqualizer のものから移す。
   - Release でビルド → `build/release/stage/` へ写す → `xattr -cr` →
     `codesign --force --sign "$identity" --entitlements Folderlet/Folderlet.entitlements --timestamp=none` → dmg にまとめる →
     写したアプリを消し、`lsregister -u` で登録を外す(失敗しても必ず行う)。
   - 識別子が `Config/Project.xcconfig` の値と同じかを確かめる。
4. `tools/dmg-guide.txt`(開き方の案内)を、英語と日本語で書く。
5. `.gitignore` の `build/` で、配布物が Git に入らないことを確かめる。

## 影響ファイル

- `tools/make-release.sh`、`tools/dmg-guide.txt`、`Config/Signing.xcconfig.example`

## 動作確認項目

- [x] スクリプトで dmg ができる。
- [x] `codesign -dv` で、署名者が自己署名の証明書で、個人の情報が入っていない。
- [x] `codesign -d --entitlements -` で、サンドボックスの権限が付いている。
- [x] 写したアプリが、終わったあとに残っていない。

## 実施結果

2026-12-12。

- `tools/make-release.sh` を、SimpleEqualizer のものから移して直した。
  - 配ってよい識別子は、`Config/App.xcconfig` から読む(Folderlet では、識別子をアプリのターゲットの設定に置いているため)。
  - 署名し直すときに `--entitlements Folderlet/Folderlet.entitlements` を付ける。署名したあとの権限が、権限のファイルと同じかを比べ、違えば止まる
    (Xcode がその場かぎりの署名で足す `get-task-allow` が残っていないことも、これで確かめる)。
  - 最後に dmg の SHA-256 を出す(リリースに書くため。TICKET-009)。
- `tools/dmg-guide.txt` を、日本語と英語で書いた。SimpleEqualizer のものから、許可と音の注意を外し、
  「使いはじめる」(メニューバーに出ること、「フォルダを追加…」、選んだフォルダの中だけを読み書きすること)を足した。
  「新しい版に入れ替えても、登録したフォルダと設定は残る」と書いた。これは TICKET-008 で確かめる。
- スクリプトの文法を確かめた(`bash -n`)。`Config/Signing.xcconfig` がないと、説明を出して止まることを確かめた。
- キーチェーンには、SimpleEqualizer の配布用の証明書(`SimpleEqualizer Release`)がある。
  Folderlet に使い回すか、新しく作るかは、利用者が決める(証明書の名前は、配布物を受け取った人が読める)。
- dmg を作るところまでは、証明書が決まってから試す。

2026-12-13。

- 利用者が、新しく自己署名の証明書 `Folderlet Release` を作った(有効期間 10 年、コード署名だけ)。
  1回目はメールアドレスが入っていた(証明書アシスタントが、アカウントのメールアドレスを最初から入れる)。消して作り直してもらい、
  中身が `CN=Folderlet Release, C=JP` だけであることを確かめた。`Config/Signing.xcconfig` に `RELEASE_SIGN_IDENTITY` を書いてもらった。
- 1回目の dmg を点検して、2つの問題が見つかり、スクリプトを直した。
  - **実行ファイルに、開発しているフォルダのパス(ユーザー名を含む)が入っていた。** 原因は2つ。
    スキームの初期値でコードカバレッジが有効だった(`___profc_` にソースのパス)。また、`xcodebuild build` ではシンボルが除かれず、デバッグ用の印にソースとビルドの途中のファイルのパスが残っていた。
    `ENABLE_CODE_COVERAGE=NO CLANG_COVERAGE_MAPPING=NO DEPLOYMENT_POSTPROCESSING=YES` を付けてビルドするようにした。
    あわせて、アプリの中に `$HOME` とリポジトリのパスがあれば止まる点検を足した。
  - **Apple シリコン(arm64)だけだった。** スキームが、いまの Mac を行き先に選んでいた。`-destination "generic/platform=macOS"` を付け、arm64 と x86_64 の両方が入っているかを点検するようにした。
- 直したあとの dmg(`build/release/Folderlet-0.1.dmg`、612KB 前後)を、読み取り専用でつないで確かめた。
  - 中身: `Folderlet.app`、アプリケーションのフォルダへのショートカット、`はじめにお読みください - Read me first.txt`。
  - 署名: 識別子 `io.github.tri9ster.Folderlet`、署名者 `Folderlet Release`、チームの番号なし。`codesign --verify --strict --deep` が通る。
    取り出した証明書は `CN=Folderlet Release, C=JP` だけ。
  - 権限: サンドボックス、利用者が選んだファイルの読み書き、アプリのブックマークの3つだけ(`get-task-allow` はない)。
  - アーキテクチャ: x86_64 と arm64。
  - ユーザー名、ドライブの名前、`/Users/`、メールアドレス: どのファイルにもない。
  - 写したアプリ(`build/release/stage/`)は、終わったあとに残っていない。
- **SimpleEqualizer で公開している v0.1 の dmg にも、同じ問題(開発しているフォルダのパス)がある**ことを、リリースから落として確かめた。
  SimpleEqualizer の make-release.sh にも、同じ直しが要る。直すかは利用者が決める(このチケットの外)。
