import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

import 'package:dart_lint/src/flutter_ui.dart';

/// Widget の `build` と、Widget を返す `builder:` 系のコールバックを `=>` で書かせるルール。
///
/// build に書いてよいのは「読む・写す・組み立てる」だけなので、式 1 つで書ける。
/// ブロック本体が要るのは、計算や副作用が混ざっている印になる。
/// `super.build(context)` を呼ぶ必要がある `AutomaticKeepAliveClientMixin` の build と、
/// 描画を受け持つクラス(CustomPainter など)の `build` は対象にしない。
class BuildExpressionBody extends AnalysisRule {
  BuildExpressionBody()
    : super(
        name: 'build_expression_body',
        description:
            'Write build methods and widget builder callbacks '
            'with an expression body.',
      );

  static const LintCode code = LintCode(
    'build_expression_body',
    "Write '{0}' with an expression body (=>).",
    correctionMessage:
        'Return the widget with =>; move computation out of the view '
        'and side effects out of build.',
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
      ..addMethodDeclaration(this, visitor)
      ..addFunctionExpression(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final AnalysisRule rule;
  final RuleContext context;

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (!context.isInLibDir) return;
    if (!FlutterUi.isBuildMethod(node) || FlutterUi.isInPainting(node)) return;
    if (!_isBlockWithoutSuperBuild(node.body)) return;
    rule.reportAtToken(node.name, arguments: ['build']);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    if (!context.isInLibDir) return;
    if (!FlutterUi.isWidgetBuilder(node) || FlutterUi.isInPainting(node)) {
      return;
    }
    if (!_isBlockWithoutSuperBuild(node.body)) return;
    final label = (node.parent! as NamedArgument).name;
    rule.reportAtToken(label, arguments: ['${label.lexeme}:']);
  }

  /// `AutomaticKeepAliveClientMixin` などは `super.build(context)` を呼ぶ必要があり、式にできない。
  static bool _isBlockWithoutSuperBuild(FunctionBody body) {
    if (body is! BlockFunctionBody) return false;
    final finder = _SuperBuildFinder();
    body.accept(finder);
    return !finder.callsSuperBuild;
  }
}

class _SuperBuildFinder extends RecursiveAstVisitor<void> {
  bool callsSuperBuild = false;

  /// 入れ子の関数式の中の `super.build` は、外側の build の呼び出しではない。
  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.target is SuperExpression && node.methodName.name == 'build') {
      callsSuperBuild = true;
    }
    super.visitMethodInvocation(node);
  }
}
