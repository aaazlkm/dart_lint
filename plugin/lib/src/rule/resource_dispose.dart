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
    final released = collector.releasedInDispose();
    for (final MapEntry(key: field, value: release)
        in collector.created.entries) {
      if (released[field]?.contains(release) ?? false) continue;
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

/// State のクラスを 1 回たどり、作ったフィールドと、メソッドごとの破棄の呼び出しを集める。
///
/// `dispose` から呼んだ同じ State のメソッド(`_disposeControllers()` など)の中の
/// 破棄も、`dispose` での破棄として数える。クロージャやローカル関数の中の破棄は、
/// 実際に呼ばれるとは限らないので数えない。
class _ClassCollector extends RecursiveAstVisitor<void> {
  _ClassCollector(this.stateElement);

  final ClassElement stateElement;

  /// このクラスで宣言したインスタンスのフィールドの、名前の位置(報告に使う)。
  final Map<FieldElement, Token> declarations = {};

  /// 自分で作って入れたフィールドと、その破棄に呼ぶメソッド。
  final Map<FieldElement, _Release> created = {};

  /// メソッドごとの、その本体で直接呼んだ破棄。
  final Map<MethodElement, Map<FieldElement, Set<_Release>>> _releases = {};

  /// メソッドごとの、その本体で直接呼んだ同じ State のメソッド。
  final Map<MethodElement, Set<MethodElement>> _calls = {};

  MethodElement? _method;
  int _closureDepth = 0;

  /// `dispose` と、そこから呼ばれる同じ State のメソッドで破棄したフィールド。
  Map<FieldElement, Set<_Release>> releasedInDispose() {
    final dispose = _releases.keys
        .followedBy(_calls.keys)
        .where((method) => method.name == 'dispose')
        .firstOrNull;
    final result = <FieldElement, Set<_Release>>{};
    if (dispose == null) return result;
    final visited = <MethodElement>{};
    final pending = [dispose];
    while (pending.isNotEmpty) {
      final method = pending.removeLast();
      if (!visited.add(method)) continue;
      for (final MapEntry(key: field, value: releases)
          in (_releases[method] ?? const {}).entries) {
        result.putIfAbsent(field, () => {}).addAll(releases);
      }
      pending.addAll(_calls[method] ?? const {});
    }
    return result;
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element is FieldElement && _isOwnField(element)) {
      declarations[element] = node.name;
      _recordCreation(element, node.initializer);
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitConstructorFieldInitializer(ConstructorFieldInitializer node) {
    final element = node.fieldName.element;
    if (element is FieldElement && _isOwnField(element)) {
      _recordCreation(element, node.expression);
    }
    super.visitConstructorFieldInitializer(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final writeElement = node.writeElement;
    // 別のインスタンスのフィールドへの代入(`other._controller = ...`)は、
    // このインスタンスが作ったものではないので数えない。
    if (_isOwnTarget(node.leftHandSide) && writeElement is SetterElement) {
      final variable = writeElement.variable;
      if (variable is FieldElement && _isOwnField(variable)) {
        _recordCreation(variable, node.rightHandSide);
      }
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final element = node.declaredFragment?.element;
    _method = !node.isStatic && element is MethodElement ? element : null;
    super.visitMethodDeclaration(node);
    _method = null;
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {
    _closureDepth++;
    super.visitFunctionExpression(node);
    _closureDepth--;
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final method = _method;
    if (method != null && _closureDepth == 0) _recordInvocation(method, node);
    super.visitMethodInvocation(node);
  }

  void _recordInvocation(MethodElement method, MethodInvocation node) {
    final callee = node.methodName.element;
    final target = node.realTarget;
    if (callee is MethodElement &&
        callee.enclosingElement == stateElement &&
        (target == null || target is ThisExpression)) {
      _calls.putIfAbsent(method, () => {}).add(callee);
      return;
    }
    final field = _fieldOf(target);
    final release = _Release.values
        .where((release) => release.name == node.methodName.name)
        .firstOrNull;
    if (field == null || release == null) return;
    _releases
        .putIfAbsent(method, () => {})
        .putIfAbsent(field, () => {})
        .add(release);
  }

  /// このクラスで宣言したインスタンスのフィールドか。static のフィールドは
  /// インスタンスの間で共有するので、各インスタンスの `dispose` では破棄しない。
  bool _isOwnField(FieldElement element) =>
      !element.isStatic && element.enclosingElement == stateElement;

  void _recordCreation(FieldElement field, Expression? value) {
    final creation = _creationIn(value);
    if (creation == null) return;
    final release = _releaseOf(creation.staticType);
    if (release == null) return;
    created[field] = release;
  }

  /// `Foo()`、`.foo()`(ドット省略記法)と、それらのカスケード
  /// (`Foo()..addListener(...)`)だけを「自分で作った」とみなす。
  static Expression? _creationIn(Expression? value) =>
      switch (value?.unParenthesized) {
        final InstanceCreationExpression creation => creation,
        final DotShorthandConstructorInvocation creation => creation,
        CascadeExpression(:final target) => _creationIn(target),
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

  /// 代入先が、暗黙の `this`、`this.`、`this..` で指したフィールドか。
  static bool _isOwnTarget(Expression target) => switch (target) {
    SimpleIdentifier() => true,
    PropertyAccess(realTarget: ThisExpression()) => true,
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
