import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

/// simple_app_kit の型を、名前と定義元のパッケージで見分ける。
///
/// 同じ名前の別のクラス(`package:permission_handler` の `Permission` など)を取り違えないよう、
/// 定義元まで見る。kit はディレクトリの構成を作り直すことがあり、ファイルのパスまで固定すると
/// 移ったときに黙って見逃すので、パッケージまでで見分ける。
abstract final class KitType {
  static const _package = 'package:simple_app_kit/';

  /// [element] が、権限ごとの Handler を static に持つ `Permission` か。
  static bool isPermission(InterfaceElement element) =>
      _isClass(element, 'Permission');

  /// [type] が `PermissionHandler` かそのサブタイプか。
  static bool isPermissionHandlerType(DartType? type) =>
      type is InterfaceType && _isSubtypeOf(type.element, 'PermissionHandler');

  /// [element] が `PermissionStatusStore` か、それを継承(extends)したクラスか。
  ///
  /// `implements` しただけのクラスは、状態に反映する処理を継いでいないので含めない。
  static bool isPermissionStatusStore(InterfaceElement element) {
    for (
      InterfaceElement? current = element;
      current != null;
      current = current.supertype?.element
    ) {
      if (_isClass(current, 'PermissionStatusStore')) return true;
    }
    return false;
  }

  static bool _isClass(InterfaceElement element, String name) =>
      element.name == name &&
      element.library.uri.toString().startsWith(_package);

  /// [element] 自身か、その上位の型に、kit の [name] があるか。
  static bool _isSubtypeOf(InterfaceElement element, String name) =>
      _isClass(element, name) ||
      element.allSupertypes.any((type) => _isClass(type.element, name));
}
