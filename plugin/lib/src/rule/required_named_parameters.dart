import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

/// required の名前付き引数を持つ関数・メソッド・コンストラクタは、引数をすべて名前付きにさせるルール。
///
/// `convert(rule, location, isAllDay: true)` のように位置引数と名前付き引数が混ざると、
/// 呼び出し側でどれに名前が付くかを宣言ごとに覚える必要がある。名前を付けると決めたなら全部に付ける。
/// 基底のシグネチャに縛られる `@override` のメソッドは対象にしない
/// (演算子は名前付き引数を持てないので、ここには掛からない)。
/// 関数式(クロージャ)は、引数の形が渡す先の型で決まるので対象にしない。
class RequiredNamedParameters extends AnalysisRule {
  RequiredNamedParameters()
    : super(
        name: 'required_named_parameters',
        description:
            'Make every parameter named when a parameter list has '
            'a required named parameter.',
      );

  static const LintCode code = LintCode(
    'required_named_parameters',
    "Make '{0}' a named parameter; "
        'this parameter list has a required named parameter.',
    correctionMessage:
        'Move every parameter into {required ...}, '
        'or drop required from the named parameters.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this);
    registry
      ..addConstructorDeclaration(this, visitor)
      ..addFunctionDeclaration(this, visitor)
      ..addMethodDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitConstructorDeclaration(ConstructorDeclaration node) =>
      _check(node.parameters);

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) =>
      _check(node.functionExpression.parameters);

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element == null || element.metadata.hasOverride) return;
    _check(node.parameters);
  }

  /// 位置引数が複数あっても、報告は先頭の 1 つにまとめる(直すのは宣言 1 つ)。
  void _check(FormalParameterList? parameters) {
    if (parameters == null) return;
    final list = parameters.parameters;
    if (!list.any((parameter) => parameter.isRequiredNamed)) return;
    final positional = list.where((parameter) => parameter.isPositional);
    if (positional.isEmpty) return;
    final first = positional.first;
    rule.reportAtNode(first, arguments: [first.name?.lexeme ?? '_']);
  }
}
