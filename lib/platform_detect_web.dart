// platform_detect_web.dart
import 'dart:html' as html;
import 'dart:convert';
import 'package:flutter/foundation.dart';

class PlatformHelper {
  static void downloadFile(String fileName, List<int> bytes) {
    final base64 = base64Encode(bytes);
    final anchor = html.AnchorElement(
      href: 'data:application/octet-stream;base64,$base64',
    );
    anchor.download = fileName;
    anchor.click();
  }
}