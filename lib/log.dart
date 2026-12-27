import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

/// Debug-only logging. Release builds print nothing, so typed expenses and
/// amounts never reach the device log.
void log(String message) {
  if (kDebugMode) debugPrint('[MoneyManager] $message');
}
