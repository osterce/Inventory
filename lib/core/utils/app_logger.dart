// AppLogger intentionally no-op after log removal request

class AppLogger {
  static void d(String message, {String name = 'App'}) {
    // disabled in production - no-op
    return;
  }

  static void i(String message, {String name = 'App'}) {
    // disabled in production - no-op
    return;
  }

  static void e(String message, {String name = 'App'}) {
    // error logging disabled by request; call sites currently rely on AppLogger
    return;
  }
}
