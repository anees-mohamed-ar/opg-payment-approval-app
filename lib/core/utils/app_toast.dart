import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';

class AppToast {
  static Future<void> _show(
    String message, {
    required Color backgroundColor,
    Toast length = Toast.LENGTH_SHORT,
  }) async {
    await Fluttertoast.cancel();
    await Fluttertoast.showToast(
      msg: message,
      toastLength: length,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: backgroundColor,
      textColor: Colors.white,
      fontSize: 14.0,
    );
  }

  static Future<void> success(String message) =>
      _show(message, backgroundColor: const Color(0xFF059669));

  static Future<void> error(String message) => _show(
        message,
        backgroundColor: const Color(0xFFDC2626),
        length: Toast.LENGTH_LONG,
      );

  static Future<void> info(String message) =>
      _show(message, backgroundColor: const Color(0xFF1E293B));
}
