import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import 'package:dart_lint/src/flutter_type.dart';
import 'package:dart_lint/src/flutter_ui.dart';

/// InheritedWidget の値を、使う widget が自分の context で、使う式の中で読ませるルール。
///
/// 読む場所が使う場所と離れると、どの widget がどの値に依存しているかが見えなくなり、
/// 依存していない widget まで作り直される。次のものを報告する。
///
/// - `MediaQuery.of(context)`(項目別の `sizeOf` / `paddingOf` などで読む)
/// - ページの View(`lib/ui/page/` の下)での MediaQuery の読み取り
/// - 読み取りの結果そのものを入れるローカル変数(view の関数の中だけ)とフィールド
/// - テーマのオブジェクトを子の引数で渡すもの
/// - Provider 経由のテーマ(`AppTheme.of(context)`)から色を読むもの
///
/// イベントのコールバックの中でローカル変数に入れるもの、操作のために取るもの(`Navigator.of` など)、
/// 描画を受け持つクラスの中、テーマを差し込む widget(`Theme(data: ...)`、`MaterialApp(theme: ...)`)の
/// 引数、子に MediaQuery を配り直す `MediaQuery(data: ...)` の引数は対象にしない。
///
/// 問題ごとにコードを分けるが、名前はすべて `inherited_read` なので、
/// `// ignore: dart_lint/inherited_read` 1 つでどれも無視できる。
class InheritedRead extends MultiAnalysisRule {
  InheritedRead()
    : super(
        name: 'inherited_read',
        description:
            'Read inherited values in the expression that uses them, '
            "with the using widget's own context.",
      );

  static const LintCode mediaQueryOf = LintCode(
    'inherited_read',
    "Don't use 'MediaQuery.of(context)'.",
    correctionMessage: 'Read the property you need with MediaQuery.paddingOf, sizeOf and so on.',
    severity: DiagnosticSeverity.WARNING,
    uniqueName: 'LintCode.inherited_read_media_query_of',
  );

  static const LintCode mediaQueryInPage = LintCode(
    'inherited_read',
    "Don't read MediaQuery in a page view.",
    correctionMessage:
        'Leave insets and the screen size to components '
        '(kit widgets, SafeArea, slivers).',
    severity: DiagnosticSeverity.WARNING,
    uniqueName: 'LintCode.inherited_read_media_query_in_page',
  );

  static const LintCode localVariable = LintCode(
    'inherited_read',
    "Don't keep '{0}' in a local variable.",
    correctionMessage: 'Read it in the expression that uses it.',
    severity: DiagnosticSeverity.WARNING,
    uniqueName: 'LintCode.inherited_read_local_variable',
  );

  static const LintCode field = LintCode(
    'inherited_read',
    "Don't keep '{0}' in a field.",
    correctionMessage: "Read it in the expression that uses it, with the using widget's own context.",
    severity: DiagnosticSeverity.WARNING,
    uniqueName: 'LintCode.inherited_read_field',
  );

  static const LintCode themeObjectArgument = LintCode(
    'inherited_read',
    "Don't pass the theme object '{0}' to '{1}'.",
    correctionMessage: 'Let the child read it with its own context.',
    severity: DiagnosticSeverity.WARNING,
    uniqueName: 'LintCode.inherited_read_theme_object_argument',
  );

  static const LintCode providerThemeColor = LintCode(
    'inherited_read',
    "Don't read colors from '{0}.of(context)'.",
    correctionMessage:
        "Read them with '{0}.colorScheme(context)', which goes through Theme "
        'and interpolates on theme changes.',
    severity: DiagnosticSeverity.WARNING,
    uniqueName: 'LintCode.inherited_read_provider_theme_color',
  );

  @override
  List<DiagnosticCode> get diagnosticCodes => const [
    mediaQueryOf,
    mediaQueryInPage,
    localVariable,
    field,
    themeObjectArgument,
    providerThemeColor,
  ];

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry
      ..addMethodInvocation(this, visitor)
      ..addVariableDeclaration(this, visitor)
      ..addAssignmentExpression(this, visitor)
      ..addNamedArgument(this, visitor);
  }
}

/// 操作のために取るもの(値への依存を作らない)。
const _operationClasses = {
  'Navigator',
  'ScaffoldMessenger',
  'ModalRoute',
  'Scrollable',
  'Overlay',
  'FocusScope',
  'Focus',
  'Router',
  'PrimaryScrollController',
};

/// InheritedWidget を継承せずに `of` で値を読むもの(provider の `Provider`、kit の `ContentPadding`)。
/// それ以外(`MediaQuery`、`Directionality` など)は InheritedWidget のサブクラスとして型で見る。
const _readClasses = {'Provider', 'ContentPadding'};

/// テーマのクラス(どのメソッドで読んでも読み取りとみなす)。アプリと kit の
/// テーマ(`AppTheme`、`SPMetrics` など)も含めるため、名前で見る。
final _themeClass = RegExp(r'(Theme|Metrics|Springs|Style|ColorScheme)$');

/// 子に渡してはいけないテーマのオブジェクトの型。
final _themeObjectType = RegExp(
  r'(Theme|ThemeData|ColorScheme|TextTheme|Metrics|Springs)$',
);

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final MultiAnalysisRule rule;
  final RuleContext context;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final owner = FlutterUi.staticCallClass(node);
    if (owner == null || !_isTarget(node)) return;
    if (FlutterType.isMediaQuery(owner) &&
        _readsContext(node) &&
        !_isInMediaQueryData(node)) {
      if (_isPage) {
        _report(node, InheritedRead.mediaQueryInPage);
      } else if (const {'of', 'maybeOf'}.contains(node.methodName.name)) {
        _report(node, InheritedRead.mediaQueryOf);
      }
    }
    if (_isProviderTheme(node, owner)) {
      final (_, names) = FlutterUi.outerChain(node);
      if (names.any((name) => name.toLowerCase().contains('color'))) {
        _report(
          node,
          InheritedRead.providerThemeColor,
          arguments: [owner.name ?? ''],
        );
      }
    }
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final initializer = node.initializer;
    if (initializer == null || !_isTarget(node)) return;
    final read = _readValue(initializer);
    if (read == null) return;
    switch (node.parent?.parent) {
      case FieldDeclaration():
        _report(node, InheritedRead.field, arguments: [read.toSource()]);
      case VariableDeclarationStatement() when _isInViewCode(node):
        _report(
          node,
          InheritedRead.localVariable,
          arguments: [read.toSource()],
        );
    }
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final code = switch (node.writeElement) {
      LocalVariableElement() when _isInViewCode(node) =>
        InheritedRead.localVariable,
      _ when _isOwnField(node) => InheritedRead.field,
      _ => null,
    };
    if (code == null || !_isTarget(node)) return;
    final read = _readValue(node.rightHandSide);
    if (read == null) return;
    _report(node, code, arguments: [read.toSource()]);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    final value = node.argumentExpression;
    final type = value.staticType;
    if (type is! InterfaceType) return;
    if (!_themeObjectType.hasMatch(type.element.name ?? '')) return;
    if (FlutterType.isWidget(type.element) || !_isChildWidget(node)) return;
    if (!_isTarget(node) || _findRead(value) == null) return;
    _report(
      value,
      InheritedRead.themeObjectArgument,
      arguments: [type.element.name ?? '', node.name.lexeme],
    );
  }

  bool get _isPage {
    final root = context.package?.root.path;
    final path = (context.currentUnit ?? context.definingUnit).file.path;
    if (root == null || !path.startsWith(root)) return false;
    final relative = path.substring(root.length).replaceAll(r'\', '/');
    return relative.startsWith('/lib/ui/page/');
  }

  /// `lib/` の下の UI のファイル(テーマを組み立てるだけのファイルは除く)で、描画を受け持つクラスの外。
  bool _isTarget(AstNode node) =>
      context.isInLibDir &&
      FlutterUi.isUiUnit(node) &&
      !FlutterUi.isInPainting(node);

  void _report(
    AstNode node,
    LintCode code, {
    List<Object> arguments = const [],
  }) => rule.reportAtNode(node, diagnosticCode: code, arguments: arguments);
}

/// [node] が view の関数(build と builder)か、Widget を返すメソッド・関数の中にあるか。
/// イベントのコールバック(`onTap: () { ... }`)の中は、その時点の値を 1 回使うだけなので含めない。
bool _isInViewCode(AstNode node) {
  final owner = node.thisOrAncestorMatching(
    (n) =>
        n is FunctionExpression ||
        n is MethodDeclaration ||
        n is FunctionDeclaration,
  );
  return switch (owner) {
    FunctionExpression(parent: FunctionDeclaration(:final declaredFragment)) =>
      FlutterType.isWidgetType(declaredFragment?.element.returnType),
    // `builder:` に渡すものと、`items.map<Widget>((item) { ... })` のように widget を返すもの。
    FunctionExpression(:final staticType) =>
      FlutterUi.isWidgetBuilder(owner) ||
          (staticType is FunctionType &&
              FlutterType.isWidgetType(staticType.returnType)),
    MethodDeclaration(:final declaredFragment) => FlutterType.isWidgetType(
      declaredFragment?.element.returnType,
    ),
    _ => false,
  };
}

/// [node] が `MediaQuery(data: ...)` の `data:` の値を作る式の中にあるか(深さによらない)。
/// 子に MediaQuery を配り直すときはすべての項目を引き継ぐため、`MediaQuery.of` で読むしかなく、
/// `copyWith` に渡す項目(`textScaler: MediaQuery.textScalerOf(context).clamp(...)` など)も配り直す
/// 値の一部になる。値の使い道までは見ず、`Theme(data: ...)` と同じく引数の式全体を対象外にする。
/// ページの View でも同じ: 配り直しは inset や画面サイズをページで扱うことではない。
/// 関数式の中はその場で配り直す値ではないので含めない。
bool _isInMediaQueryData(AstNode node) => switch (node.thisOrAncestorMatching(
  (n) => n is FunctionExpression || _isMediaQueryData(n),
)) {
  // MediaQuery の data: の中。
  NamedArgument() => true,
  // 関数式の中(その外側の data: までは見ない)か、data: の外。
  _ => false,
};

/// `MediaQuery(data: ...)` と、ドット省略記法の `.new(data: ...)` の `data:`。
bool _isMediaQueryData(AstNode node) => switch (node) {
  NamedArgument(
    :final name,
    parent: ArgumentList(
      parent: InstanceCreationExpression(
            staticType: final InterfaceType type,
          ) ||
          DotShorthandConstructorInvocation(
            staticType: final InterfaceType type,
          ),
    ),
  ) =>
    name.lexeme == 'data' && FlutterType.isMediaQuery(type.element),
  _ => false,
};

/// `AppTheme.of(context)` / `SPTheme.of(context)` のような、アプリと kit が Provider 経由で
/// 渡すテーマ。色の読み方として案内する static の `colorScheme(context)` を持つものに限る。
bool _isProviderTheme(MethodInvocation node, InterfaceElement owner) =>
    node.methodName.name == 'of' &&
    (owner.name ?? '').endsWith('Theme') &&
    (owner.getMethod('colorScheme')?.isStatic ?? false);

/// [node] が子の widget を作る引数か。テーマを差し込む widget(Flutter と material_ui の
/// widget、名前が `Theme` で終わる widget)の引数と、widget を作らない呼び出しの引数は含めない。
bool _isChildWidget(NamedArgument node) {
  final receiver = switch (node.parent?.parent) {
    InstanceCreationExpression(staticType: final InterfaceType type)
        when FlutterType.isWidget(type.element) =>
      type.element,
    final MethodInvocation call
        when FlutterType.isWidgetType(call.staticType) =>
      FlutterUi.staticCallClass(call),
    _ => null,
  };
  if (receiver == null) return false;
  return !(FlutterType.isFrameworkClass(receiver) ||
      (receiver.name ?? '').endsWith('Theme'));
}

/// [node] が、自分のクラス(暗黙の `this` か `this.`)のインスタンスのフィールドへの代入か。
bool _isOwnField(AssignmentExpression node) {
  final isThis = switch (node.leftHandSide) {
    SimpleIdentifier() => true,
    PropertyAccess(:final target) => target is ThisExpression,
    _ => false,
  };
  return isThis &&
      switch (node.writeElement) {
        PropertyAccessorElement(:final variable) =>
          !variable.isStatic && variable is FieldElement,
        _ => false,
      };
}

/// 式の値そのものが読み取りの結果(`Theme.of(context).textTheme` など)なら、その読み取り。
/// widget を組み立てる式の中で読んでいるだけのもの(`Icon(color: Theme.of(context)...)`)は含めない。
MethodInvocation? _readValue(Expression expression) {
  final read = _findRead(expression);
  if (read == null) return null;
  final (outer, _) = FlutterUi.outerChain(read);
  return outer.unParenthesized == expression.unParenthesized ? read : null;
}

/// 式の中の、InheritedWidget の値を読む呼び出し(入れ子の関数式の中は見ない)。
MethodInvocation? _findRead(Expression expression) {
  final finder = _ReadFinder();
  expression.accept(finder);
  return finder.readInvocation;
}

class _ReadFinder extends RecursiveAstVisitor<void> {
  MethodInvocation? readInvocation;

  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (readInvocation == null && _isInheritedRead(node)) readInvocation = node;
    super.visitMethodInvocation(node);
  }
}

/// `Xxx.of(context)` のような、context から InheritedWidget の値を読む静的な呼び出しか。
bool _isInheritedRead(MethodInvocation node) {
  final owner = FlutterUi.staticCallClass(node);
  final name = owner?.name;
  if (owner == null || name == null || _operationClasses.contains(name)) {
    return false;
  }
  if (!_readsContext(node)) return false;
  if (name == 'Provider' && _isListenFalse(node.argumentList)) return false;
  if (_themeClass.hasMatch(name)) return true;
  final method = node.methodName.name;
  final isOf = method == 'of' || method == 'maybeOf' || method.endsWith('Of');
  return isOf &&
      (_readClasses.contains(name) || FlutterType.isInheritedWidget(owner));
}

/// 最初の位置引数が `BuildContext` か(`MediaQuery.withNoTextScaling(child: ...)` のように
/// context から読まないものは含めない)。
bool _readsContext(MethodInvocation node) {
  final context = node.argumentList.arguments
      .where((argument) => argument is! NamedArgument)
      .firstOrNull;
  return FlutterType.isBuildContextType(context?.argumentExpression.staticType);
}

bool _isListenFalse(ArgumentList arguments) => arguments.arguments.any(
  (argument) =>
      argument is NamedArgument &&
      argument.name.lexeme == 'listen' &&
      argument.argumentExpression is BooleanLiteral &&
      !(argument.argumentExpression as BooleanLiteral).value,
);
