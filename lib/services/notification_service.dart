import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:gallery_app/models/todo_item.dart';

/// Service to manage local notifications for todo reminders
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _prefsEnabledKey = 'notifications_enabled';

  final StreamController<String> _tapController =
      StreamController<String>.broadcast();
  Stream<String> get onNotificationTap => _tapController.stream;

  String? _pendingTodoId;
  String? consumePendingTodoId() {
    final id = _pendingTodoId;
    _pendingTodoId = null;
    return id;
  }

  /// Initialize the notification plugin
  Future<void> initialize() async {
    if (_initialized) return;

    tz.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      final payload = launchDetails?.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) {
        _pendingTodoId = payload;
      }
    }

    // Request permissions on Android 12+ / 13+
    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestExactAlarmsPermission();
    }

    _initialized = true;
  }

  void _onNotificationResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.isNotEmpty) {
      _pendingTodoId = payload;
      _tapController.add(payload);
    }
  }

  /// Check if notifications are enabled
  Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsEnabledKey) ?? true;
  }

  /// Set notifications enabled/disabled
  Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsEnabledKey, enabled);

    if (!enabled) {
      await cancelAllNotifications();
    }
  }

  /// Schedule a notification for a todo item's due date
  Future<void> scheduleTodoReminder(TodoItem todo) async {
    if (!_initialized) await initialize();
    final enabled = await isEnabled();
    if (!enabled) return;

    if (todo.dueDate == null) return;
    if (todo.isCompleted) return;

    // Don't schedule if due date is in the past
    if (todo.dueDate!.isBefore(DateTime.now())) return;

    final id = todo.id.hashCode.abs() % 2147483647; // Valid notification ID

    // Schedule notification 1 hour before due date
    final scheduledTime = todo.dueDate!.subtract(const Duration(hours: 1));

    // If the reminder time is already passed, schedule for due time itself
    final notifyAt = scheduledTime.isAfter(DateTime.now())
        ? scheduledTime
        : todo.dueDate!;

    // If even the due time is passed, skip
    if (notifyAt.isBefore(DateTime.now())) return;

    final priorityLabel = ['Low', 'Medium', 'High'][todo.priority.clamp(0, 2)];

    const androidDetails = AndroidNotificationDetails(
      'todo_reminders',
      'Todo Reminders',
      channelDescription: 'Reminders for upcoming todo due dates',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    // Schedule via AlarmManager (zonedSchedule) so it fires even when backgrounded or killed
    final tzDateTime = tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.UTC,
      notifyAt.millisecondsSinceEpoch,
    );

    try {
      await _plugin.zonedSchedule(
        id,
        'Todo Reminder: ${todo.title}',
        '[$priorityLabel] ${todo.description ?? "Due soon!"}',
        tzDateTime,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: todo.id,
      );
    } catch (e) {
      // Fallback to inexact alarm if exact alarm permission is denied
      try {
        await _plugin.zonedSchedule(
          id,
          'Todo Reminder: ${todo.title}',
          '[$priorityLabel] ${todo.description ?? "Due soon!"}',
          tzDateTime,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: todo.id,
        );
      } catch (err) {
        debugPrint('NotificationService: Error scheduling notification: $err');
      }
    }
  }

  /// Cancel a specific notification
  Future<void> cancelTodoReminder(String todoId) async {
    if (!_initialized) await initialize();
    final id = todoId.hashCode.abs() % 2147483647;
    await _plugin.cancel(id);
  }

  /// Cancel all notifications
  Future<void> cancelAllNotifications() async {
    if (!_initialized) await initialize();
    await _plugin.cancelAll();
  }

  /// Show an immediate notification
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_initialized) await initialize();
    final enabled = await isEnabled();
    if (!enabled) return;

    const androidDetails = AndroidNotificationDetails(
      'general',
      'General',
      channelDescription: 'General notifications',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      icon: '@mipmap/ic_launcher',
    );

    const details = NotificationDetails(android: androidDetails);

    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch % 2147483647,
      title,
      body,
      details,
      payload: payload,
    );
  }

  /// Schedule reminders for all pending todos with due dates
  Future<void> scheduleAllTodoReminders(List<TodoItem> todos) async {
    if (!_initialized) await initialize();
    final enabled = await isEnabled();
    if (!enabled) return;

    // Cancel existing
    await cancelAllNotifications();

    // Reschedule all
    for (final todo in todos) {
      if (!todo.isCompleted && todo.dueDate != null) {
        await scheduleTodoReminder(todo);
      }
    }
  }
}
