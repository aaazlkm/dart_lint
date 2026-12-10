import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';

import 'package:dart_lint/src/rule/callback_name.dart';
import 'package:dart_lint/src/rule/color_literal.dart';
import 'package:dart_lint/src/rule/resource_dispose.dart';
import 'package:dart_lint/src/rule/widget_method.dart';

/// analysis server が読み込むプラグインのエントリポイント。
final plugin = DartLintPlugin();

class DartLintPlugin extends Plugin {
  @override
  String get name => 'dart_lint';

  @override
  void register(PluginRegistry registry) {
    registry
      ..registerWarningRule(CallbackName())
      ..registerWarningRule(ColorLiteral())
      ..registerWarningRule(ResourceDispose())
      ..registerWarningRule(WidgetMethod());
  }
}
