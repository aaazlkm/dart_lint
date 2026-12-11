import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

import 'package:dart_lint/src/flutter_type.dart';

/// Flutter の UI のルール(build の書き方の規約)が共通で使う判定。
abstract final class FlutterUi {
  static final Expando<bool> _isUiUnit = Expando();

  /// UI のファイル: Widget のサブクラスか、Widget を返す `build` メソッドかトップレベルの関数を含む。
  ///
  /// テーマを組み立てるだけのファイル(Widget を含まない)を対象から外すために使う。
  static bool isUiUnit(AstNode node) {
    final unit = node.root;
    if (unit is! CompilationUnit) return false;
    return _isUiUnit[unit] ??= _containsUi(unit);
  }

  static bool _containsUi(CompilationUnit unit) {
    final finder = _UiFinder();
    unit.accept(finder);
    return finder.hasUi;
  }

  /// Widget を返す、static でない `build` メソッドか。
  static bool isBuildMethod(MethodDeclaration node) {
    if (node.name.lexeme != 'build' || node.isStatic) return false;
    final returnType = node.declaredFragment?.element.returnType;
    return returnType != null && FlutterType.isWidgetType(returnType);
  }

  /// `builder:` / `itemBuilder:` のように名前が `builder` で終わる名前付き引数に渡した、
  /// Widget を返す関数式か。`prefsBuilder:` のようにデータを作るものは含めない。
  static bool isWidgetBuilder(FunctionExpression node) {
    final parent = node.parent;
    if (parent is! NamedArgument) return false;
    if (!parent.name.lexeme.toLowerCase().endsWith('builder')) return false;
    // 関数式から推論した型ではなく、引数の宣言の型で見る(`return null;` だけの本体でも
    // `Widget? Function(...)` に渡していれば builder になる)。
    final type = parent.correspondingParameter?.type ?? node.staticType;
    return type is FunctionType && FlutterType.isWidgetType(type.returnType);
  }

  /// [node] が描画を受け持つクラス(`FlutterType.isPainting`)の中にあるか。
  ///
  /// 描画と、RenderObject に値を渡す処理は Flutter の作りなので、view の規約の対象にしない。
  static bool isInPainting(AstNode node) {
    final container = node.thisOrAncestorMatching(
      (n) => n is ClassDeclaration || n is MixinDeclaration,
    );
    final element = switch (container) {
      ClassDeclaration(:final declaredFragment) => declaredFragment?.element,
      MixinDeclaration(:final declaredFragment) => declaredFragment?.element,
      _ => null,
    };
    return element != null && FlutterType.isPainting(element);
  }

  /// `a.b.c` のような連なりの中で、[node] を対象にとる一番外側の式と、その間に読んだ名前。
  static (Expression, List<String>) outerChain(Expression node) {
    var current = node;
    final names = <String>[];
    while (true) {
      final parent = current.parent;
      switch (parent) {
        case PropertyAccess(:final target, :final propertyName)
            when target == current:
          names.add(propertyName.name);
          current = parent;
        case MethodInvocation(:final target, :final methodName)
            when target == current:
          names.add(methodName.name);
          current = parent;
        case PostfixExpression() || ParenthesizedExpression():
          current = parent! as Expression;
        case _:
          return (current, names);
      }
    }
  }

  /// 静的な呼び出し `Xxx.method(...)`(import の prefix 付きも含む)の、クラスの要素。
  static InterfaceElement? staticCallClass(MethodInvocation node) =>
      switch (node.target) {
        SimpleIdentifier(:final InterfaceElement element) => element,
        PrefixedIdentifier(:final InterfaceElement element) => element,
        _ => null,
      };
}

class _UiFinder extends RecursiveAstVisitor<void> {
  bool hasUi = false;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final element = node.declaredFragment?.element;
    if (element != null && FlutterType.isWidget(element)) {
      hasUi = true;
      return;
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (FlutterUi.isBuildMethod(node)) hasUi = true;
  }

  /// `Widget buildLabel(BuildContext context)` のような、widget を返すトップレベルの関数。
  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final type = node.declaredFragment?.element.returnType;
    if (type != null && FlutterType.isWidgetType(type)) hasUi = true;
  }
}
