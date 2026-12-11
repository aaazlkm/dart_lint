import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// Flutter の型を、名前と定義元のライブラリで見分ける。
///
/// 同じ名前のアプリ側のクラス(自前の `State` など)を取り違えないよう、
/// `package:flutter/src/` の下のどのファイルで定義されたかまで見る。
abstract final class FlutterType {
  /// [element] が `package:flutter/src/<librarySuffix>` の [name] か。
  static bool isClass(
    InterfaceElement element,
    String name,
    String librarySuffix,
  ) =>
      element.name == name &&
      element.library.uri.toString() == 'package:flutter/src/$librarySuffix';

  /// [element] 自身か、その上位の型に Flutter の [name] があるか。
  static bool isSubtypeOf(
    InterfaceElement element,
    String name,
    String librarySuffix,
  ) =>
      isClass(element, name, librarySuffix) ||
      element.allSupertypes.any(
        (type) => isClass(type.element, name, librarySuffix),
      );

  /// [element] が `Widget` のサブクラスか。
  static bool isWidget(InterfaceElement element) =>
      isSubtypeOf(element, 'Widget', 'widgets/framework.dart');

  /// [element] が `State` のサブクラスか。
  static bool isState(InterfaceElement element) =>
      isSubtypeOf(element, 'State', 'widgets/framework.dart');

  /// [type] が `Widget` かそのサブタイプか(`Widget?` と、上限が Widget の型引数も含む)。
  static bool isWidgetType(DartType? type) => switch (type) {
    InterfaceType(:final element) => isWidget(element),
    TypeParameterType(:final bound) => isWidgetType(bound),
    _ => false,
  };

  /// [element] が `InheritedWidget` のサブクラスか。
  static bool isInheritedWidget(InterfaceElement element) =>
      isSubtypeOf(element, 'InheritedWidget', 'widgets/framework.dart');

  /// [element] が `MediaQuery` か。
  static bool isMediaQuery(InterfaceElement element) =>
      isClass(element, 'MediaQuery', 'widgets/media_query.dart');

  /// [type] が `BuildContext` か。
  static bool isBuildContextType(DartType? type) =>
      type is InterfaceType &&
      isSubtypeOf(type.element, 'BuildContext', 'widgets/framework.dart');

  /// [type] が `TextStyle` かそのサブタイプか(`TextStyle?` も含む)。
  static bool isTextStyleType(DartType? type) =>
      type is InterfaceType &&
      isSubtypeOf(type.element, 'TextStyle', 'painting/text_style.dart');

  /// [element] が描画を受け持つクラス(`CustomPainter`、RenderObject、
  /// RenderObjectWidget)のサブクラスか。
  static bool isPainting(InterfaceElement element) =>
      isSubtypeOf(element, 'CustomPainter', 'rendering/custom_paint.dart') ||
      isSubtypeOf(element, 'RenderObject', 'rendering/object.dart') ||
      isSubtypeOf(element, 'RenderObjectWidget', 'widgets/framework.dart');

  /// [element] が Flutter か material_ui(Flutter の material を移したパッケージ)で
  /// 定義されたクラスか。
  static bool isFrameworkClass(InterfaceElement element) {
    final uri = element.library.uri.toString();
    return uri.startsWith('package:flutter/') ||
        uri.startsWith('package:material_ui/');
  }
}
