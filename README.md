# flutter_wire_frame_dungeon
Flutterで作られたWizardryライクなワイヤーフレームのダンジョンゲームを目指す。

開発の方針と進捗は[開発計画](docs/plan.md)を参照。

探索操作は上矢印または W で前進、左右矢印または A・D で旋回する。
画面下のボタンでも同じ操作ができ、長押しでは繰り返さない。

プルリクエストではGitHub Actionsで `flutter analyze`、`flutter test`、
`flutter build web` を順に実行する。Flutterのバージョンは `.fvmrc` に従う。

DependabotはpubとGitHub Actionsの通常の更新を週1回確認する。
通常の更新とセキュリティ更新は、それぞれエコシステムごとにグループ化する。
