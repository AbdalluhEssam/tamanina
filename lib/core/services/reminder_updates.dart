import 'notification_service_enhanced.dart';
import 'service_locator.dart';

/// Plans the reminders again after one of their settings changed.
///
/// With [turnedOn] it first asks for permission to notify, and returns whether
/// it has it.
Future<bool> updateReminders({bool turnedOn = false}) async {
  if (!sl.isRegistered<NotificationServiceEnhanced>()) return true;
  final notifications = sl<NotificationServiceEnhanced>();
  if (turnedOn && !await notifications.requestPermissions()) return false;
  await notifications.refresh();
  return true;
}
