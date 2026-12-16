import 'package:dart_lint/src/rule/permission_handler_access.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

import '../util/kit_rule.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(PermissionHandlerAccessTest);
  });
}

@reflectiveTest
class PermissionHandlerAccessTest extends KitRuleTest {
  @override
  void setUp() {
    rule = PermissionHandlerAccess();
    super.setUp();
  }

  Future<void> test_status() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

Future<Object> read() => Permission.scheduledNotification.status();
''';
    await assertDiagnostics(code, [
      lintAt(
        code,
        'Permission.scheduledNotification',
        messageContainsAll: ["'Permission.scheduledNotification'"],
      ),
    ]);
  }

  Future<void> test_request() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

Future<Object> ask() => Permission.photos.request({});
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.photos')]);
  }

  Future<void> test_requestDeviceSetting() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

Future<void> open() => Permission.camera.requestDeviceSetting({});
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.camera')]);
  }

  Future<void> test_tearOff() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

Future<Object> read() => Future(Permission.calendar.status);
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.calendar')]);
  }

  Future<void> test_handlerInVariable() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

Future<Object> read() {
  final handler = Permission.camera;
  return handler.status();
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.camera')]);
  }

  Future<void> test_importPrefix() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart' as kit;

Future<Object> read() => kit.Permission.camera.status();
''';
    await assertDiagnostics(code, [lintAt(code, 'kit.Permission.camera')]);
  }

  Future<void> test_outsideLib() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

Future<Object> read() => Permission.calendar.status();
''';
    final path = '$testPackageRootPath/test/permission_test.dart';
    newFile(path, code);
    await assertDiagnosticsInFile(path, [lintAt(code, 'Permission.calendar')]);
  }

  /// Store を持っているだけのクラスは、Store ではない。
  Future<void> test_classHoldingStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class ViewModel {
  ViewModel(this.store);

  final PermissionStatusStore store;

  Future<Object> read() => Permission.calendar.status();
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.calendar')]);
  }

  /// Store を `implements` しただけのクラス(テストの Fake など)は、Store の状態に反映する処理を継いでいない。
  Future<void> test_classImplementingStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class FakeStore implements CalendarPermissionStore {
  @override
  Future<Object> fetchPermissionStatus() => Permission.calendar.status();
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.calendar')]);
  }

  Future<void> test_sameNameAppStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart' hide PermissionStatusStore;

abstract class PermissionStatusStore {}

class AppStore extends PermissionStatusStore {
  Future<Object> read() => Permission.calendar.status();
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.calendar')]);
  }

  Future<void> test_mixinOnStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

mixin DeviceReader on PermissionStatusStore {
  Future<Object> readDevice() => Permission.calendar.status();
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.calendar')]);
  }

  Future<void> test_outsideStoreInSameFile() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class PhotosPermissionStore extends PermissionStatusStore {
  PhotosPermissionStore() : super(handler: Permission.photos);
}

Future<Object> read() => Permission.camera.status();
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.camera')]);
  }

  /// Store の中でも、`super` に渡す所の外では、結果が Store の状態に反映されない。
  Future<void> test_instanceMethodInStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class AppCalendarPermissionStore extends CalendarPermissionStore {
  Future<Object> readDevice() => Permission.calendar.status();
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.calendar')]);
  }

  /// Store の getter が Handler をそのまま返すと、外のコードが Store を通さずに呼べる。
  Future<void> test_getterInStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class CameraPermissionStore extends PermissionStatusStore {
  CameraPermissionStore() : super(handler: Permission.camera);

  PermissionHandler get handler => Permission.photos;
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.photos')]);
  }

  Future<void> test_staticMethodInStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class CameraPermissionStore extends PermissionStatusStore {
  CameraPermissionStore() : super(handler: Permission.camera);

  static Future<Object> readDevice() => Permission.photos.status();
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.photos')]);
  }

  Future<void> test_factoryConstructorInStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class CameraPermissionStore extends PermissionStatusStore {
  CameraPermissionStore() : super(handler: Permission.camera);

  factory CameraPermissionStore.requested() {
    Permission.photos.request({});
    return CameraPermissionStore();
  }
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.photos')]);
  }

  Future<void> test_constructorBodyInStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class CameraPermissionStore extends PermissionStatusStore {
  CameraPermissionStore() : super(handler: Permission.camera) {
    Permission.photos.status();
  }
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.photos')]);
  }

  /// Store でないクラスが `super` に渡しても、状態に反映する側にはならない。
  Future<void> test_superArgumentOfNonStore() async {
    const code = '''
import 'package:simple_app_kit/simple_app_kit.dart';

class Holder {
  Holder({required this.handler});

  final PermissionHandler handler;
}

class CameraHolder extends Holder {
  CameraHolder() : super(handler: Permission.camera);
}
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.camera')]);
  }

  Future<void> test_indirectStoreSubclass() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

class BaseStore extends PermissionStatusStore {
  BaseStore({required super.handler});
}

class PhotosPermissionStore extends BaseStore {
  PhotosPermissionStore() : super(handler: Permission.photos);
}
''');
  }

  Future<void> test_storeSubclass() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

class PhotosPermissionStore extends PermissionStatusStore {
  PhotosPermissionStore() : super(handler: Permission.photos);
}
''');
  }

  Future<void> test_override() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

void setUpPermission() => Permission.override(PermissionFactory());
''');
  }

  Future<void> test_noOpPermissionHandler() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

final handler = Permission.noOpPermissionHandler(type: 'camera');
''');
  }

  Future<void> test_nonHandlerGetter() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

final factory = Permission.factory;
''');
  }

  /// kit の `Permission` が中で読む `_factory.calendar` と同じ、インスタンスの getter。
  Future<void> test_factoryInstanceGetter() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

final handler = PermissionFactory().calendar;
''');
  }

  Future<void> test_permissionHandlerPackage() async {
    await assertNoDiagnostics('''
import 'package:permission_handler/permission_handler.dart';

Future<Object> read() => Permission.camera.status;

Future<Object> ask() => Permission.camera.request();
''');
  }

  /// Handler の型は kit のもので、`Permission` の定義元だけがアプリ側。
  Future<void> test_sameNameAppClass() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart' hide Permission;

class Permission {
  static PermissionHandler get calendar => throw '';
}

Future<Object> read() => Permission.calendar.status();
''');
  }

  Future<void> test_docCommentReference() async {
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

/// [Permission.calendar] の状態は [CalendarPermissionStore] から読む。
class Reader {}
''');
  }

  /// [test_ignore] と同じ式が、ignore が無ければ報告されること。
  Future<void> test_ignoreTargetIsReported() async {
    const code =
        '''
import 'package:simple_app_kit/simple_app_kit.dart';

$_ignoredDeclaration
''';
    await assertDiagnostics(code, [lintAt(code, 'Permission.camera')]);
  }

  Future<void> test_ignore() async {
    // テストではルールがプラグインを通さずに登録されるので、ignore の名前に
    // `dart_lint/` が付かない。
    await assertNoDiagnostics('''
import 'package:simple_app_kit/simple_app_kit.dart';

// デバッグ情報のために、その場で端末の状態を読む。
// ignore: permission_handler_access
$_ignoredDeclaration
''');
  }

  static const _ignoredDeclaration =
      'Future<Object> readDevice() => Permission.camera.status();';
}
