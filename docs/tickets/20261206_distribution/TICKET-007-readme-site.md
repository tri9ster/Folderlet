# TICKET-007: README とホームページ

## 概要

利用者向けの README を、英語(`README.md`)と日本語(`README.ja.md`)で、同じ内容で書く。
ホームページ(`site/`)を README の冒頭と揃え、GitHub Actions で自動で公開するようにする。

## ステータス

- [x] 作業中
- [x] 動作確認済み
- [x] 完了

## 依存関係

TICKET-006(005 のあとで、画面の項目名を合わせる)、TICKET-010

## 現状

2026-12-06 時点。

- README はない。
- ホームページ(`site/`)は英語と日本語、プライバシーポリシーのページがある(App Store に出す準備で作ったもの)。
  ダウンロードのボタンは「Mac App Store からダウンロード」(リンク先は `#`)で、著作権の表記が「All rights reserved.」。
- GitHub Pages は、まだ有効になっていない。

## 対応方針・作業手順

1. README の構成(SimpleEqualizer の README を手本にする):
   概要と画面の画像、動作環境、入れ方(Releases から dmg)、初めて開くとき(公証を受けていないので止められる。開き方)、
   使い方、新しい版の入れ方、ソースからのビルド、免責、利用許諾(MIT)。
2. 画面の画像を `assets/` に置く(個人のフォルダの名前が写らないように、利用者が撮る)。
3. ホームページを README の冒頭と揃え、App Store のボタンを、Releases へのダウンロードのボタンに替える。著作権の表記を MIT に合わせる。
   Issue へのリンクの表記を揃える。プライバシーポリシーのページを残すかを決める。
   機能の紹介は `docs/specification.md` と合わせる(いまのアプリにない機能の紹介は、TICKET-002 で消した)。
4. `tools/build-site.sh` と `.github/workflows/pages.yml` を、SimpleEqualizer から移す。
5. README とページからのリンクが切れていないかを確かめる。

## 影響ファイル

- `README.md`、`README.ja.md`、`assets/`、`site/`、`tools/build-site.sh`、`.github/workflows/pages.yml`

## 動作確認項目

- [x] 英語と日本語の README が、同じ内容になっている。
- [x] `tools/build-site.sh` でまとめたページを、手元のブラウザで開ける。
- [x] 利用者が、README とページの内容を確かめた(2026-12-13)。GitHub Pages での公開は TICKET-009 で確かめる。

## 実施結果

2026-12-13。

- README(`README.md`、`README.ja.md`)を、SimpleEqualizer の README の構成で書いた。機能の説明は `docs/specification.md` に合わせた。
  App Store の準備で作った説明にあった「読むだけで、ファイルを書き換えない」は誤り(貼り付けと移動がある)なので、使わなかった。
- 画面の画像: 利用者が撮ったもの。写っているパスは `testuser` で、個人の名前は入っていない。
  `main.png`(2132×1620、4.5 MB)は、1440 ピクセル幅の JPEG(`assets/main.jpg`、0.3 MB)に縮めた。設定の画面は `settings1.png`、`settings2.png` を使う。
  一般タブの画像(`settings0.png`)は、「アイコンを表示」を足したあとの画面を、利用者が撮り直した。
- 開き方の図(`assets/privacy-security.en.svg`、`.ja.svg`)は、SimpleEqualizer の図のアプリの名前を Folderlet に替えたもの。
- ホームページ: SimpleEqualizer と同じ形(`site/index.html`、`site/ja/index.html`、`site/style.css`)に作り直した。
  ダウンロードのボタンは Releases の最新版へ、著作権の表記は MIT に、Issue へのリンクは下の欄に揃えた。
- プライバシーポリシーのページ(`site/privacy/`、`site/ja/privacy/`)は消した。App Store に出さないので要らず、中身も誤っていた(読むだけ、と書いていた)。
  代わりに、README とホームページに、通信しないこと、集めないことを短く書いた。
- `tools/build-site.sh` と `.github/workflows/pages.yml` を SimpleEqualizer から移し、画像の名前を合わせた。
- README とページの、手元のファイルへのリンクと画像が切れていないことを、スクリプトで確かめた(GitHub 上の URL は、公開してから確かめる)。
