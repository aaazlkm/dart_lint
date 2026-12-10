import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/error/error.dart';

import 'package:dart_lint/src/flutter_type.dart';

/// コールバックの名前を `onXxx` に揃えるルール。
///
/// - Widget のコールバックのフィールドと、コンストラクタの名前付き引数は `onXxx`
///   (private なら `_onXxx`)。
/// - private のハンドラのメソッドは `_onXxx` にし、`_handleXxx` にしない。
///
/// コールバックは「値を返さない関数の型」とする。builder や `validator` のように
/// 値を返す関数は、出来事の通知ではないので対象にしない。
/// フィールドと引数を Widget に絞るのは、Widget 以外では同じ型の関数が
/// 「処理の受け渡し」(`SerialMutationQueue` の `action` など)に使われ、型だけでは
/// 出来事の通知と見分けられないため。
class CallbackName extends AnalysisRule {
  CallbackName()
    : super(
        name: 'callback_name',
        description: 'Name callbacks onXxx and their private handlers _onXxx.',
      );

  static const LintCode code = LintCode(
    'callback_name',
    "Name a callback '{0}', not '{1}'.",
    correctionMessage: 'Callbacks are onXxx and their private handlers _onXxx.',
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
      ..addFieldDeclaration(this, visitor)
      ..addRegularFormalParameter(this, visitor)
      ..addMethodDeclaration(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  static final _callbackName = RegExp('^_?on[A-Z0-9]');
  static final _handlerName = RegExp('^_handle([A-Z0-9].*)');

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    for (final variable in node.fields.variables) {
      final element = variable.declaredFragment?.element;
      if (element == null || !_isWidgetMember(element)) continue;
      _checkCallback(variable.name, element.type);
    }
  }

  /// コンストラクタの名前付き引数だけを見る。`this.onTap` と `super.onTap` は
  /// フィールドの側で見るので、ここには来ない。
  @override
  void visitRegularFormalParameter(RegularFormalParameter node) {
    final name = node.name;
    final element = node.declaredFragment?.element;
    if (name == null || element == null || !element.isNamed) return;
    final constructor = element.enclosingElement;
    if (constructor is! ConstructorElement || !_isWidgetMember(constructor)) {
      return;
    }
    _checkCallback(name, element.type);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.isGetter || node.isSetter) return;
    final name = node.name.lexeme;
    final match = _handlerName.firstMatch(name);
    if (match == null) return;
    // 値を返すハンドラ(`KeyEventResult _handleKey(...)` など)は通知ではないので対象にしない。
    final element = node.declaredFragment?.element;
    if (element == null || !_isCallbackType(element.type)) return;
    rule.reportAtToken(node.name, arguments: ['_on${match.group(1)}', name]);
  }

  void _checkCallback(Token name, DartType type) {
    if (!_isCallbackType(type)) return;
    if (_callbackName.hasMatch(name.lexeme)) return;
    rule.reportAtToken(
      name,
      arguments: [_suggestedName(name.lexeme), name.lexeme],
    );
  }

  static bool _isWidgetMember(Element element) {
    final enclosing = element.enclosingElement;
    return enclosing is InterfaceElement && FlutterType.isWidget(enclosing);
  }

  static bool _isCallbackType(DartType type) {
    if (type is! FunctionType) return false;
    final returnType = type.returnType;
    if (returnType is VoidType) return true;
    if (returnType is! InterfaceType) return false;
    if (!returnType.isDartAsyncFuture && !returnType.isDartAsyncFutureOr) {
      return false;
    }
    return returnType.typeArguments.single is VoidType;
  }

  static String _suggestedName(String name) {
    final isPrivate = name.startsWith('_');
    final body = isPrivate ? name.substring(1) : name;
    // 名前が `_` だけのときは、元の名前から候補を作れない。
    if (body.isEmpty) return '_onXxx';
    final capitalized = body[0].toUpperCase() + body.substring(1);
    return '${isPrivate ? '_' : ''}on$capitalized';
  }
}
