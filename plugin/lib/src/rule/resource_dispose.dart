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

/// State が自分で作ったものを、`dispose` で破棄させるルール。
///
/// 対象は、State のフィールドに自分で作って入れたもののうち、`dispose()` を持つもの
/// (controller、FocusNode、ChangeNotifier の仲間など)と `Timer`。
/// `widget.` から受け取ったものは持ち主が別なので対象にしない。
class ResourceDispose extends AnalysisRule {
  ResourceDispose()
    : super(
        name: 'resource_dispose',
        description:
            'Dispose of what a state creates (controllers, notifiers, timers) '
            'in its dispose method.',
      );

  static const LintCode code = LintCode(
    'resource_dispose',
    "'{0}' is created by this state but not {1} in dispose().",
    correctionMessage: "Call '{0}.{2}()' in the state's dispose method.",
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addClassDeclaration(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element == null || !FlutterType.isState(element)) return;
    final collector = _ClassCollector(element);
    node.accept(collector);
    for (final MapEntry(key: field, value: release)
        in collector.created.entries) {
      if (collector.released[field] == release) continue;
      final nameToken = collector.declarations[field];
      if (nameToken == null) continue;
      rule.reportAtToken(
        nameToken,
        arguments: [field.name ?? '', release.pastTense, release.name],
      );
    }
  }
}

/// 破棄に呼ぶメソッド。`name` はそのままメソッド名になる。
enum _Release {
  dispose(pastTense: 'disposed'),
  cancel(pastTense: 'cancelled');

  const _Release({required this.pastTense});

  /// 報告の文面に入れる過去分詞。
  final String pastTense;
}

/// State のクラスを 1 回たどり、作ったフィールドと、`dispose` で破棄したフィールドを集める。
class _ClassCollector extends RecursiveAstVisitor<void> {
  _ClassCollector(this.stateElement);

  final ClassElement stateElement;

  /// このクラスで宣言したフィールドの、名前の位置(報告に使う)。
  final Map<FieldElement, Token> declarations = {};

  /// 自分で作って入れたフィールドと、その破棄に呼ぶメソッド。
  final Map<FieldElement, _Release> created = {};

  /// `dispose` の中で破棄したフィールドと、呼んだメソッド。
  final Map<FieldElement, _Release> released = {};

  bool _isInDispose = false;

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element is FieldElement && element.enclosingElement == stateElement) {
      declarations[element] = node.name;
      _recordCreation(element, node.initializer);
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final writeElement = node.writeElement;
    // 別のインスタンスのフィールドへの代入(`other._controller = ...`)は、
    // このインスタンスが作ったものではないので数えない。
    if (_isOwnTarget(node.leftHandSide) && writeElement is SetterElement) {
      final variable = writeElement.variable;
      if (variable is FieldElement) {
        _recordCreation(variable, node.rightHandSide);
      }
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final isDispose = node.name.lexeme == 'dispose' && !node.isStatic;
    _isInDispose = isDispose;
    super.visitMethodDeclaration(node);
    _isInDispose = false;
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_isInDispose) {
      final field = _fieldOf(node.realTarget);
      final methodName = node.methodName.name;
      final release = _Release.values
          .where((release) => release.name == methodName)
          .firstOrNull;
      if (field != null && release != null) released[field] = release;
    }
    super.visitMethodInvocation(node);
  }

  void _recordCreation(FieldElement field, Expression? value) {
    final creation = _creationIn(value);
    if (creation == null) return;
    final release = _releaseOf(creation.staticType);
    if (release == null) return;
    created[field] = release;
  }

  /// `Foo()` と `Foo()..addListener(...)` の形だけを「自分で作った」とみなす。
  static InstanceCreationExpression? _creationIn(Expression? value) =>
      switch (value?.unParenthesized) {
        final InstanceCreationExpression creation => creation,
        CascadeExpression(:final InstanceCreationExpression target) => target,
        _ => null,
      };

  static _Release? _releaseOf(DartType? type) {
    if (type is! InterfaceType) return null;
    final element = type.element;
    if (element.name == 'Timer' &&
        element.library.uri.toString() == 'dart:async') {
      return _Release.cancel;
    }
    final dispose = type.lookUpMethod('dispose', element.library);
    if (dispose == null || dispose.formalParameters.any((p) => p.isRequired)) {
      return null;
    }
    return _Release.dispose;
  }

  /// 代入先が、暗黙の `this` か `this.` で指したフィールドか。
  static bool _isOwnTarget(Expression target) => switch (target) {
    SimpleIdentifier() => true,
    PropertyAccess(target: ThisExpression()) => true,
    _ => false,
  };

  static FieldElement? _fieldOf(Expression? target) {
    final element = switch (_withoutNullCheck(target)) {
      final SimpleIdentifier identifier => identifier.element,
      PropertyAccess(target: ThisExpression(), :final propertyName) =>
        propertyName.element,
      _ => null,
    };
    if (element is! GetterElement) return null;
    final variable = element.variable;
    return variable is FieldElement ? variable : null;
  }

  /// 括弧と null assertion(`(_controller)!`)を外した式。
  static Expression? _withoutNullCheck(Expression? target) =>
      switch (target?.unParenthesized) {
        PostfixExpression(
          :final operand,
          operator: Token(type: TokenType.BANG),
        ) =>
          _withoutNullCheck(operand),
        final expression => expression,
      };
}
