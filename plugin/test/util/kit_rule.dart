import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';

import 'lint_at.dart';

/// simple_app_kit の API を検査するルールのテストの土台。
///
/// kit の権限まわり(`Permission`、`PermissionHandler`、`PermissionStatusStore`)のモックと、
/// kit の Handler 実装が使う `package:permission_handler` のモックを足す。
abstract class KitRuleTest extends AnalysisRuleTest with LintAt {
  @override
  bool get dumpAstOnFailures => false;

  @override
  void setUp() {
    // package config は super.setUp() の中で書かれるので、その前に登録する。
    _addSimpleAppKitPackage();
    _addPermissionHandlerPackage();
    super.setUp();
  }

  /// 実物と同じく、バレルの `simple_app_kit.dart` からすべてを export する。
  /// `Permission.factory` は実物に無い。Handler を返さない static の getter を
  /// 報告しないことを確かめるために足している。
  void _addSimpleAppKitPackage() {
    newPackage('simple_app_kit')
      ..addFile('lib/simple_app_kit.dart', '''
export 'feature/permission/presentation/permission.dart';
export 'feature/permission/presentation/permission_handler.dart';
export 'feature/permission/presentation/permission_status_store.dart';
export 'feature/permission/presentation/store/calendar_permission_store.dart';
''')
      ..addFile('lib/feature/permission/presentation/permission.dart', '''
import 'permission_handler.dart';

class Permission {
  static PermissionFactory _factory = PermissionFactory();

  static PermissionFactory get factory => _factory;

  static void override(PermissionFactory factory) {
    _factory = factory;
  }

  static PermissionHandler noOpPermissionHandler({required Object type}) =>
      throw '';

  static final PermissionHandler calendar = _factory.calendar;

  static final PermissionHandler camera = _factory.camera;

  static final PermissionHandler photos = _factory.photos;

  static final PermissionHandler scheduledNotification =
      _factory.scheduledNotification;
}

class PermissionFactory {
  PermissionHandler get calendar => throw '';
  PermissionHandler get camera => throw '';
  PermissionHandler get photos => throw '';
  PermissionHandler get scheduledNotification => throw '';
}
''')
      ..addFile(
        'lib/feature/permission/presentation/permission_handler.dart',
        '''
abstract interface class PermissionHandler {
  Future<Object> status();

  Future<Object> request(Set<Object> needPermissions);

  Future<void> requestDeviceSetting(Set<Object> needPermissions);
}
''',
      )
      ..addFile(
        'lib/feature/permission/presentation/permission_status_store.dart',
        '''
import 'permission_handler.dart';

abstract class PermissionStatusStore {
  PermissionStatusStore({required PermissionHandler handler});

  Future<Object> fetchPermissionStatus() => throw '';
}
''',
      )
      ..addFile(
        'lib/feature/permission/presentation/store/calendar_permission_store.dart',
        '''
import '../permission.dart';
import '../permission_status_store.dart';

class CalendarPermissionStore extends PermissionStatusStore {
  CalendarPermissionStore() : super(handler: Permission.calendar);
}
''',
      );
  }

  void _addPermissionHandlerPackage() {
    newPackage('permission_handler').addFile('lib/permission_handler.dart', '''
class Permission {
  const Permission._();

  static const camera = Permission._();

  Future<Object> get status => throw '';

  Future<Object> request() => throw '';
}
''');
  }
}
