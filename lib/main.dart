import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:capstone_project/navigation_menu.dart';
import 'package:capstone_project/pages/nagivation_menu1.dart';
import 'package:capstone_project/login.dart';
import 'package:capstone_project/register.dart';
import 'package:capstone_project/splash_screen.dart';

// ✅ ThemeProvider that loads dark mode before the app starts
class ThemeProvider extends ChangeNotifier {
  bool _isDarkMode = false;

  bool get isDarkMode => _isDarkMode;

  ThemeProvider() {
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool('darkMode') ?? false;
    notifyListeners(); // 🚀 Ensures UI updates
  }

  void toggleDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = !_isDarkMode;
    await prefs.setBool('darkMode', _isDarkMode);
    notifyListeners(); // 🚀 Ensures UI updates
  }
}

// ✅ Background FCM Handler (Must be top-level function)
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("🔹 Handling background message: ${message.notification?.title}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized(); // 🚨 Ensures Firebase and SharedPreferences load first
  await Firebase.initializeApp(); // ✅ Initialize Firebase
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler); // 🔹 Handle background messages

  runApp(
    ChangeNotifierProvider(
      create: (context) => ThemeProvider(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin;

  @override
  void initState() {
    super.initState();
    _initializeFCM();
    _initializeNotifications();
  }

  // ✅ Initialize Local Notifications for Foreground Messages
  void _initializeNotifications() {
    flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
    );

    flutterLocalNotificationsPlugin.initialize(settings);
  }

  // ✅ FCM Setup for Handling Notifications
  void _initializeFCM() {
    FirebaseMessaging.instance.requestPermission(); // 🔹 Request notification permission

    // ✅ Handle Foreground Notifications
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print("📩 Foreground message received: ${message.notification?.title}");

      if (message.notification != null) {
        _showLocalNotification(
          message.notification!.title!,
          message.notification!.body!,
        );
      }
    });

    // ✅ Handle Notification Clicked when in Background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print("🔹 User clicked on a background notification: ${message.notification?.title}");
    });

    // ✅ Handle Notification Clicked when App was Closed
    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print("🔹 App opened from terminated state by a notification");
      }
    });
  }

  // ✅ Show Local Notification in Foreground
  void _showLocalNotification(String title, String body) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'channel_id',
      'channel_name',
      importance: Importance.high,
      priority: Priority.high,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await flutterLocalNotificationsPlugin.show(
      0,
      title,
      body,
      notificationDetails,
    );
  }

  @override
  Widget build(BuildContext context) {
    var themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light, // ✅ Whole app updates
      initialRoute: 'splash_screen',
      routes: {
        'login': (context) => const MyLogin(),
        'register': (context) => const MyRegister(),
        'navigation_menu': (context) => const NavigationMenu(),
        'navigation_menu1': (context) => const NavigationMenu1(),
      },
      home: const SplashScreen(),
    );
  }
}
