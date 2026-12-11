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
}
