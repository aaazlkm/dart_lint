import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'package:dart_lint/src/rule/build_expression_body.dart';
import 'package:dart_lint/src/rule/callback_name.dart';
import 'package:dart_lint/src/rule/color_literal.dart';
import 'package:dart_lint/src/rule/inherited_read.dart';
import 'package:dart_lint/src/rule/permission_handler_access.dart';
import 'package:dart_lint/src/rule/required_named_parameters.dart';
import 'package:dart_lint/src/rule/resource_dispose.dart';
import 'package:dart_lint/src/rule/text_style_override.dart';
import 'package:dart_lint/src/rule/widget_method.dart';

/// analysis server が読み込むプラグインのエントリポイント。
final plugin = DartLintPlugin();

class DartLintPlugin extends Plugin {
  @override
  String get name => 'dart_lint';

  @override
  void register(PluginRegistry registry) {
    registry
      ..registerWarningRule(BuildExpressionBody())
      ..registerWarningRule(CallbackName())
      ..registerWarningRule(ColorLiteral())
      ..registerWarningRule(InheritedRead())
      ..registerWarningRule(PermissionHandlerAccess())
      ..registerWarningRule(RequiredNamedParameters())
      ..registerWarningRule(ResourceDispose())
      ..registerWarningRule(TextStyleOverride())
      ..registerWarningRule(WidgetMethod());
  }
}
