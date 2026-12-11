import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// lint() の戻り値の型は公開のライブラリから export されていない。
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;

/// Flutter のコードを検査するルールのテストの土台。
///
/// analyzer_testing の Flutter のモックに無いもの(`ThemeExtension`、`Colors.transparent`、
/// `Colors.primaries`)を足す。
abstract class FlutterRuleTest extends AnalysisRuleTest {
  @override
  bool get addFlutterPackageDep => true;

  @override
  bool get dumpAstOnFailures => false;

  @override
  void setUp() {
    super.setUp();
    final flutterLibPath = addFlutter().path;
    // モックの material.dart は theme_data.dart を export しているが、
    // analyzer_testing 0.4.5 はそのファイルを書き出さないので、ここで作る。
    newFile(
      '$flutterLibPath/src/material/theme_data.dart',
      'abstract class ThemeExtension<T extends ThemeExtension<T>> {}\n',
    );
    final colorsPath = '$flutterLibPath/src/material/colors.dart';
    newFile(
      colorsPath,
      getFile(colorsPath).readAsStringSync().replaceFirst(
        'abstract final class Colors {',
        'abstract final class Colors {\n'
            '  static const Color transparent = Color(0x00000000);\n'
            '  static const List<MaterialColor> primaries = <MaterialColor>[];\n',
      ),
    );
  }

  /// [code] の中で最初に現れる [snippet] の位置に、検査中のルールの報告を期待する。
  ///
  /// 報告の範囲が [snippet] の先頭の一部(宣言の名前など)なら、その部分を [reported] に渡す。
  /// [snippet] は、同じ名前の参照と宣言を見分けられる長さにする。
  ExpectedDiagnostic lintAt(String code, String snippet, {String? reported}) {
    final offset = code.indexOf(snippet);
    if (offset < 0) throw ArgumentError.value(snippet, 'snippet', 'not found');
    return lint(offset, (reported ?? snippet).length);
  }
}
