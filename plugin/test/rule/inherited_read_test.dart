import 'package:dart_lint/src/rule/inherited_read.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/flutter_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(InheritedReadTest);
  });
}

/// アプリ側のテーマ(Provider 経由の `AppTheme.of` と、Theme 経由の `AppTheme.colorScheme`)と、
/// テストで使う InheritedWidget・ViewModel・部品。
const _preamble = '''
import 'package:flutter/material.dart';

class ColorSet {
  Color get primary => const Color(0xFF000000);
}

class AppColorScheme {
  ColorSet get surface => ColorSet();
}

class AppTextTheme {
  TextStyle get style14 => const TextStyle();
}

class AppThemeData {
  AppColorScheme get simpleColorScheme => AppColorScheme();
}

class AppTheme {
  static AppTheme of(BuildContext context) => AppTheme();
  static AppColorScheme colorScheme(BuildContext context) => AppColorScheme();
  AppTextTheme get textTheme => AppTextTheme();
  AppThemeData get themeData => AppThemeData();
}

class EventScope extends InheritedWidget {
  static Color effectiveColorOf(BuildContext context) =>
      const Color(0xFF000000);
}

class ViewModel {
  static ViewModel of(BuildContext context) => ViewModel();
}

class Provider {
  static T of<T>(BuildContext context, {bool listen = true}) =>
      throw '';
}

class Header extends StatelessWidget {
  const Header({super.key, this.theme, this.textTheme});

  final AppTheme? theme;
  final AppTextTheme? textTheme;

  @override
  Widget build(BuildContext context) => const Placeholder();
}

class Button extends StatelessWidget {
  const Button({super.key, required this.onTap});

  final void Function() onTap;

  @override
  Widget build(BuildContext context) => const Placeholder();
}

class PaletteData {
  const PaletteData({this.colorScheme});

  final AppColorScheme? colorScheme;
}

class PaletteTheme extends StatelessWidget {
  const PaletteTheme({super.key, required this.data, required this.child});

  final PaletteData data;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class AppIconThemeData {
  const AppIconThemeData({this.color});

  final Color? color;
}

class AppIconTheme {
  static Widget merge({required AppIconThemeData data, required Widget child}) =>
      child;
}

class SliderTheme extends StatelessWidget {
  const SliderTheme({super.key, required this.data, required this.child});

  final AppThemeData data;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
''';

@reflectiveTest
class InheritedReadTest extends FlutterRuleTest {
  @override
  void setUp() {
    rule = InheritedRead();
    super.setUp();
  }

  Future<void> test_appDefinedMediaQueryInLocal() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart' hide MediaQuery;

class MediaQuery {
  static Object of(BuildContext context) => Object();
}

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) {
    final query = MediaQuery.of(context);
    return Text(query.toString());
  }
}
''');
  }

  Future<void> test_mediaQueryMaybeOf() async {
    final code = _widget(r'''
Widget build(BuildContext context) =>
      Text('${MediaQuery.maybeOf(context)}');''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'MediaQuery.maybeOf(context)',
        messageContainsAll: ['MediaQuery.of'],
      ),
    ]);
  }

  Future<void> test_flutterComponentThemeColor() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) =>
      ColoredBox(color: ChipTheme.of(context).backgroundColor!);'''),
    );
  }

  Future<void> test_flutterThemeColor() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) =>
      ColoredBox(color: Theme.of(context).canvasColor);'''),
    );
  }

  Future<void> test_themeOverrideInsideThemeProvider() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => PaletteTheme(
    data: PaletteData(colorScheme: AppTheme.colorScheme(context)),
    child: const Placeholder(),
  );'''),
    );
  }

  Future<void> test_iconThemeMerge() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => AppIconTheme.merge(
    data: AppIconThemeData(color: AppTheme.colorScheme(context).surface.primary),
    child: const Placeholder(),
  );'''),
    );
  }

  Future<void> test_namedArgumentBeforeContext() async {
    final code = _widget(r'''
Widget build(BuildContext context) {
    final value = Provider.of<int>(listen: true, context);
    return Text('$value');
  }''');
    await assertDiagnostics(code, [
      lintAt(code, 'value = Provider.of<int>(listen: true, context)'),
    ]);
  }

  Future<void> test_localInBuilder() async {
    final code = _widget(r'''
Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      return Text('$theme');
    },
  );''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'theme = Theme.of(context)',
        messageContainsAll: ['local variable'],
      ),
    ]);
  }

  Future<void> test_localInWidgetFunction() async {
    const code = r'''
import 'package:flutter/material.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => buildLabel(context);
}

Widget buildLabel(BuildContext context) {
  final theme = Theme.of(context);
  return Text('$theme');
}
''';
    await assertDiagnostics(code, [lintAt(code, 'theme = Theme.of(context)')]);
  }

  Future<void> test_paintingInUiFile() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) => const Placeholder();
}

class Painter extends CustomPainter {
  Painter(this.context);

  final BuildContext context;
  late final double width = MediaQuery.of(context).size.width;

  void paint() {
    MediaQuery.of(context).toString();
  }
}
''');
  }

  Future<void> test_mediaQueryOfInPageOnce() async {
    final path = '$testPackageLibPath/ui/page/home/home_page.dart';
    const code = '''
import 'package:flutter/widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) =>
      Text(MediaQuery.of(context).size.toString());
}
''';
    newFile(path, code);
    await assertDiagnosticsInFile(path, [
      lintAt(code, 'MediaQuery.of(context)', messageContainsAll: ['page view']),
    ]);
  }

  Future<void> test_themeInLocal() async {
    final code = _widget('''
Widget build(BuildContext context) {
    final textTheme = AppTheme.of(context).textTheme;
    return Text('a', style: textTheme.style14);
  }''');
    await assertDiagnostics(code, [
      lintAt(code, 'textTheme = AppTheme.of(context).textTheme'),
    ]);
  }

  Future<void> test_flutterThemeInLocal() async {
    final code = _widget(r'''
Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text('$theme');
  }''');
    await assertDiagnostics(code, [lintAt(code, 'theme = Theme.of(context)')]);
  }

  Future<void> test_mediaQueryOfInLocal() async {
    final code = _widget(r'''
Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return Text('$width');
  }''');
    await assertDiagnostics(code, [
      lintAt(code, 'width = MediaQuery.of(context).size.width'),
      lintAt(code, 'MediaQuery.of(context)'),
    ]);
  }

  Future<void> test_inheritedWidgetInLocal() async {
    final code = _widget(r'''
Widget build(BuildContext context) {
    final color = EventScope.effectiveColorOf(context);
    return Text('$color');
  }''');
    await assertDiagnostics(code, [
      lintAt(code, 'color = EventScope.effectiveColorOf(context)'),
    ]);
  }

  Future<void> test_operationsInLocal() async {
    await assertNoDiagnostics(
      _widget(r'''
Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final viewModel = ViewModel.of(context);
    final value = Provider.of<int>(context, listen: false);
    return Text('$navigator $viewModel $value');
  }'''),
    );
  }

  Future<void> test_providerListenInLocal() async {
    final code = _widget(r'''
Widget build(BuildContext context) {
    final value = Provider.of<int>(context);
    return Text('$value');
  }''');
    await assertDiagnostics(code, [
      lintAt(code, 'value = Provider.of<int>(context)'),
    ]);
  }

  Future<void> test_readInExpression() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => ColoredBox(
    color: AppTheme.colorScheme(context).surface.primary,
    child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
  );'''),
    );
  }

  Future<void> test_widgetInLocal() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) {
    final box = ColoredBox(color: AppTheme.colorScheme(context).surface.primary);
    return SliderTheme(data: AppTheme.of(context).themeData, child: box);
  }'''),
    );
  }

  Future<void> test_readInEventCallback() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => Button(
    onTap: () {
      final size = MediaQuery.sizeOf(context);
      size.width;
    },
  );'''),
    );
  }

  Future<void> test_passThemeToChild() async {
    final code = _widget('''
Widget build(BuildContext context) => Header(
    theme: AppTheme.of(context),
    textTheme: AppTheme.of(context).textTheme,
  );''');
    await assertDiagnostics(code, [
      lintAt(code, 'AppTheme.of(context),', reported: 'AppTheme.of(context)'),
      lintAt(
        code,
        'AppTheme.of(context).textTheme,',
        reported: 'AppTheme.of(context).textTheme',
      ),
    ]);
  }

  Future<void> test_colorFromProviderTheme() async {
    final code = _widget('''
Widget build(BuildContext context) => ColoredBox(
    color: AppTheme.of(context).themeData.simpleColorScheme.surface.primary,
  );''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'AppTheme.of(context)',
        messageContainsAll: ['colors from'],
      ),
    ]);
  }

  Future<void> test_fieldInitializerAndAssignment() async {
    const code =
        '''
$_preamble
class Sample extends StatefulWidget {
  const Sample({super.key});

  @override
  State<Sample> createState() => _SampleState();
}

class _SampleState extends State<Sample> {
  late AppTheme _theme;
  late final double _width = MediaQuery.sizeOf(context).width;

  void didChangeDependencies() {
    _theme = AppTheme.of(context);
  }

  @override
  Widget build(BuildContext context) => const Placeholder();
}
''';
    await assertDiagnostics(code, [
      lintAt(code, '_width = MediaQuery.sizeOf(context).width'),
      lintAt(code, '_theme = AppTheme.of(context)'),
    ]);
  }

  Future<void> test_appDefinedMediaQuery() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart' hide MediaQuery;

class MediaQuery {
  static Object of(BuildContext context) => Object();
}

class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  Widget build(BuildContext context) =>
      Text(MediaQuery.of(context).toString());
}
''');
  }

  Future<void> test_mediaQueryInPage() async {
    final path = '$testPackageLibPath/ui/page/home/home_page.dart';
    const code = '''
import 'package:flutter/widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.paddingOf(context).bottom);
}
''';
    newFile(path, code);
    await assertDiagnosticsInFile(path, [
      lintAt(code, 'MediaQuery.paddingOf(context)'),
    ]);
  }

  Future<void> test_mediaQueryInComponent() async {
    final path = '$testPackageLibPath/ui/widget/bottom_space.dart';
    newFile(path, '''
import 'package:flutter/widgets.dart';

class BottomSpace extends StatelessWidget {
  const BottomSpace({super.key});

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.paddingOf(context).bottom);
}
''');
    await assertNoDiagnosticsInFile(path);
  }

  Future<void> test_customPainter() async {
    await assertNoDiagnostics('''
import 'package:flutter/widgets.dart';

class Painter extends CustomPainter {
  Painter(BuildContext context) : _width = 0 {
    final size = MediaQuery.of(context);
    size.toString();
  }

  final double _width;
}
''');
  }

  Future<void> test_outsideLib() async {
    final path = '$testPackageRootPath/test/sample_test.dart';
    newFile(
      path,
      _widget(r'''
Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text('$theme');
  }'''),
    );
    await assertNoDiagnosticsInFile(path);
  }

  Future<void> test_themeObjectToChildOfTheme() async {
    final code = _widget('''
Widget build(BuildContext context) => Theme(
    data: Theme.of(context),
    child: Header(theme: AppTheme.of(context)),
  );''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'AppTheme.of(context)',
        messageContainsAll: ["'AppTheme' to 'theme'"],
      ),
    ]);
  }

  Future<void> test_themeObjectToFrameworkWidget() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) =>
      MaterialApp(theme: Theme.of(context), home: const Placeholder());'''),
    );
  }

  Future<void> test_themeObjectToFunction() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) =>
      Text(formatLabel(theme: AppTheme.of(context)));''').replaceFirst(
        'class Sample',
        "String formatLabel({required AppTheme theme}) => '';\n\nclass Sample",
      ),
    );
  }

  Future<void> test_parenthesizedLocal() async {
    final code = _widget(r'''
Widget build(BuildContext context) {
    final theme = (Theme.of(context));
    return Text('$theme');
  }''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'theme = (Theme.of(context))',
        messageContainsAll: ['local variable'],
      ),
    ]);
  }

  Future<void> test_localAssignedLater() async {
    final code = _widget(r'''
Widget build(BuildContext context) {
    late final ThemeData theme;
    theme = Theme.of(context);
    return Text('$theme');
  }''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'theme = Theme.of(context)',
        messageContainsAll: ['local variable'],
      ),
    ]);
  }

  Future<void> test_assignmentToOtherObject() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => Button(
    onTap: () {
      holder.value = MediaQuery.sizeOf(context);
      lastSize = MediaQuery.sizeOf(context);
    },
  );''').replaceFirst('class Sample', '''
class Holder {
  Object? value;
}

final holder = Holder();
Object? lastSize;

class Sample'''),
    );
  }

  Future<void> test_inheritedThemeWithoutColorScheme() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) =>
      ColoredBox(color: ChartTheme.of(context).lineColor);''').replaceFirst(
        'class Sample',
        '''
class ChartTheme extends InheritedWidget {
  static ChartTheme of(BuildContext context) => throw '';
  Color get lineColor => const Color(0xFF000000);
}

class Sample''',
      ),
    );
  }

  Future<void> test_providerThemeInPainter() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => const Placeholder();''').replaceFirst(
        'class Sample',
        '''
class Painter extends CustomPainter {
  Painter(BuildContext context)
    : color = AppTheme.of(context).themeData.simpleColorScheme,
      header = Header(theme: AppTheme.of(context));

  final AppColorScheme color;
  final Header header;
}

class Sample''',
      ),
    );
  }

  Future<void> test_mediaQueryWrapperInPage() async {
    final path = '$testPackageLibPath/ui/page/home/home_page.dart';
    newFile(path, '''
import 'package:flutter/widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withNoTextScaling(child: const Placeholder());
}
''');
    await assertNoDiagnosticsInFile(path);
  }

  Future<void> test_mediaQueryOfInMediaQueryData() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(),
    child: const Placeholder(),
  );'''),
    );
  }

  Future<void> test_mediaQueryMaybeOfInMediaQueryData() async {
    await assertNoDiagnostics(
      _widget('''
Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.maybeOf(context)?.copyWith() ??
        const MediaQueryData(),
    child: const Placeholder(),
  );'''),
    );
  }

  Future<void> test_mediaQueryDataInPage() async {
    final path = '$testPackageLibPath/ui/page/home/home_page.dart';
    newFile(path, '''
import 'package:flutter/widgets.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(),
    child: const Placeholder(),
  );
}
''');
    await assertNoDiagnosticsInFile(path);
  }

  Future<void> test_mediaQueryDataByDotShorthand() async {
    final code =
        _widget('''
Widget build(BuildContext context) => wrap(context);''').replaceFirst(
          'class Sample',
          '''
MediaQuery wrap(BuildContext context) =>
    .new(data: MediaQuery.of(context).copyWith(), child: const Placeholder());

class Sample''',
        );
    await assertNoDiagnostics(code);
  }

  /// data: の中は値の使い道によらず、式全体を対象外にする(Theme(data:) と同じ)。
  Future<void> test_nestedArgumentOfMediaQueryDataInPage() async {
    final path = '$testPackageLibPath/ui/page/home/home_page.dart';
    const code = '''
import 'package:flutter/widgets.dart';

class Wrapper {
  const Wrapper({required this.value});

  final MediaQueryData value;
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: Wrapper(value: MediaQuery.of(context)).value,
    child: const Placeholder(),
  );
}
''';
    newFile(path, code);
    await assertNoDiagnosticsInFile(path);
  }

  /// data: の中は値の使い道によらず、式全体を対象外にする(Theme(data:) と同じ)。
  Future<void> test_nestedArgumentOfMediaQueryData() async {
    final code =
        _widget('''
Widget build(BuildContext context) => MediaQuery(
    data: Wrapper(value: MediaQuery.of(context)).data,
    child: const Placeholder(),
  );''').replaceFirst('class Sample', '''
class Wrapper {
  const Wrapper({required this.value});

  final MediaQueryData value;

  MediaQueryData get data => value;
}

class Sample''');
    await assertNoDiagnostics(code);
  }

  Future<void> test_mediaQueryOfInMediaQueryChild() async {
    final code = _widget('''
Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(),
    child: Builder(
      builder: (context) => Text(MediaQuery.of(context).toString()),
    ),
  );''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'MediaQuery.of(context)',
        messageContainsAll: ['MediaQuery.of'],
      ),
    ]);
  }

  Future<void> test_mediaQueryOfInClosureInMediaQueryData() async {
    final code = _widget('''
Widget build(BuildContext context) => MediaQuery(
    data: (() => MediaQuery.of(context))(),
    child: const Placeholder(),
  );''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'MediaQuery.of(context)',
        messageContainsAll: ['MediaQuery.of'],
      ),
    ]);
  }

  Future<void> test_mediaQueryOfInOtherWidgetData() async {
    final code =
        _widget('''
Widget build(BuildContext context) => DataBox(
    data: MediaQuery.of(context),
  );''').replaceFirst('class Sample', '''
class DataBox extends StatelessWidget {
  const DataBox({super.key, required this.data});

  final MediaQueryData data;

  @override
  Widget build(BuildContext context) => const Placeholder();
}

class Sample''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'MediaQuery.of(context)',
        messageContainsAll: ['MediaQuery.of'],
      ),
    ]);
  }

  Future<void> test_mediaQueryOfInMediaQueryDataViaLocal() async {
    final code = _widget('''
Widget build(BuildContext context) {
    final query = MediaQuery.of(context);
    return MediaQuery(data: query.copyWith(), child: const Placeholder());
  }''');
    await assertDiagnostics(code, [
      lintAt(code, 'query = MediaQuery.of(context)'),
      lintAt(
        code,
        'MediaQuery.of(context)',
        messageContainsAll: ['MediaQuery.of'],
      ),
    ]);
  }

  Future<void> test_localInWidgetClosure() async {
    final code = _widget(r'''
Widget build(BuildContext context) => Column(
    children: [1, 2].map<Widget>((item) {
      final theme = Theme.of(context);
      return Text('$theme');
    }).toList(),
  );''');
    await assertDiagnostics(code, [
      lintAt(
        code,
        'theme = Theme.of(context)',
        messageContainsAll: ['local variable'],
      ),
    ]);
  }

  Future<void> test_contextTypeParameter() async {
    final code =
        _widget('''
Widget build(BuildContext context) => label(context);''').replaceFirst(
          'class Sample',
          r'''
Widget label<C extends BuildContext>(C context) {
  final theme = Theme.of(context);
  return Text('$theme');
}

class Sample''',
        );
    await assertDiagnostics(code, [
      lintAt(
        code,
        'theme = Theme.of(context)',
        messageContainsAll: ['local variable'],
      ),
    ]);
  }

  /// [build] を本体にした StatelessWidget を、[_preamble] の後ろに置いたコード。
  String _widget(String build) =>
      '''
$_preamble
class Sample extends StatelessWidget {
  const Sample({super.key});

  @override
  $build
}
''';
}
