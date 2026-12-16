import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/error/error.dart';

import 'package:dart_lint/src/kit_type.dart';

/// simple_app_kit の `Permission.calendar` などの Handler を、Store に渡す所の外で使わせないルール。
///
/// 権限の読み取りと要求は、権限ごとの Store(`PermissionStatusStore` を継承したクラス)を通す。
/// Handler を直接呼ぶと、結果が Store の状態に反映されず、画面や UseCase が古い状態を読む。
/// Handler を使ってよいのは、Store がコンストラクタで `super(handler: ...)` に渡す所だけ。
/// 呼び出しだけでなく参照そのものを報告するので、tear-off や、変数に入れてから呼ぶ書き方も拾う。
class PermissionHandlerAccess extends AnalysisRule {
  PermissionHandlerAccess()
    : super(
        name: 'permission_handler_access',
        description:
            'Do not use the permission handlers of simple_app_kit directly; '
            'read and request permissions through their stores.',
      );

  static const LintCode code = LintCode(
    'permission_handler_access',
    "Don't use 'Permission.{0}' directly.",
    correctionMessage:
        'Read and request the permission through its store '
        '(CalendarPermissionStore, ScheduledNotificationPermissionStore, ...) '
        "so the result reaches the store's state. Only the super constructor "
        'call of a PermissionStatusStore may take the handler.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addSimpleIdentifier(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  /// `Permission.calendar` と、import の prefix 付きの `kit.Permission.calendar` を、
  /// メンバーの名前の側(`calendar`)から見つけ、参照の全体を報告する。
  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (element is! GetterElement || !element.isStatic) return;
    final enclosing = element.enclosingElement;
    if (enclosing is! ClassElement || !KitType.isPermission(enclosing)) return;
    if (!KitType.isPermissionHandlerType(element.returnType)) return;
    // ドキュメントコメントの `[Permission.calendar]` は、Handler を使っていない。
    if (node.thisOrAncestorOfType<CommentReference>() != null) return;
    if (_isStoreSuperArgument(node)) return;
    final parent = node.parent;
    final reference = switch (parent) {
      PrefixedIdentifier(:final identifier) when identifier == node => parent,
      PropertyAccess(:final propertyName) when propertyName == node => parent,
      _ => node,
    };
    rule.reportAtNode(reference, arguments: [node.name]);
  }

  /// Store が、状態に反映するための Handler をコンストラクタで `super` に渡す所か。
  ///
  /// Store の中でも、それ以外の所で Handler を使うと Store の状態に反映されないので、
  /// 対象にしないのはここだけにする。
  static bool _isStoreSuperArgument(AstNode node) {
    final element = node
        .thisOrAncestorOfType<SuperConstructorInvocation>()
        ?.thisOrAncestorOfType<ClassDeclaration>()
        ?.declaredFragment
        ?.element;
    return element != null && KitType.isPermissionStatusStore(element);
  }
}
