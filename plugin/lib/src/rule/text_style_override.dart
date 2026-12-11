import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'package:dart_lint/src/flutter_type.dart';
import 'package:dart_lint/src/flutter_ui.dart';

/// view で文字の形(太さ・大きさ・行の高さ・字間)を `TextStyle.copyWith` で変えさせないルール。
///
/// 文字の形はテーマが決め、view はテーマから選ぶ(`style14.bold.text`)。view で `copyWith` して
/// よいのは `color` と `decoration` だけ。ユーザーが設定した文字サイズのように、データとして
/// 持っている `fontSize` を当てるものは対象にしない。テーマを組み立てるファイル
/// (Widget を含まないファイル)も対象にしない。
class TextStyleOverride extends AnalysisRule {
  TextStyleOverride()
    : super(
        name: 'text_style_override',
        description:
            'Do not change the shape of text with TextStyle.copyWith in views; '
            'select a style from the theme.',
      );

  static const LintCode code = LintCode(
    'text_style_override',
    "Don't change {0} with 'TextStyle.copyWith' in a view.",
    correctionMessage:
        'Select a style from the theme (style14.bold.text); to switch by state, '
        "write 'isSelected ? style14.bold.text : style14.text'.",
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addMethodInvocation(this, _Visitor(this, context));
  }
}

/// 文字の形を決める引数。
const _shapeArguments = {'fontWeight', 'fontSize', 'height', 'letterSpacing'};

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final AnalysisRule rule;
  final RuleContext context;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name != 'copyWith') return;
    if (!FlutterType.isTextStyleType(node.realTarget?.staticType)) return;
    if (!context.isInLibDir || !FlutterUi.isUiUnit(node)) return;
    if (FlutterUi.isInPainting(node)) return;
    final changed = [
      for (final argument in node.argumentList.arguments)
        if (argument case NamedArgument(:final name, :final argumentExpression)
            when _shapeArguments.contains(name.lexeme) &&
                !(name.lexeme == 'fontSize' && _isData(argumentExpression)))
          "'${name.lexeme}'",
    ];
    if (changed.isEmpty) return;
    rule.reportAtNode(node.methodName, arguments: [changed.join(', ')]);
  }
}

/// データとして持っている値(ユーザー設定の文字サイズなど)か。
///
/// ローカル変数・引数・インスタンスのフィールドから読んだ値だけをデータとみなす。
/// 数値のリテラルを含む式と、定数(const / static / トップレベル)から読んだものは、
/// view が決めた文字の形なのでデータに含めない。
bool _isData(Expression expression) {
  final unwrapped = switch (expression.unParenthesized) {
    PostfixExpression(:final operand, :final operator)
        when operator.lexeme == '!' =>
      operand.unParenthesized,
    final other => other,
  };
  final element = switch (unwrapped) {
    Identifier(:final element) => element,
    PropertyAccess(:final propertyName) => propertyName.element,
    _ => null,
  };
  return switch (element) {
    PropertyAccessorElement(:final variable) =>
      !(variable.isStatic ||
          variable.isConst ||
          variable is TopLevelVariableElement),
    LocalVariableElement(:final isConst) => !isConst,
    FormalParameterElement() => true,
    _ => false,
  };
}
