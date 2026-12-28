import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const homeWidgetChannel = MethodChannel('atable/home_widgets');

bool get supportsHomeWidgets =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Future<T?> callHomeWidget<T>(String method, [Object? arguments]) async {
  if (!supportsHomeWidgets) return null;
  try {
    return await homeWidgetChannel.invokeMethod<T>(method, arguments);
  } on MissingPluginException {
    return null;
  } on PlatformException catch (error) {
    debugPrint('À Table widgets: ${error.code}');
    return null;
  }
}
