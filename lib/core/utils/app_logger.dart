import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class AppLogger {
  static void d(String message, {String name = 'App'}) {
    if (kDebugMode) developer.log(message, name: name, level: 700); // DEBUG
  }

  static void i(String message, {String name = 'App'}) {
    if (kDebugMode) developer.log(message, name: name, level: 800); // INFO
  }

  static void e(String message, {String name = 'App'}) {
    developer.log(message, name: name, level: 1000); // ERROR, always logged
  }
}
