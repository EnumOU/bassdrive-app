import 'package:flutter/services.dart';

import '../models/app_design.dart';

const _channel = MethodChannel('io.maido.bassdrive/appIcon');

Future<bool> setAppIcon(AppDesign design) async =>
    await _channel.invokeMethod<bool>('setIcon', design.name) ?? false;
