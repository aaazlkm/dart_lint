import 'package:dart_lint/src/rule/color_literal.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ColorLiteralTest);
  });
}

@reflectiveTest
class ColorLiteralTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = ColorLiteral();
    super.setUp();
  }

  Future<void> test_colorConstructor() async {
    const code = '''
import 'dart:ui';

const shadow = Color(0x14000000);
''';
    await assertDiagnostics(code, [lintAt(code, 'Color(0x14000000)')]);
  }

  Future<void> test_colorNamedConstructor() async {
    const code = '''
import 'dart:ui';

final shadow = Color.fromARGB(20, 0, 0, 0);
''';
    await assertDiagnostics(code, [
      lintAt(code, 'Color.fromARGB(20, 0, 0, 0)'),
    ]);
  }

  Future<void> test_colorsMember() async {
    const code = '''
import 'package:flutter/material.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Colors.black')]);
  }

  Future<void> test_colorsMemberWithAlpha() async {
    const code = '''
import 'package:flutter/material.dart';

final barrier = Colors.black.withValues(alpha: 0.5);
''';
    await assertDiagnostics(code, [lintAt(code, 'Colors.black')]);
  }

  Future<void> test_transparent() async {
    await assertNoDiagnostics('''
import 'package:flutter/material.dart';

const clear = Colors.transparent;
const clearToo = Color(0x00000000);
''');
  }

  Future<void> test_themeDefinition() async {
    await assertNoDiagnostics('''
import 'package:flutter/material.dart';

class OverlayColor implements ThemeExtension<OverlayColor> {
  const OverlayColor({required this.primary});

  static const light = OverlayColor(primary: Color(0x14000000));

  final Color primary;
}
''');
  }

  Future<void> test_colorsMemberWithImportPrefix() async {
    const code = '''
import 'package:flutter/material.dart' as material;

const barrier = material.Colors.black;
''';
    await assertDiagnostics(code, [lintAt(code, 'material.Colors.black')]);
  }

  /// [test_ignore] と同じ宣言が、ignore が無ければ報告されること。
  Future<void> test_ignoreTargetIsReported() async {
    const code =
        '''
import 'dart:ui';

$_ignoredDeclaration
''';
    await assertDiagnostics(code, [lintAt(code, 'Color(0x80000000)')]);
  }

  Future<void> test_ignore() async {
    // テストではルールがプラグインを通さずに登録されるので、ignore の名前に
    // `dart_lint/` が付かない。`dart_lint/color_literal` の形は、実際の
    // `dart analyze` で効くことを確かめてある。
    await assertNoDiagnostics('''
import 'dart:ui';

// saveLayer で不透明度を掛けるための値で、テーマの色ではない。
// ignore: color_literal
$_ignoredDeclaration
''');
  }

  static const _ignoredDeclaration =
      'const layerPaintColor = Color(0x80000000);';

  /// `Color` のサブクラスの 0 は、透明を表すとは限らない。
  Future<void> test_colorSubclassWithZero() async {
    const code = '''
import 'dart:ui';

class Gray extends Color {
  const Gray(int level) : super(0xFF000000 | level);
}

const black = Gray(0);
''';
    await assertDiagnostics(code, [lintAt(code, 'Gray(0)')]);
  }

  Future<void> test_dotShorthandConstructor() async {
    const code = '''
import 'dart:ui';

const Color shadow = .fromARGB(20, 0, 0, 0);
''';
    await assertDiagnostics(code, [lintAt(code, '.fromARGB(20, 0, 0, 0)')]);
  }

  Future<void> test_colorSubclass() async {
    const code = '''
import 'package:flutter/material.dart';

const brand = MaterialColor(0xFF2196F3, <int, Color>{});
''';
    await assertDiagnostics(code, [
      lintAt(code, 'MaterialColor(0xFF2196F3, <int, Color>{})'),
    ]);
  }

  Future<void> test_colorList() async {
    await assertNoDiagnostics('''
import 'package:flutter/material.dart';

final palette = Colors.primaries;
''');
  }

  Future<void> test_materialUiColorsMember() async {
    const code = '''
import 'package:material_ui/material_ui.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Colors.black')]);
  }

  Future<void> test_materialUiColorsMemberWithImportPrefix() async {
    const code = '''
import 'package:material_ui/material_ui.dart' as m;

const barrier = m.Colors.black;
''';
    await assertDiagnostics(code, [lintAt(code, 'm.Colors.black')]);
  }

  /// `Color` のサブタイプのメンバー(MaterialColor、MaterialAccentColor)と、そこから取る色。
  Future<void> test_materialUiColorSwatchMembers() async {
    const code = '''
import 'package:material_ui/material_ui.dart';

const red = Colors.red;
final light = Colors.red.shade100;
final indexed = Colors.red[100];
const accent = Colors.redAccent;
''';
    await assertDiagnostics(code, [
      lintAt(code, 'Colors.red;', reported: 'Colors.red'),
      lintAt(code, 'Colors.red.shade100', reported: 'Colors.red'),
      lintAt(code, 'Colors.red[100]', reported: 'Colors.red'),
      lintAt(code, 'Colors.redAccent'),
    ]);
  }

  Future<void> test_materialUiTransparentAndColorList() async {
    await assertNoDiagnostics('''
import 'package:material_ui/material_ui.dart';

const clear = Colors.transparent;
final palette = Colors.primaries;
''');
  }

  Future<void> test_materialUiThemeDefinitionImplements() async {
    await assertNoDiagnostics('''
import 'package:material_ui/material_ui.dart';

class OverlayColor implements ThemeExtension<OverlayColor> {
  const OverlayColor({required this.primary});

  static const light = OverlayColor(primary: Color(0x14000000));

  final Color primary;

  @override
  Object get type => OverlayColor;

  @override
  OverlayColor copyWith() => this;

  @override
  OverlayColor lerp(OverlayColor? other, double t) => this;
}
''');
  }

  Future<void> test_materialUiThemeDefinitionThroughBaseClass() async {
    await assertNoDiagnostics('''
import 'package:material_ui/material_ui.dart';

abstract class AppThemeExtension<T extends AppThemeExtension<T>>
    extends ThemeExtension<T> {
  const AppThemeExtension();
}

class OverlayColor extends AppThemeExtension<OverlayColor> {
  const OverlayColor({required this.primary});

  static const light = OverlayColor(primary: Color(0x14000000));

  final Color primary;

  @override
  OverlayColor copyWith() => this;

  @override
  OverlayColor lerp(OverlayColor? other, double t) => this;
}
''');
  }

  /// 両方を読むファイルでは、どちらの `Colors` も報告する。
  Future<void> test_colorsFromBothLibraries() async {
    const code = '''
import 'package:flutter/material.dart' as f;
import 'package:material_ui/material_ui.dart' as m;

const a = f.Colors.black;
const b = m.Colors.black;
''';
    await assertDiagnostics(code, [
      lintAt(code, 'f.Colors.black'),
      lintAt(code, 'm.Colors.black'),
    ]);
  }

  /// material_ui の `ThemeExtension` を実装するファイルは、Flutter の `Colors` を使っていても
  /// テーマの定義として扱う。
  Future<void> test_materialUiThemeDefinitionWithFlutterColors() async {
    await assertNoDiagnostics('''
import 'package:flutter/material.dart' as f;
import 'package:material_ui/material_ui.dart' as m;

class OverlayColor implements m.ThemeExtension<OverlayColor> {
  const OverlayColor({required this.primary});

  static const light = OverlayColor(primary: f.Colors.black);

  final m.Color primary;

  @override
  Object get type => OverlayColor;

  @override
  OverlayColor copyWith() => this;

  @override
  OverlayColor lerp(OverlayColor? other, double t) => this;
}
''');
  }

  /// アプリ側の同じ名前のクラスは、Flutter の `Colors` / `ThemeExtension` として扱わない。
  Future<void> test_appClassesWithFrameworkNames() async {
    const code = '''
import 'dart:ui';

abstract class ThemeExtension<T> {}

abstract final class Colors {
  static const Color black = Color(0xFF000000);
}

class OverlayColor implements ThemeExtension<OverlayColor> {}

const barrier = Colors.black;
''';
    await assertDiagnostics(code, [lintAt(code, 'Color(0xFF000000)')]);
  }
}
