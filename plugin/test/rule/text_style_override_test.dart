import 'package:dart_lint/src/rule/text_style_override.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(TextStyleOverrideTest);
  });
}

@reflectiveTest
class TextStyleOverrideTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = TextStyleOverride();
    super.setUp();
  }

  Future<void> test_fontSizeFromDataProperty() async {
    const members = '''
  Appearance get appearance => const Appearance();
''';
    await assertNoDiagnostics(
      _view(
        'baseStyle.copyWith(fontSize: appearance.fontSize)',
        members: members,
      ).replaceFirst('class Label', _appearance),
    );
    await assertNoDiagnostics(
      _view(
        'baseStyle.copyWith(fontSize: this.appearance.fontSize)',
        members: members,
      ).replaceFirst('class Label', _appearance),
    );
  }

  Future<void> test_fontSizeWrappedData() async {
    await assertNoDiagnostics(_view('baseStyle.copyWith(fontSize: (size))'));
    await assertNoDiagnostics(
      _view(
        'baseStyle.copyWith(fontSize: _sizeOrNull!)',
        members: '  double? get _sizeOrNull => size;\n',
      ),
    );
  }

  Future<void> test_fontSizeStaticFinal() async {
    final code =
        _view(
          'baseStyle.copyWith(fontSize: Sizes.label)',
        ).replaceFirst(
          'class Label',
          'class Sizes {\n  static final double label = 11;\n}\n\nclass Label',
        );
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_fontSizeTopLevelFinal() async {
    final code = _view(
      'baseStyle.copyWith(fontSize: topLabel)',
    ).replaceFirst('class Label', 'final double topLabel = 12;\n\nclass Label');
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_fontSizeLocalConst() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Label extends StatelessWidget {
  const Label({super.key});

  @override
  Widget build(BuildContext context) {
    const size = 20.0;
    return Text('a', style: const TextStyle().copyWith(fontSize: size));
  }
}
''';
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_messageNamesOnlyShapeArguments() async {
    final code = _view(
      'baseStyle.copyWith(fontSize: size, fontWeight: FontWeight.w700)',
    );
    await assertDiagnostics(code, [
      lintAt(
        code,
        'copyWith',
        messageContainsAll: ["change 'fontWeight' with"],
      ),
    ]);
  }

  Future<void> test_fontWeight() async {
    final code = _view(
      'baseStyle.copyWith(fontWeight: FontWeight.w700)',
    );
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_fontWeightByState() async {
    final code = _view(
      'baseStyle.copyWith(fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400)',
    );
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_heightAndLetterSpacingOnce() async {
    final code = _view('baseStyle.copyWith(height: 1.2, letterSpacing: 0.5)');
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_fontSizeLiteral() async {
    final code = _view('baseStyle.copyWith(fontSize: 14)');
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_fontSizeConstant() async {
    final code = _view('baseStyle.copyWith(fontSize: labelFontSize)');
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_fontSizeComputed() async {
    final code = _view('baseStyle.copyWith(fontSize: size * 1.2)');
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_fontSizeFromData() async {
    await assertNoDiagnostics(_view('baseStyle.copyWith(fontSize: size)'));
  }

  Future<void> test_colorAndShapeReportsOnce() async {
    final code = _view(
      'baseStyle.copyWith(color: const Color(0xFF000000), fontWeight: FontWeight.w700)',
    );
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_colorAndDecoration() async {
    await assertNoDiagnostics(
      _view(
        'baseStyle.copyWith(color: const Color(0xFF000000), decoration: TextDecoration())',
      ),
    );
  }

  Future<void> test_nullableStyle() async {
    final code = _view(
      '_style?.copyWith(fontWeight: FontWeight.w700)',
      members: '  TextStyle? get _style => null;\n',
    );
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_textStyleSubclass() async {
    const code = '''
import 'package:flutter/widgets.dart';

class AppTextStyle extends TextStyle {
  const AppTextStyle();
}

class Label extends StatelessWidget {
  const Label({super.key});

  @override
  Widget build(BuildContext context) => Text(
    'a',
    style: const AppTextStyle().copyWith(fontWeight: FontWeight.w700),
  );
}
''';
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_otherCopyWith() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Appearance {
  const Appearance();
  Appearance copyWith({double? fontSize}) => this;
}

class Label extends StatelessWidget {
  const Label({super.key});

  Appearance get resized => const Appearance().copyWith(fontSize: 12);

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''');
  }

  Future<void> test_widgetFunctionFile() async {
    const code = '''
import 'package:flutter/widgets.dart';

Widget label(BuildContext context) =>
    Text('a', style: const TextStyle().copyWith(fontWeight: FontWeight.w700));
''';
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_copyWithInPainter() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Label extends StatelessWidget {
  const Label({super.key});

  @override
  Widget build(BuildContext context) => const Placeholder();
}

class Painter extends CustomPainter {
  final style = const TextStyle().copyWith(fontWeight: FontWeight.w700);
}
''');
  }

  Future<void> test_textStyleTypeParameter() async {
    const code = '''
import 'package:flutter/widgets.dart';

Widget label<S extends TextStyle>(S style) =>
    Text('a', style: style.copyWith(fontWeight: FontWeight.w700));
''';
    await assertDiagnostics(code, [lintAt(code, 'copyWith')]);
  }

  Future<void> test_themeDefinition() async {
    await assertNoDiagnostics('''
import 'package:flutter/painting.dart';

const base = TextStyle();
final bold = base.copyWith(fontWeight: FontWeight.w700);
''');
  }

  Future<void> test_outsideLib() async {
    final path = '$testPackageRootPath/test/label_test.dart';
    newFile(path, _view('baseStyle.copyWith(fontWeight: FontWeight.w700)'));
    await assertNoDiagnosticsInFile(path);
  }

  static const _appearance = '''
class Appearance {
  const Appearance();
  double get fontSize => 14;
}

class Label''';

  /// [expression] を、UI のファイルの中の `TextStyle` を返す式として置いたコード。
  String _view(String expression, {String members = ''}) =>
      '''
import 'package:flutter/widgets.dart';

const double labelFontSize = 11;
const baseStyle = TextStyle();

class Label extends StatelessWidget {
  const Label({super.key, required this.isSelected, required this.size});

  final bool isSelected;
  final double size;
$members
  @override
  Widget build(BuildContext context) => Text('a', style: $expression);
}
''';
}
