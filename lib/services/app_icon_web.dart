import 'dart:js_interop';

import '../models/app_design.dart';

@JS('__bassdriveSetDesign')
external void _setDesign(JSString name);

Future<bool> setAppIcon(AppDesign design) async {
  _setDesign(design.name.toJS);
  return true;
}
