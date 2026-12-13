# docs（Folderlet の開発者向け資料）

保守・改修をする人（自分と Claude）向けの資料です。利用者向けの説明は、リポジトリの直下の README(英語の `README.md`、日本語の `README.ja.md`)にあります。
ここには「なぜそう作ったか」「どこでつまずいたか」を残します。

このプロジェクトでは、作業する場所を2つに分けています。

- `../private/`: **人間**が作業する場所。実現したいこと、参考データ、メモ、後で検討すること(`TODO.md`)を置く。Git に入れない(公開しない)。
- `docs/`（このフォルダ）: **Claude** が作業する場所。仕様、調査、記録を書く。

ホームページ(GitHub Pages)は `../site/` にあります(2026-12-06 に `docs/` から移した)。

| ファイル | 内容 |
| --- | --- |
| [specification.md](specification.md) | 仕様書（外部から見た動作と変更履歴） |
| [architecture.md](architecture.md) | 技術解説（構成、処理の流れ、設計判断） |
| [dev-log.md](dev-log.md) | 開発記録（新しいものが上） |
| [failures.md](failures.md) | 失敗・つまずきの記録と技術的な知見(NSMenu、サンドボックス、Xcode) |
| [research/](research/) | 作る前の調査（1テーマ1ファイル） |
| [research/ContextMenu_Research.md](research/ContextMenu_Research.md) | メニュー項目の右クリックメニューの調査 |
| [research/MenuSearch_Research.md](research/MenuSearch_Research.md) | メニュー内の検索の調査 |
| [research/PasteMove_Implementation.md](research/PasteMove_Implementation.md) | 貼り付け(コピー)と移動の実装メモ |
| [tickets/](tickets/) | 大きな更新のチケット（`YYYYMMDD_<テーマ>/`） |
| [tickets/20261206_distribution/](tickets/20261206_distribution/) | GitHub での配布のチケット(9件) |
| `archive/` | 終わった計画・古い資料(いまは空。2026-12-06 より前の資料は、公開しないので `../private/archive/` に移した) |

## 使い方

1. **実現したいことを書く（人間）**: `../private/` に Markdown などで書く。
2. **参考データを置く（人間）**: 参考になる資料やデータを `../private/` に保存する。
3. **仕様を作る（AI チャット）**: `../private/` をもとに、Claude に `specification.md` を直させる。
   調べたことは、必要に応じて `research/` に書かせる。
4. **大きな更新はチケットに分ける（AI チャット）**: `tickets/YYYYMMDD_<テーマ>/` に一覧とチケットを作らせ、確認してから着手させる。
5. **実装する（AI チャット）**: コミットのたびに、Claude が下記のルールで docs を更新する。

## このフォルダの更新について

`docs/` 配下のファイルは、[../CLAUDE.md](../CLAUDE.md) の「docs の更新（コミット前に必須）」に従って、
Claude が機能追加・修正のコミットと同時に作成・更新します。

**`../private/` はこの対象外です。** 人間が管理し、Claude は読むだけで、頼まれない限り作成・変更・削除しません。
例外は `../private/TODO.md`(後で検討すること)で、Claude も書き足したり消したりします。
