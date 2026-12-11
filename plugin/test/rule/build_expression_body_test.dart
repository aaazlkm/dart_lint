import 'package:dart_lint/src/rule/build_expression_body.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(BuildExpressionBodyTest);
  });
}

@reflectiveTest
class BuildExpressionBodyTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = BuildExpressionBody();
    super.setUp();
  }

  Future<void> test_expressionBuilder() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

final builder = LayoutBuilder(
  builder: (context, constraints) => const Placeholder(),
);
''');
  }

  Future<void> test_nullableWidgetBuilderReturningNull() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Holder extends StatelessWidget {
  const Holder({super.key, required this.builder});

  final Widget? Function(BuildContext context) builder;

  @override
  Widget build(BuildContext context) => const Placeholder();
}

final holder = Holder(
  builder: (context) {
    return null;
  },
);
''';
    await assertDiagnostics(code, [
      lintAt(code, 'builder: (context)', reported: 'builder'),
    ]);
  }

  Future<void> test_argumentNotNamedBuilder() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Holder extends StatelessWidget {
  const Holder({super.key, required this.placeholder});

  final Widget Function(BuildContext context) placeholder;

  @override
  Widget build(BuildContext context) => const Placeholder();
}

final holder = Holder(
  placeholder: (context) {
    return const Placeholder();
  },
);
''');
  }

  Future<void> test_blockBuild() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) {
    const title = 'a';
    return const Text(title);
  }
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'build(BuildContext context) {', reported: 'build'),
    ]);
  }

  Future<void> test_expressionBuild() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => const Text('a');
}
''');
  }

  Future<void> test_blockBuilder() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      return const Text('a');
    },
  );
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'builder: (context', reported: 'builder'),
    ]);
  }

  Future<void> test_blockItemBuilderInBlockBuild() async {
    const code = '''
import 'package:flutter/widgets.dart';

class ItemList extends StatelessWidget {
  const ItemList({super.key, required this.itemBuilder});

  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) => itemBuilder(context, 0);
}

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) {
    return ItemList(
      itemBuilder: (context, index) {
        return Text(index.toString());
      },
    );
  }
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'build(BuildContext context) {', reported: 'build'),
      lintAt(code, 'itemBuilder:', reported: 'itemBuilder'),
    ]);
  }

  Future<void> test_builderReturningData() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Prefs {}

class PrefsScope extends StatelessWidget {
  const PrefsScope({super.key, required this.prefsBuilder});

  final Prefs Function() prefsBuilder;

  @override
  Widget build(BuildContext context) => const Placeholder();
}

final scope = PrefsScope(
  prefsBuilder: () {
    return Prefs();
  },
);
''');
  }

  Future<void> test_builderTearOff() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

Widget buildItem(BuildContext context, Object constraints) {
  return const Placeholder();
}

final builder = LayoutBuilder(builder: buildItem);
''');
  }

  Future<void> test_superBuild() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Sample extends StatefulWidget {
  const Sample({super.key});

  @override
  State<Sample> createState() => _SampleState();
}

class _SampleState extends State<Sample> with AutomaticKeepAliveClientMixin {
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return const Placeholder();
  }
}
''');
  }

  Future<void> test_superBuildInClosure() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Base extends StatelessWidget {
  const Base({super.key});

  @override
  Widget build(BuildContext context) => const Placeholder();
}

class Sample extends Base {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (c, _) => super.build(c));
  }
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'build(BuildContext context) {', reported: 'build'),
    ]);
  }

  Future<void> test_builderInPainter() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Painter extends CustomPainter {
  Widget label() => LayoutBuilder(
    builder: (context, constraints) {
      return const Placeholder();
    },
  );
}
''');
  }

  Future<void> test_customPainter() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Painter extends CustomPainter {
  Widget build(BuildContext context) {
    return const Placeholder();
  }
}
''');
  }

  Future<void> test_staticBuild() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Factory {
  static Widget build() {
    return const Placeholder();
  }
}
''');
  }

  Future<void> test_buildReturningAppWidget() async {
    await assertNoDiagnostics('''
class Widget {}

class Sample {
  Widget build(Object context) {
    return Widget();
  }
}
''');
  }

  Future<void> test_outsideLib() async {
    final path = '$testPackageRootPath/test/sample_test.dart';
    newFile(path, '''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) {
    return const Placeholder();
  }
}
''');
    await assertNoDiagnosticsInFile(path);
  }
}
