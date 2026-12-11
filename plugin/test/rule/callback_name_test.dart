import 'package:dart_lint/src/rule/callback_name.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(CallbackNameTest);
  });
}

@reflectiveTest
class CallbackNameTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = CallbackName();
    super.setUp();
  }

  Future<void> test_widgetField() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Button extends StatelessWidget {
  const Button({super.key, required this.tapped, required this.onLongPress});

  final void Function() tapped;
  final void Function()? onLongPress;

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'tapped;', reported: 'tapped'),
    ]);
  }

  Future<void> test_widgetAsyncField() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Form extends StatelessWidget {
  const Form({super.key, required this.submit});

  final Future<void> Function(String value) submit;

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'submit;', reported: 'submit'),
    ]);
  }

  Future<void> test_widgetConstructorNamedParameter() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sheet extends StatelessWidget {
  Sheet({super.key, required void Function() closed}) : _onClose = closed;

  final void Function() _onClose;

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'closed})', reported: 'closed'),
    ]);
  }

  Future<void> test_handlerMethod() async {
    const code = '''
class Page {
  void _handleTap() {}

  void _onLongPress() {}

  void handleTap() {}
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_handleTap()', reported: '_handleTap'),
    ]);
  }

  Future<void> test_valueReturningHandlerMethod() async {
    await assertNoDiagnostics('''
class Page {
  bool _handleScroll(int offset) => offset > 0;

  String? _handleValidation(String value) => null;
}
''');
  }

  Future<void> test_valueReturningFunctionsAndNonWidgetClasses() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Field extends StatelessWidget {
  const Field({super.key, required this.validator, required this.builder});

  final String? Function(String value) validator;
  final Widget Function(BuildContext context) builder;

  @override
  Widget build(BuildContext context) => builder(context);
}

class MutationQueue {
  MutationQueue({required this.action});

  final Future<void> Function() action;

  void enqueue({required void Function() task}) {}
}
''');
  }

  Future<void> test_underscoreName() async {
    const code = '''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  Sample({super.key});

  final void Function() _ = () {};

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [lintAt(code, '_ = ', reported: '_')]);
  }
}
