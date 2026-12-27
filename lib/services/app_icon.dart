import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/app_design.dart';
import 'app_icon_native.dart' if (dart.library.js_interop) 'app_icon_web.dart'
    as platform;

class AppIcon {
  // iOS remembers its Home Screen choice and displays a system alert when it
  // changes. Only request that change in response to an explicit selection.
  static Future<void> restore(AppDesign design) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) return;
    await apply(design);
  }

  static Future<bool> apply(AppDesign design) async {
    try {
      return await platform.setAppIcon(design);
    } on PlatformException catch (error) {
      debugPrint('Could not update the app icon: ${error.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
