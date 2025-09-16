// platform_detect.dart
export 'package:flutter/foundation.dart' show kIsWeb;

class PlatformHelper {
  static void downloadFile(String fileName, List<int> bytes) {
    throw UnsupportedError('downloadFile is not supported on this platform');
  }
}