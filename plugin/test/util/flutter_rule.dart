import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
// lint() の戻り値の型は公開のライブラリから export されていない。
import 'package:analyzer_testing/src/analysis_rule/pub_package_resolution.dart'
    show ExpectedDiagnostic;

/// Flutter のコードを検査するルールのテストの土台。
///
/// analyzer_testing の Flutter のモックに無いもの(`ThemeExtension`、`Colors.transparent`、
/// `Colors.primaries`)を足す。Flutter の material を移した `package:material_ui` の
/// モック(`Colors` と `ThemeExtension`)も足す。
abstract class FlutterRuleTest extends AnalysisRuleTest {
  @override
  bool get addFlutterPackageDep => true;

  @override
  bool get dumpAstOnFailures => false;

  @override
  void setUp() {
    // package config は super.setUp() の中で書かれるので、その前に登録する。
    _addMaterialUiPackage();
    super.setUp();
    final flutterLibPath = addFlutter().path;
    // モックの material.dart は theme_data.dart を export しているが、
    // analyzer_testing 0.4.5 はそのファイルを書き出さないので、ここで作る。
    newFile('$flutterLibPath/src/material/theme_data.dart', '''
import 'dart:ui';

abstract class ThemeExtension<T extends ThemeExtension<T>> {}

class ThemeData {
  const ThemeData();
  Color get canvasColor => const Color(0xFFFFFFFF);
}
''');
    _addUiMocks(flutterLibPath);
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

  /// build の書き方のルールが見る型(MediaQuery の項目別の読み取り、Theme、`TextStyle.copyWith`、
  /// LayoutBuilder、AutomaticKeepAliveClientMixin、CustomPainter、RenderObject)を、
  /// Flutter と同じライブラリのパスに足す。
  void _addUiMocks(String flutterLibPath) {
    newFile('$flutterLibPath/src/widgets/media_query.dart', '''
import 'dart:ui';

import 'package:flutter/painting.dart';

import 'framework.dart';

class MediaQuery extends InheritedWidget {
  MediaQuery({required MediaQueryData data, required Widget child});

  static MediaQueryData of(BuildContext context) => throw '';
  static MediaQueryData? maybeOf(BuildContext context) => throw '';
  static Size sizeOf(BuildContext context) => throw '';
  static EdgeInsets paddingOf(BuildContext context) =>
      throw '';
  static Widget withNoTextScaling({required Widget child}) => child;
}

class MediaQueryData {
  const MediaQueryData();
  Size get size => throw '';
  MediaQueryData copyWith() => this;
}
''');
    newFile('$flutterLibPath/src/widgets/layout_builder.dart', '''
import 'framework.dart';

class LayoutBuilder extends Widget {
  const LayoutBuilder({
    required Widget Function(BuildContext context, Object constraints) builder,
  });
}
''');
    newFile('$flutterLibPath/src/widgets/automatic_keep_alive.dart', '''
import 'framework.dart';

mixin AutomaticKeepAliveClientMixin<T extends StatefulWidget> on State<T> {
  @override
  Widget build(BuildContext context) => throw '';
}
''');
    _appendTo(
      '$flutterLibPath/widgets.dart',
      "export 'src/widgets/layout_builder.dart';\n"
          "export 'src/widgets/automatic_keep_alive.dart';\n",
    );
    newFile('$flutterLibPath/src/material/theme.dart', '''
import 'package:flutter/widgets.dart';

import 'theme_data.dart';

class Theme extends StatelessWidget {
  const Theme({required ThemeData data, required Widget child});

  static ThemeData of(BuildContext context) => throw '';

  @override
  Widget build(BuildContext context) => throw '';
}

/// 実際は `material/app.dart` にあるが、テストでは `package:flutter/` の widget であればよい。
class MaterialApp extends StatelessWidget {
  const MaterialApp({ThemeData? theme, Widget? home});

  @override
  Widget build(BuildContext context) => throw '';
}

class ChipThemeData {
  Color? get backgroundColor => null;
}

class ChipTheme extends InheritedWidget {
  static ChipThemeData of(BuildContext context) => throw '';
}
''');
    _appendTo(
      '$flutterLibPath/material.dart',
      "export 'src/material/theme.dart';\n",
    );
    newFile('$flutterLibPath/src/rendering/custom_paint.dart', '''
abstract class CustomPainter {}
''');
    _appendTo(
      '$flutterLibPath/src/rendering/object.dart',
      'abstract class RenderObject {}\n',
    );
    _appendTo(
      '$flutterLibPath/rendering.dart',
      "export 'src/rendering/custom_paint.dart';\n",
    );
    final textStylePath = '$flutterLibPath/src/painting/text_style.dart';
    newFile(
      textStylePath,
      getFile(textStylePath).readAsStringSync().replaceFirst(
        'class TextStyle {',
        'class TextStyle {\n'
            '  TextStyle copyWith({\n'
            '    ui.Color? color,\n'
            '    ui.TextDecoration? decoration,\n'
            '    ui.FontWeight? fontWeight,\n'
            '    double? fontSize,\n'
            '    double? height,\n'
            '    double? letterSpacing,\n'
            '  }) => this;\n',
      ),
    );
  }

  /// `package:material_ui` のモック。実物(1.13.0)と同じく、`Colors` は `src/colors.dart`、
  /// `ThemeExtension` は `src/theme_data.dart` に、Flutter のものとは別のクラスとして定義する。
  void _addMaterialUiPackage() {
    newPackage('material_ui')
      ..addFile('lib/material_ui.dart', '''
export 'package:flutter/painting.dart';
export 'package:flutter/widgets.dart';

export 'src/colors.dart';
export 'src/theme_data.dart';
''')
      ..addFile('lib/src/colors.dart', '''
import 'package:flutter/painting.dart';

class MaterialColor extends ColorSwatch<int> {
  const MaterialColor(super.primary, super.swatch);

  Color get shade100 => this[100];
}

class MaterialAccentColor extends ColorSwatch<int> {
  const MaterialAccentColor(super.primary, super.swatch);
}

abstract final class Colors {
  static const Color transparent = Color(0x00000000);
  static const Color black = Color(0xFF000000);
  static const MaterialColor red = MaterialColor(0xFFF44336, <int, Color>{});
  static const MaterialAccentColor redAccent =
      MaterialAccentColor(0xFFFF5252, <int, Color>{});
  static const List<MaterialColor> primaries = <MaterialColor>[];
}
''')
      ..addFile('lib/src/theme_data.dart', '''
abstract class ThemeExtension<T extends ThemeExtension<T>> {
  const ThemeExtension();

  Object get type => T;

  ThemeExtension<T> copyWith();

  ThemeExtension<T> lerp(covariant ThemeExtension<T>? other, double t);
}
''');
  }

  void _appendTo(String path, String content) =>
      newFile(path, getFile(path).readAsStringSync() + content);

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
