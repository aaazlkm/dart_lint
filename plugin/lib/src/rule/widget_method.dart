import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'package:dart_lint/src/flutter_type.dart';

/// Widget と State の中で、Widget を返す private メソッドを書かせないルール。
///
/// 部品は private の widget クラスにする。クラスにすると const で作れ、
/// その部品だけを作り直せる。`itemBuilder: _buildItem` のように builder に渡す
/// メソッドも対象にする。
class WidgetMethod extends AnalysisRule {
  WidgetMethod()
    : super(
        name: 'widget_method',
        description:
            'Do not build widgets in private methods of widgets or states; '
            'extract private widget classes.',
      );

  static const LintCode code = LintCode(
    'widget_method',
    "Don't build a widget in a private method of a widget or a state.",
    correctionMessage: 'Extract a private widget class, which can be const and rebuild on its own.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addMethodDeclaration(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    // static のメソッドは、const コンストラクタの既定値に渡す builder
    // (`this.builder = _defaultBuilder`)のように widget クラスへ置き換えられないので除く。
    if (node.isSetter || node.isStatic) return;
    final element = node.declaredFragment?.element;
    if (element == null || !element.isPrivate) return;
    final enclosing = element.enclosingElement;
    if (enclosing is! InterfaceElement) return;
    if (!FlutterType.isWidget(enclosing) && !FlutterType.isState(enclosing)) {
      return;
    }
    if (!FlutterType.isWidgetType(element.returnType)) return;
    rule.reportAtToken(node.name);
  }
}
