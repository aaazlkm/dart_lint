import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import 'package:dart_lint/src/flutter_type.dart';

/// テーマの定義の外に色のリテラルを書かせないルール。
///
/// 色の値はテーマ(`ThemeExtension` を実装するクラスを含むファイル)だけに置く。
/// 部品やページがどの色を使うかは、テーマの色から `style/` のクラスで組み立てる。
/// 半透明の黒や白も、テーマで揃えるために対象にする。
class ColorLiteral extends AnalysisRule {
  ColorLiteral()
    : super(
        name: 'color_literal',
        description:
            'Do not write color literals outside the theme; '
            'take colors from the theme.',
      );

  static const LintCode code = LintCode(
    'color_literal',
    "Don't write a color literal outside the theme.",
    correctionMessage: 'Define the color in the theme (a ThemeExtension) and read it from there.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this, context);
    registry
      ..addInstanceCreationExpression(this, visitor)
      ..addDotShorthandConstructorInvocation(this, visitor)
      ..addSimpleIdentifier(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final AnalysisRule rule;
  final RuleContext context;

  /// 1 つのファイルの判定を、そのファイルの中の式ごとにやり直さないためのキャッシュ。
  final Expando<bool> _isTargetUnit = Expando();

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) =>
      _checkCreation(node, node.constructorName.name?.name, node.argumentList);

  /// `const Color shadow = .fromARGB(...)` のようなドット省略記法の生成。
  @override
  void visitDotShorthandConstructorInvocation(
    DotShorthandConstructorInvocation node,
  ) => _checkCreation(node, node.constructorName.name, node.argumentList);

  void _checkCreation(
    Expression node,
    String? constructorName,
    ArgumentList arguments,
  ) {
    if (!_isColorType(node.staticType)) return;
    if (_isTransparentColor(node.staticType, constructorName, arguments)) {
      return;
    }
    if (!_isTarget(node)) return;
    rule.reportAtNode(node);
  }

  /// `Colors.black` と、import の prefix 付きの `material.Colors.black` を、
  /// メンバーの名前の側(`black`)から見つけ、参照の全体を報告する。
  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element is! GetterElement || !element.isStatic) return;
    final enclosing = element.enclosingElement;
    if (enclosing is! ClassElement) return;
    if (!FlutterType.isColors(enclosing)) return;
    // `Colors.primaries` などの色の一覧は、色のリテラルではない。
    if (!_isColorType(element.returnType)) return;
    if (node.name == 'transparent') return;
    if (!_isTarget(node)) return;
    final parent = node.parent;
    final reference = switch (parent) {
      PrefixedIdentifier(:final identifier) when identifier == node => parent,
      PropertyAccess(:final propertyName) when propertyName == node => parent,
      _ => node,
    };
    rule.reportAtNode(reference);
  }

  bool _isTarget(AstNode node) {
    final unit = node.root;
    if (unit is! CompilationUnit) return false;
    return _isTargetUnit[unit] ??= _classifyUnit(unit);
  }

  /// `lib/` の下の、テーマの定義でないファイルを検査の対象にする。
  bool _classifyUnit(CompilationUnit unit) {
    // テストは色の値を検証に使うので対象にしない。
    if (!context.isInLibDir) return false;
    final isTheme = unit.declarations.whereType<ClassDeclaration>().any((
      declaration,
    ) {
      final element = declaration.declaredFragment?.element;
      return element != null && FlutterType.isThemeExtension(element);
    });
    return !isTheme;
  }

  /// `dart:ui` の `Color` か、そのサブタイプ(`MaterialColor`、`ColorSwatch` など)か。
  static bool _isColorType(DartType? type) {
    if (type is! InterfaceType) return false;
    final element = type.element;
    return [
      element,
      ...element.allSupertypes.map((type) => type.element),
    ].any(_isDartUiColor);
  }

  static bool _isDartUiColor(InterfaceElement element) =>
      element.name == 'Color' && element.library.uri.toString() == 'dart:ui';

  /// `Color(0x00000000)` は `Colors.transparent` と同じ値なので許す。
  ///
  /// `Color` のサブクラスは、引数の 0 が透明を表すとは限らないので許さない。
  static bool _isTransparentColor(
    DartType? type,
    String? constructorName,
    ArgumentList argumentList,
  ) {
    if (type is! InterfaceType || !_isDartUiColor(type.element)) return false;
    if (constructorName != null && constructorName != 'new') return false;
    final arguments = argumentList.arguments;
    if (arguments.length != 1) return false;
    final argument = arguments.single;
    return argument is IntegerLiteral && argument.value == 0;
  }
}
