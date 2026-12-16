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
| `build_expression_body` | Widget の `build` と、Widget を返す `builder:` 系のコールバック(`itemBuilder:` など)は `=>` で書く。`super.build(context)` を呼ぶ build と、CustomPainter / RenderObject の `build` は対象外 |
| `callback_name` | Widget のコールバックのフィールドとコンストラクタの名前付き引数は `onXxx`。private のハンドラは `_onXxx`(`_handleXxx` にしない)。値を返す関数(builder、`validator`)は対象外 |
| `color_literal` | `lib/` の中で、テーマの定義(`ThemeExtension` を実装するクラスのあるファイル)の外に色のリテラル(`Color(...)`、`Colors.xxx`)を書かない。例外は `Colors.transparent` と `Color(0x00000000)`。`test/` などの `lib/` の外は対象外 |
| `inherited_read` | InheritedWidget の値は、使う widget が自分の context で、使う式の中で読む。ローカル変数・フィールドに入れない、テーマのオブジェクトを子に渡さない、`MediaQuery.of` を使わない、ページの View(`lib/ui/page/`)で MediaQuery を読まない、Provider 経由のテーマ(`AppTheme.of`)から色を読まない。イベントのコールバックの中でローカル変数に入れるもの、`Navigator.of` など操作のためのもの、テーマを差し込む widget(`Theme(data:)`、`MaterialApp(theme:)`)の引数、子に MediaQuery を配り直す `MediaQuery(data:)` の引数の式全体(`MediaQuery.of(context).copyWith(...)` と、`copyWith` に渡す項目の読み取り。ページの View でも同じ。関数式の中は除く)、描画を受け持つクラスの中は対象外 |
| `permission_handler_access` | simple_app_kit の `Permission.calendar` などの Handler(`PermissionHandler` を返す static の getter・フィールド)を直接使わない。権限の読み取りと要求は、権限ごとの Store(`CalendarPermissionStore`、`ScheduledNotificationPermissionStore` など)を通す。直接呼ぶと結果が Store の状態に反映されないため。呼び出し(`status()` / `request()` / `requestDeviceSetting()`)だけでなく、tear-off や変数に入れる参照も報告する。`test/` も対象。使ってよいのは、`PermissionStatusStore` を継承したクラスがコンストラクタで `super(handler: Permission.calendar)` に渡す所だけ(Store の中でも、メソッド・getter・static のメンバー・factory・コンストラクタの本体は報告する)。`Permission.override` と `Permission.noOpPermissionHandler`、ドキュメントコメントの参照、`package:permission_handler` の `Permission` は対象外 |
| `required_named_parameters` | 関数・メソッド・コンストラクタの引数に required の名前付きが 1 つでもあれば、引数はすべて名前付き(`{required ...}`)にする。位置引数と混ぜない。`@override` のメソッドと関数式(クロージャ)は対象外 |
| `resource_dispose` | State が自分で作った、`dispose()` を持つもの(controller、ChangeNotifier など)と `Timer` を、`dispose`(と、そこから呼ぶ同じ State のメソッド)で破棄する。static のフィールドと、クロージャの中での破棄は数えない |
| `text_style_override` | view の `TextStyle.copyWith` で `fontWeight` / `fontSize` / `height` / `letterSpacing` を変えない。テーマから選ぶ(`style14.bold.text`)。データとして持つ `fontSize`(ユーザー設定の文字サイズ)と、Widget を含まないテーマの定義ファイルは対象外 |
| `widget_method` | Widget と State の中に、Widget を返す private メソッドを書かない。private の widget クラスにする。static のメソッド(const コンストラクタの既定の builder など)は対象外 |

`build_expression_body` / `inherited_read` / `required_named_parameters` / `text_style_override` の規約の説明(理由、❌ / ✅ の例、
例外)は、Claude Code のスキル dev-code-rule の各ルールの `rule.md` にある。

ルールのテストは `cd plugin && dart test` で走る。

# メモ

- flutter のバージョン管理
  - fvm を使用してる
  - vscode にバージョンを指定してる
