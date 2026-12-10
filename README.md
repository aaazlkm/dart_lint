# dart_lint

Flutter プロジェクト用の Dart の リントルール。
自前のリントルールを設定する。
方針としては、`` に全てのリントルールを追加し、必要ないルールは`analysis_options`で無効にする。
all_lint_rules.yaml の内容は下記で確認することができる。
https://dart.dev/tools/linter-rules/all

# 自作のルール(analyzer プラグイン)

`plugin/` に、公式の lint に無い自作のルールを置いている。`lib/analysis_options.yaml` の
`plugins:` で有効にしているので、include した側は dart_lint の ref を上げるだけで揃う。

- **Dart 3.14(Flutter 3.50)以上が必要。** それより古い SDK では、ルールが動かず `dart analyze` が止まることがある。
- 検査は `dart analyze lib` で回す。フォルダを複数指定したりルートを指定したりすると、
  プラグインの違反が欠けることがある(dart-lang/sdk#62710)。
- 無視するときは、理由のコメントを添えて `// ignore: dart_lint/<rule>` か
  `// ignore_for_file: dart_lint/<rule>` を書く。`unnecessary_ignore` はプラグインのルールに働かないので、
  違反を直したら ignore も消す。

| ルール | 内容 |
| --- | --- |
| `callback_name` | Widget のコールバックのフィールドとコンストラクタの名前付き引数は `onXxx`。private のハンドラは `_onXxx`(`_handleXxx` にしない)。値を返す関数(builder、`validator`)は対象外 |
| `color_literal` | `lib/` の中で、テーマの定義(`ThemeExtension` を実装するクラスのあるファイル)の外に色のリテラル(`Color(...)`、`Colors.xxx`)を書かない。例外は `Colors.transparent` と `Color(0x00000000)`。`test/` などの `lib/` の外は対象外 |
| `resource_dispose` | State が自分で作った、`dispose()` を持つもの(controller、ChangeNotifier など)と `Timer` を、`dispose`(と、そこから呼ぶ同じ State のメソッド)で破棄する。static のフィールドと、クロージャの中での破棄は数えない |
| `widget_method` | Widget と State の中に、Widget を返す private メソッドを書かない。private の widget クラスにする。static のメソッド(const コンストラクタの既定の builder など)は対象外 |

ルールのテストは `cd plugin && dart test` で走る。

# メモ

- flutter のバージョン管理
  - fvm を使用してる
  - vscode にバージョンを指定してる
