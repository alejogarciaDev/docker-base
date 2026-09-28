import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  Timer? _timer;
  final Set<int> _notifiedIds = {};
  String? _apiUrl;
  String? _token;
  bool _isInitialized = false;
  
  VoidCallback? onNewNotification;

  Future<void> init() async {
    if (_isInitialized) return;

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
    );

    final androidImplementation = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidImplementation != null) {
      await androidImplementation.requestNotificationsPermission();
    }

    final prefs = await SharedPreferences.getInstance();
    final savedIds = prefs.getStringList('notified_ids') ?? [];
    _notifiedIds.addAll(savedIds.map(int.parse));

    _isInitialized = true;
  }

  void startPolling(String apiUrl, String token) {
    _apiUrl = apiUrl;
    _token = token;
    _timer?.cancel();
    _pollNotifications();
    _timer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _pollNotifications();
    });
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _pollNotifications() async {
    if (_apiUrl == null || _token == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final latestToken = prefs.getString('school_token') ?? _token!;
      _token = latestToken;

      final notifications = await ApiClient.getSchoolData(_apiUrl!, '/notifications', _token!);
      bool hasNew = false;
      
      for (final notif in notifications) {
        final id = notif['id'] is int ? notif['id'] as int : int.parse(notif['id'].toString());
        final isRead = (notif['read'] == true || notif['is_read'] == true);
        if (!isRead && !_notifiedIds.contains(id)) {
          await showLocalNotification(
            id,
            notif['title'] ?? 'Nueva Notificación',
            notif['message'] ?? notif['content'] ?? '',
          );
          _notifiedIds.add(id);
          hasNew = true;
        }
      }

      if (hasNew) {
        await prefs.setStringList('notified_ids', _notifiedIds.map((e) => e.toString()).toList());
        if (onNewNotification != null) {
          onNewNotification!();
        }
      }
    } catch (e) {
      final errStr = e.toString();
      if (errStr.contains('401') || errStr.contains('expirado')) {
        final prefs = await SharedPreferences.getInstance();
        final refreshedToken = prefs.getString('school_token');
        if (refreshedToken != null && refreshedToken != _token) {
          _token = refreshedToken;
        }
      }
      debugPrint('Error polling notifications: $e');
    }
  }

  Future<void> showLocalNotification(int id, String title, String body) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'school_notifications_channel',
      'Notificaciones Escolares',
      channelDescription: 'Alertas y comunicados del campus virtual',
      importance: Importance.max,
      priority: Priority.high,
      showWhen: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
    );

    await flutterLocalNotificationsPlugin.show(
      id,
      title,
      body,
      platformChannelSpecifics,
    );
  }
}
