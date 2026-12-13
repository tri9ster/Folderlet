# TICKET-003: 利用許諾(LICENSE)

## 概要

MIT の `LICENSE` をリポジトリの直下に置く。アプリの名前とアイコンの扱いを確かめる。

## ステータス

- [x] 作業中
- [x] 動作確認済み
- [x] 完了

## 依存関係

TICKET-001

## 現状

2026-12-06 時点。

- `LICENSE` はない。
- ホームページの著作権の表記が「All rights reserved.」になっている(MIT と合わない。007 で直す)。
- 使っている記号(SF Symbols)とアイコンの出どころを、まだ確かめていない。

## 対応方針・作業手順

1. SimpleEqualizer と同じ形の MIT の `LICENSE` を置く(著作権者は `tri9ster`、年は 2026)。
2. アプリのアイコン(`FolderDock/Assets.xcassets/`、`site/images/app-icon.png`)の出どころを利用者に確かめる。
3. SF Symbols を使っている箇所を調べ、アプリの中で使うだけで、画像として配っていないことを確かめる。
4. 「FolderDock」という名前が、ほかの既存のアプリと紛らわしくないかを、利用者と確かめる。

## 影響ファイル

- `LICENSE`

## 動作確認項目

- [x] `LICENSE` を置いた。
- [x] アイコンの出どころを、利用者が確かめた。

## 実施結果

2026-12-12 に完了。LICENSE は 2026-12-07 に置いた。名前は TICKET-011 で Folderlet に決めた。アイコンは Claude で作ったもので、再配布してよいことを確かめた。

- `LICENSE` を置いた。SimpleEqualizer のものと同じ(MIT、`Copyright (c) 2026 tri9ster`)。SPDX の MIT の本文と、改行の位置のほかは同じ。
- アイコン: アプリのアイコン(`AppIcon.appiconset/icon_golden_light.png`、1024px、緑のフォルダが3枚重なった絵)と
  `site/images/app-icon.png` は、同じファイル。どちらも最初のコミット(2026-03-25)と、ホームページを足したコミット(2026-03-28)から入っている。
  メニューバーのアイコン(`StatusBarIcon.imageset`、18px と 36px の黒いフォルダ)は、テンプレート画像として使う(ないときは SF Symbols の `folder.fill`)。
  出どころは、利用者が生成 AI で作ったもの(2026-12-07 に利用者が答えた)。
  使ったのは Claude(2026-12-12 に利用者が答えた)。Anthropic の利用規約(2026-12-12 に読んだ)で、再配布してよいことを確かめた。
  - Consumer Terms(2025-10-08 施行)の4節: "we assign to you all of our right, title, and interest—if any—in Outputs."
  - Commercial Terms(2025-06-17 施行)の B 節: Customer "owns its Outputs"。
  - どちらにも、出力を公開すること、オープンソースのライセンスで配ること、商用に使うことを制限する条項はない(制限があるのは、競合するサービスを作ることなど、サービスそのものの使い方)。
  - 規約の「if any」のとおり、AI が作った画像に著作権が生じるかは国によって違う。そのため、ほかの人がこのアイコンを使うことまでは、MIT で縛れないかもしれない。配布には差し支えない。
- SF Symbols: `NSImage(systemSymbolName:)` と `Image(systemName:)` で、メニューと設定の画面の中だけで使う(14 か所)。
  画像として書き出して配ってはいない。ホームページの画像は `app-icon.png` だけで、SF Symbols は使っていない。
- 名前: Mac App Store に、同じ名前の「FolderDock」がある(別の開発者。Dock に iOS 風のフォルダを足すアプリ。有料、macOS 14 以降)。
  働きは違うが、名前は完全に同じ。**名前を変えるかは、あとで決める**(2026-12-07 の利用者の答え)。TICKET-004(識別子を変える)より前に、TICKET-011 で決める。
