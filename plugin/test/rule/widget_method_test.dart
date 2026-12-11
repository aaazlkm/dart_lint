import 'package:dart_lint/src/rule/widget_method.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(WidgetMethodTest);
  });
}

@reflectiveTest
class WidgetMethodTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = WidgetMethod();
    super.setUp();
  }

  Future<void> test_methodInStatelessWidget() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => _buildHeader();

  Widget _buildHeader() => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_buildHeader() =>', reported: '_buildHeader'),
    ]);
  }

  Future<void> test_typeParameterBoundedByWidget() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => _part(const Placeholder());

  T _part<T extends Widget>(T child) => child;
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_part<T', reported: '_part'),
    ]);
  }

  Future<void> test_getterInState() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sample extends StatefulWidget {
  const Sample({super.key});

  @override
  State<Sample> createState() => _SampleState();
}

class _SampleState extends State<Sample> {
  @override
  Widget build(BuildContext context) => _header;

  Placeholder get _header => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_header =>', reported: '_header'),
    ]);
  }

  Future<void> test_methodPassedToBuilder() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => ItemList(itemBuilder: _buildItem);

  Widget _buildItem(BuildContext context, int index) => const Placeholder();
}

/// モックに ListView.builder が無いので、同じ形の builder を受ける widget を置く。
class ItemList extends StatelessWidget {
  const ItemList({super.key, required this.itemBuilder});

  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) => itemBuilder(context, 0);
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_buildItem(BuildContext', reported: '_buildItem'),
    ]);
  }

  Future<void> test_publicMethodAndOtherClasses() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => const Placeholder();

  String _label() => 'label';
}

class Factory {
  Widget _create() => const Placeholder();

  Widget create() => _create();
}
''');
  }

  Future<void> test_staticDefaultBuilder() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key, this.builder = _defaultBuilder});

  final Widget Function(BuildContext context) builder;

  static Widget _defaultBuilder(BuildContext context) => const Placeholder();

  @override
  Widget build(BuildContext context) => builder(context);
}
''');
  }
}
