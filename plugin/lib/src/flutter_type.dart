import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// Flutter の型を、名前と定義元のライブラリで見分ける。
///
/// 同じ名前のアプリ側のクラス(自前の `State` など)を取り違えないよう、どのファイルで
/// 定義されたかまで見る。Material の型は、Flutter 本体(`package:flutter/src/material/`)と、
/// それを移した `package:material_ui` の両方にあり、別のクラスなので、両方を定義元とする。
abstract final class FlutterType {
  static const _framework = {'package:flutter/src/widgets/framework.dart'};

  // material_ui の定義元は 1.13.0 で確かめたパス。material_ui を上げるときは、
  // `Colors` と `ThemeExtension` が同じファイルにあることを確かめる(移ると黙って見逃す)。
  static const _colors = {
    'package:flutter/src/material/colors.dart',
    'package:material_ui/src/colors.dart',
  };

  static const _themeData = {
    'package:flutter/src/material/theme_data.dart',
    'package:material_ui/src/theme_data.dart',
  };

  /// [element] が `Widget` のサブクラスか。
  static bool isWidget(InterfaceElement element) =>
      _isSubtypeOf(element, 'Widget', _framework);

  /// [element] が `State` のサブクラスか。
  static bool isState(InterfaceElement element) =>
      _isSubtypeOf(element, 'State', _framework);

  /// [type] が `Widget` かそのサブタイプか(`Widget?` と、上限が Widget の型引数も含む)。
  static bool isWidgetType(DartType? type) => switch (type) {
    InterfaceType(:final element) => isWidget(element),
    TypeParameterType(:final bound) => isWidgetType(bound),
    _ => false,
  };

  /// [element] が `InheritedWidget` のサブクラスか。
  static bool isInheritedWidget(InterfaceElement element) =>
      _isSubtypeOf(element, 'InheritedWidget', _framework);

  /// [element] が `MediaQuery` か。
  static bool isMediaQuery(InterfaceElement element) => _isClass(
    element,
    'MediaQuery',
    const {'package:flutter/src/widgets/media_query.dart'},
  );

  /// [type] が `BuildContext` か(上限が BuildContext の型引数も含む)。
  static bool isBuildContextType(DartType? type) => switch (type) {
    InterfaceType(:final element) => _isSubtypeOf(
      element,
      'BuildContext',
      _framework,
    ),
    TypeParameterType(:final bound) => isBuildContextType(bound),
    _ => false,
  };

  /// [type] が `TextStyle` かそのサブタイプか(`TextStyle?` と、上限が TextStyle の型引数も含む)。
  static bool isTextStyleType(DartType? type) => switch (type) {
    InterfaceType(:final element) => _isSubtypeOf(
      element,
      'TextStyle',
      const {'package:flutter/src/painting/text_style.dart'},
    ),
    TypeParameterType(:final bound) => isTextStyleType(bound),
    _ => false,
  };

  /// [element] が描画を受け持つクラス(`CustomPainter`、RenderObject、
  /// RenderObjectWidget)のサブクラスか。
  static bool isPainting(InterfaceElement element) =>
      _isSubtypeOf(element, 'CustomPainter', const {
        'package:flutter/src/rendering/custom_paint.dart',
      }) ||
      _isSubtypeOf(element, 'RenderObject', const {
        'package:flutter/src/rendering/object.dart',
      }) ||
      _isSubtypeOf(element, 'RenderObjectWidget', _framework);

  /// [element] が、Flutter 本体か material_ui の `Colors` か。
  static bool isColors(InterfaceElement element) =>
      _isClass(element, 'Colors', _colors);

  /// [element] が、Flutter 本体か material_ui の `ThemeExtension` か、そのサブクラスか。
  static bool isThemeExtension(InterfaceElement element) =>
      _isSubtypeOf(element, 'ThemeExtension', _themeData);

  /// [element] が Flutter か material_ui(Flutter の material を移したパッケージ)で
  /// 定義されたクラスか。
  static bool isFrameworkClass(InterfaceElement element) {
    final uri = element.library.uri.toString();
    return uri.startsWith('package:flutter/') ||
        uri.startsWith('package:material_ui/');
  }

  /// [element] が、[libraries] のどれかで定義された [name] か。
  static bool _isClass(
    InterfaceElement element,
    String name,
    Set<String> libraries,
  ) =>
      element.name == name &&
      libraries.contains(element.library.uri.toString());

  /// [element] 自身か、その上位の型に、[libraries] のどれかで定義された [name] があるか。
  static bool _isSubtypeOf(
    InterfaceElement element,
    String name,
    Set<String> libraries,
  ) =>
      _isClass(element, name, libraries) ||
      element.allSupertypes.any(
        (type) => _isClass(type.element, name, libraries),
      );
}
