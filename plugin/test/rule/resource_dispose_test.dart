import 'package:dart_lint/src/rule/resource_dispose.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(ResourceDisposeTest);
  });
}

@reflectiveTest
class ResourceDisposeTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = ResourceDispose();
    super.setUp();
  }

  /// テストのコードで使う、`dispose()` を持つ型と StatefulWidget。
  static const _prelude = '''
import 'package:flutter/widgets.dart';

class Controller {
  void dispose() {}
}

class Sample extends StatefulWidget {
  const Sample({super.key, required this.controller});

  final Controller controller;

  @override
  State<Sample> createState() => _SampleState();
}
''';

  Future<void> test_notDisposed() async {
    const code =
        '''
$_prelude
class _SampleState extends State<Sample> {
  final _controller = Controller();

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_controller = Controller()', reported: '_controller'),
    ]);
  }

  Future<void> test_timerAssignedInInitStateNotCancelled() async {
    const code =
        '''
import 'dart:async';
$_prelude
class _SampleState extends State<Sample> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 1), () {});
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_timer;', reported: '_timer'),
    ]);
  }

  Future<void> test_released() async {
    // Timer.cancel() の確認は、モックの Timer に cancel が無いので省く(dispose と同じ経路)。
    await assertNoDiagnostics('''
$_prelude
class _SampleState extends State<Sample> {
  final _controller = Controller();
  late final Controller _other;
  Controller? _optional;
  Controller? _asserted;

  @override
  void initState() {
    super.initState();
    _other = Controller();
    _optional = Controller();
    _asserted = Controller();
  }

  @override
  void dispose() {
    _controller.dispose();
    this._other.dispose();
    _optional?.dispose();
    _asserted!.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''');
  }

  Future<void> test_receivedFromWidget() async {
    await assertNoDiagnostics('''
$_prelude
class _SampleState extends State<Sample> {
  late final Controller _controller = widget.controller;

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''');
  }

  Future<void> test_releasedWithWrongMethod() async {
    const code =
        '''
$_prelude
class _SampleState extends State<Sample> {
  final _controller = Controller();

  @override
  void dispose() {
    _controller.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}

extension on Controller {
  void cancel() {}
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_controller = Controller()', reported: '_controller'),
    ]);
  }

  Future<void> test_assignedToAnotherInstance() async {
    await assertNoDiagnostics('''
$_prelude
class _SampleState extends State<Sample> {
  Controller? _controller;

  void copyTo(_SampleState other) {
    other._controller = Controller();
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''');
  }

  Future<void> test_staticField() async {
    await assertNoDiagnostics('''
$_prelude
class _SampleState extends State<Sample> {
  static final _shared = Controller();

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''');
  }

  Future<void> test_releasedInHelper() async {
    await assertNoDiagnostics('''
$_prelude
class _SampleState extends State<Sample> {
  final _controller = Controller();

  @override
  void dispose() {
    _releaseAll();
    super.dispose();
  }

  void _releaseAll() => this._releaseController();

  void _releaseController() {
    _controller.dispose();
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''');
  }

  Future<void> test_releasedOnlyInClosure() async {
    const code =
        '''
$_prelude
class _SampleState extends State<Sample> {
  final _controller = Controller();

  @override
  void dispose() {
    // 渡した先で呼ばれるとは限らないので、破棄として数えない。
    _later(() => _controller.dispose());
    super.dispose();
  }

  void _later(void Function() callback) {}

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_controller = Controller()', reported: '_controller'),
    ]);
  }

  Future<void> test_releasedThenOtherMethod() async {
    await assertNoDiagnostics('''
$_prelude
class _SampleState extends State<Sample> {
  final _controller = Controller();

  @override
  void dispose() {
    _controller.dispose();
    _controller.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}

extension on Controller {
  void cancel() {}
}
''');
  }

  Future<void> test_createdInInitializerList() async {
    const code =
        '''
$_prelude
class _SampleState extends State<Sample> {
  _SampleState() : _controller = Controller();

  final Controller _controller;

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_controller;', reported: '_controller'),
    ]);
  }

  Future<void> test_createdWithDotShorthand() async {
    const code =
        '''
$_prelude
class _SampleState extends State<Sample> {
  final Controller _controller = .new();

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_controller = .new()', reported: '_controller'),
    ]);
  }

  Future<void> test_createdThroughThisCascade() async {
    const code =
        '''
$_prelude
class _SampleState extends State<Sample> {
  Controller? _controller;

  @override
  void initState() {
    super.initState();
    this.._controller = Controller();
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_controller;', reported: '_controller'),
    ]);
  }
}
