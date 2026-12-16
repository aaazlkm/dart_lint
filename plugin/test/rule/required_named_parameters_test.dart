import 'package:dart_lint/src/rule/required_named_parameters.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(RequiredNamedParametersTest);
  });
}

@reflectiveTest
class RequiredNamedParametersTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = RequiredNamedParameters();
    super.setUp();
  }

  Future<void> test_staticMethodMixingPositional() async {
    const code = '''
class Converter {
  static int convert(String rule, int offset, {required bool isAllDay}) => 0;
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'String rule', messageContainsAll: ["'rule'"]),
    ]);
  }

  Future<void> test_allRequiredNamed() async {
    await assertNoDiagnostics('''
class Converter {
  static int convert({
    required String rule,
    required int offset,
    required bool isAllDay,
  }) => 0;
}
''');
  }

  Future<void> test_positionalWithOptionalNamed() async {
    await assertNoDiagnostics('''
int convert(String rule, {bool isAllDay = false, int? offset}) => 0;
''');
  }

  Future<void> test_positionalOnly() async {
    await assertNoDiagnostics('''
int convert(String rule, [int offset = 0]) => 0;
''');
  }

  Future<void> test_topLevelFunction() async {
    const code = '''
int convert(String rule, {required bool isAllDay, int? offset}) => 0;
''';
    await assertDiagnostics(code, [lintAt(code, 'String rule')]);
  }

  Future<void> test_localFunction() async {
    const code = '''
void run() {
  int convert(String rule, {required bool isAllDay}) => 0;
  convert('a', isAllDay: true);
}
''';
    await assertDiagnostics(code, [lintAt(code, 'String rule')]);
  }

  Future<void> test_instanceMethod() async {
    const code = '''
class Converter {
  int convert(String rule, {required bool isAllDay}) => 0;
}
''';
    await assertDiagnostics(code, [lintAt(code, 'String rule')]);
  }

  Future<void> test_constructor() async {
    const code = '''
class Range {
  const Range(this.start, {required this.end});

  final int start;
  final int end;
}
''';
    await assertDiagnostics(code, [lintAt(code, 'this.start')]);
  }

  Future<void> test_namedConstructorAndFactory() async {
    const code = '''
class Range {
  const Range.of(int start, {required int end}) : this._(start, end);

  factory Range.from(int start, {required int end}) => Range._(start, end);

  const Range._(this.start, this.end);

  final int start;
  final int end;
}
''';
    await assertDiagnostics(code, [
      lintAt(code, 'int start, {required int end}) :', reported: 'int start'),
      lintAt(code, 'int start, {required int end}) =>', reported: 'int start'),
    ]);
  }

  /// 直すのは基底の宣言で、@override の側は基底に合わせるしかない。
  Future<void> test_overrideMethod() async {
    const code = '''
abstract class Base {
  int convert(String rule, {required bool isAllDay});
}

class Converter extends Base {
  @override
  int convert(String rule, {required bool isAllDay}) => 0;
}
''';
    await assertDiagnostics(code, [lintAt(code, 'String rule')]);
  }

  Future<void> test_closure() async {
    await assertNoDiagnostics('''
typedef Convert = int Function(String rule, {required bool isAllDay});

final Convert convert = (rule, {required isAllDay}) => 0;
''');
  }
}
