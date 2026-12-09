import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

/// view と `style/` のクラスに色のリテラルを書かせないルール。
///
/// 色の値はテーマ(`ThemeExtension` を実装するクラスを含むファイル)だけに置き、
/// 部品やページはテーマの色から組み立てる。
class ColorLiteral extends AnalysisRule {
  ColorLiteral()
    : super(
        name: 'color_literal',
        description:
            'Do not write color literals in views or style classes; '
            'take colors from the theme.',
      );

  static const LintCode code = LintCode(
    'color_literal',
    "Don't write a color literal in a view or a style class.",
    correctionMessage:
        'Define the color in the theme (a ThemeExtension) and read it from there.',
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
      ..addPrefixedIdentifier(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final AnalysisRule rule;
  final RuleContext context;

  /// 1 つのファイルの判定を、そのファイルの中の式ごとにやり直さないためのキャッシュ。
  final Expando<bool> _isTargetUnit = Expando();

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isColorType(node.staticType)) return;
    if (_isTransparentColorConstructor(node)) return;
    if (!_isTarget(node)) return;
    rule.reportAtNode(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    final prefixElement = node.prefix.element;
    if (prefixElement is! ClassElement) return;
    if (!_isFlutterClass(prefixElement, 'Colors', 'material/colors.dart')) {
      return;
    }
    if (node.identifier.name == 'transparent') return;
    if (!_isTarget(node)) return;
    rule.reportAtNode(node);
  }

  bool _isTarget(AstNode node) {
    final unit = node.root;
    if (unit is! CompilationUnit) return false;
    return _isTargetUnit[unit] ??= _classifyUnit(unit);
  }

  /// `lib/` の下の、view(Widget / State を含むファイル)か `style/` の下のファイルで、
  /// かつテーマの定義でなければ検査の対象にする。
  bool _classifyUnit(CompilationUnit unit) {
    // テストは色の値を検証に使うので対象にしない。
    if (!context.isInLibDir) return false;
    final classes = [
      for (final declaration in unit.declarations)
        if (declaration is ClassDeclaration)
          ?declaration.declaredFragment?.element,
    ];
    final isTheme = classes.any(
      (element) => _hasFlutterSupertype(
        element,
        'ThemeExtension',
        'material/theme_data.dart',
      ),
    );
    if (isTheme) return false;
    final isView = classes.any(
      (element) =>
          _hasFlutterSupertype(element, 'Widget', 'widgets/framework.dart') ||
          _hasFlutterSupertype(element, 'State', 'widgets/framework.dart'),
    );
    return isView || _isInStyleDirectory();
  }

  bool _isInStyleDirectory() {
    final path = context.currentUnit?.file.path;
    if (path == null) return false;
    return path.split(RegExp(r'[/\\]')).contains('style');
  }

  static bool _hasFlutterSupertype(
    InterfaceElement element,
    String name,
    String librarySuffix,
  ) => element.allSupertypes.any(
    (type) => _isFlutterClass(type.element, name, librarySuffix),
  );

  static bool _isFlutterClass(
    InterfaceElement element,
    String name,
    String librarySuffix,
  ) =>
      element.name == name &&
      element.library.uri.toString() == 'package:flutter/src/$librarySuffix';

  static bool _isColorType(DartType? type) {
    if (type is! InterfaceType) return false;
    final element = type.element;
    return element.name == 'Color' &&
        element.library.uri.toString() == 'dart:ui';
  }

  /// `Color(0x00000000)` は `Colors.transparent` と同じ値なので許す。
  static bool _isTransparentColorConstructor(
    InstanceCreationExpression node,
  ) {
    if (node.constructorName.name != null) return false;
    final arguments = node.argumentList.arguments;
    if (arguments.length != 1) return false;
    final argument = arguments.single;
    return argument is IntegerLiteral && argument.value == 0;
  }
}
