# TICKET-002: ファイルの整理と docs の書き起こし

## 概要

公開するリポジトリに残すもの、消すもの、Git から外すものを決める。あわせて、骨組みだけの `docs/specification.md` と
`docs/architecture.md` を、いまのコードから書き起こす。

## ステータス

- [x] 作業中
- [ ] 動作確認済み(仕様書の内容を、利用者が確かめていない)
- [x] 完了

## 依存関係

TICKET-001

## 現状

2026-12-06 時点。

- フォルダの構成は SimpleEqualizer に揃えた(`site/`、`docs/`)。`private/` は、まだない。
- `.gitignore` に `private/` を足した。`Config/Signing.xcconfig`、`_site/` はまだない。
- `.claudeignore` は、新しい構成(`docs/archive/`、`docs/research/`)に直した。
- `docs/archive/` に、App Store に出す前提の資料と、移植前の Python 版(`FolderDock.py`)がある。
- `FolderDockUITests/` は Xcode のひな形のまま。

## 対応方針・作業手順

1. `.gitignore` に `Config/Signing.xcconfig`、`_site/` を足す。
2. `.claudeignore` で `docs/research/` を読まないままでよいかを決める(調査の記録は、作業の前に読むことがある)。
3. `docs/archive/` の資料を公開してよいかを、001 の結果と合わせて利用者に確かめる(公開しないものは、`private/` に移すか消す)。
4. ひな形のままのテスト(`FolderDockUITests/`)を残すかを決める。
5. `docs/specification.md` と `docs/architecture.md` を、いまのコードから書き起こす(設定の項目、メニューの構成、ブックマークの扱い)。
6. `private/` を作り、`README.md` と `TODO.md` を置くかを利用者に聞く(作るのは利用者)。

## 影響ファイル

- `.gitignore`、`.claudeignore`、`docs/specification.md`、`docs/architecture.md`、`docs/archive/` の一部

## 動作確認項目

- [x] `git status --ignored` で、`private/` が Git の外にある(署名の設定はまだないが、`.gitignore` に書いた)。
- [x] Debug でビルドが通る(2026-12-06)。
- [ ] 仕様書の内容を、利用者が確かめた(未確認)。

## 実施結果

2026-12-06。

利用者が決めたこと:

- `docs/archive/` の資料は、すべて公開しない。`private/archive/` に移した(Git から外した。非公開のリポジトリの履歴には残る)。
  `docs/archive/` は空になったが、終わったものを移す場所としては、これからも使う。
- `FolderDockUITests/` は残す(先頭の「Created by」の行は 004 で消す)。
- `.claudeignore` は、いまのまま(`docs/archive/` と `docs/research/` を読まない)。
- 設定の画面に残っている、何もしないスイッチと使われていないコードは、公開の前に外す。TICKET-010 を足した。
- いまのアプリにない機能(ほかのアプリへのドラッグ、プレビューの大きさを変えるつまみ)の記述は、docs、CLAUDE.md、ホームページからすべて消す。
  実装の予定はない(2026-12-07)。調査の記録 2 件と `failures.md` の 2 章、3 章も消した。
- 既知の課題(下の「分かったこと」の 2 件)は、仕様書の 9 章と `private/TODO.md` に書く(2026-12-07)。

行ったこと:

- `.gitignore` に `Config/Signing.xcconfig` と `_site/` を足した。
- `docs/specification.md` と `docs/architecture.md` を、いまのコードから書き起こした(メニューの構成、設定の項目と既定値、ブックマークの扱い、貼り付けと移動)。
- `docs/README.md` の目次、`docs/dev-log.md` の冒頭、CLAUDE.md、TICKET-001、007、008 の関係する箇所を直した。

分かったこと:

- 記録とホームページに、いまのアプリにない機能が書かれていた(上のとおり消した)。
- フォルダのサブメニューは、一度読んだら読み直さない。Finder でファイルを足しても、設定を変えるなどするまでメニューに出ない(コードから。画面では未確認)。
- 設定の画面の「フォルダ」タブのごみ箱は、確かめずに登録を外す(フォルダアクションからのときは確かめる)。

`private/` について: `private/archive/` は、利用者の指示で Claude が作った。`private/TODO.md` は、既知の課題を書くために Claude が作った(2026-12-07)。
`private/README.md` は、まだない。
