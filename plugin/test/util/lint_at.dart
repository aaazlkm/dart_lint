import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// lint() の戻り値の型は公開のライブラリから export されていない。
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;

/// 報告の位置を、オフセットでなくコードの断片で指定する。
mixin LintAt on AnalysisRuleTest {
  /// [code] の中で最初に現れる [snippet] の位置に、検査中のルールの報告を期待する。
  ///
  /// 報告の範囲が [snippet] の先頭の一部(宣言の名前など)なら、その部分を [reported] に渡す。
  /// [snippet] は、同じ名前の参照と宣言を見分けられる長さにする。
  /// [messageContainsAll] を渡すと、報告の文面にそれらが含まれることも確かめる。
  ExpectedDiagnostic lintAt(
    String code,
    String snippet, {
    String? reported,
    List<Pattern> messageContainsAll = const [],
  }) {
    final offset = code.indexOf(snippet);
    if (offset < 0) throw ArgumentError.value(snippet, 'snippet', 'not found');
    return lint(
      offset,
      (reported ?? snippet).length,
      messageContainsAll: messageContainsAll,
    );
  }
}
