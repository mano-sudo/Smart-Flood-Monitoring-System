import 'dart:async'; // Import for Timer
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:capstone_project/login.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:capstone_project/rescuer/editprofile1.dart';
import 'package:capstone_project/rescuer/editpassword1.dart';
import '../main.dart';

class Settings1 extends StatefulWidget {
  const Settings1({super.key});

  @override
  _Settings1State createState() => _Settings1State();
}

class _Settings1State extends State<Settings1> {
  String? fullName;
  String? profileImage;
  String? token;
  String? userId;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  Timer? _tokenCheckTimer; // Timer for auto-refresh

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _startTokenCheckTimer(); // Start the timer when the widget is initialized
  }

  @override
  void dispose() {
    _tokenCheckTimer?.cancel(); // Cancel the timer when the widget is disposed
    super.dispose();
  }

  // Start a timer to periodically check the token
  void _startTokenCheckTimer() {
    _tokenCheckTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      await _checkTokenValidity();
    });
  }

  // Check if the token is valid
  Future<void> _checkTokenValidity() async {
    token = await _secureStorage.read(key: 'auth_token');
    if (token == null && mounted) {
      // If the token is null, navigate to the login screen
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const MyLogin()),
        (route) => false,
      );
    }
  }

  Future<void> _fetchUserData() async {
    try {
      token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        print('[DEBUG] Token is null');
        return;
      }

      final response = await http.get(
        Uri.parse('http://smfs.somee.com/api/user/me'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          fullName = data['fullname'] ?? 'Unknown User';
          profileImage = data['profileImage'];
          userId = data['id'].toString();
        });
        print('[DEBUG] User data fetched successfully. userId: $userId');
      } else {
        print('[DEBUG] Failed to fetch user data. Status code: ${response.statusCode}');
      }
    } catch (e) {
      print('[ERROR] Exception: $e');
    }
  }

  Future<void> _logout(BuildContext context) async {
    try {
      // Ensure the token is not null
      token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        print('[DEBUG] No valid token found, please log in.');
        // Navigate to the login screen if the token is null
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const MyLogin()),
            (route) => false,
          );
        }
        return;
      }

      // Retrieve the FCM token from secure storage
      String? fcmToken = await _secureStorage.read(key: 'fcm_token');

      if (fcmToken != null) {
        // Send a logout request to the backend
        final response = await http.post(
          Uri.parse('http://smfs.somee.com/api/logout?token=$fcmToken'),
          headers: {'Authorization': 'Bearer $token'},
        );

        if (response.statusCode == 200) {
          print('[DEBUG] Logout successful on the backend.');
        } else {
          print('[DEBUG] Failed to logout on the backend. Status code: ${response.statusCode}');
        }
      } else {
        print('[DEBUG] FCM token is null. Cannot send logout request.');
      }

      // Delete all local data from secure storage
      await _secureStorage.deleteAll();

      // Check if the widget is still mounted before navigating
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const MyLogin()),
          (route) => false,
        );
      }
    } catch (e) {
      print('[ERROR] Exception during logout: $e');
      // If an exception occurs, ensure the user is redirected to the login screen
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const MyLogin()),
          (route) => false,
        );
      }
    }
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Are you sure?'),
        content: const Text('Do you really want to log out?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(context).pop(); // Close the dialog
              await _logout(context); // Call the logout method
            },
            child: const Text('Yes'),
          ),
        ],
      ),
    );
  }

  String _getInitials() {
    if (fullName == null || fullName!.isEmpty) return '?';
    List<String> names = fullName!.split(' ');
    return names.first[0].toUpperCase() +
        (names.length > 1 ? names.last[0].toUpperCase() : '');
  }

  @override
  Widget build(BuildContext context) {
    var themeProvider = Provider.of<ThemeProvider>(context);
    bool isDarkMode = themeProvider.isDarkMode;

    return WillPopScope(
      onWillPop: () async {
        _fetchUserData();
        return true;
      },
      child: Scaffold(
        backgroundColor: isDarkMode ? Colors.black : Colors.white,
        appBar: AppBar(
          backgroundColor: isDarkMode ? Colors.black : Colors.white,
          title: Text('Settings', style: TextStyle(color: isDarkMode ? Colors.white : Colors.black)),
          iconTheme: IconThemeData(color: isDarkMode ? Colors.white : Colors.black),
        ),
        body: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 79, 187, 255),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 35,
                        backgroundColor: Colors.white,
                        backgroundImage: profileImage != null && profileImage!.isNotEmpty
                            ? NetworkImage(profileImage!)
                            : null,
                        child: (profileImage == null || profileImage!.isEmpty)
                            ? Text(
                                _getInitials(),
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.orange),
                              )
                            : null,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          fullName ?? 'Loading...',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _buildSettingsOption(Icons.person, 'Edit Profile', 'Update your profile information', () {
                  Navigator.push(context, MaterialPageRoute(builder: (context) => EditProfile1())).then((_) => _fetchUserData());
                }),
                _buildSettingsOption(Icons.lock, 'Change Password', 'Update your password', () {
                  if (userId != null) {
                    print('[DEBUG] Navigating to EditPassword1 with userId: $userId');
                    Navigator.push(context, MaterialPageRoute(builder: (context) => EditPassword1(userId: userId!)));
                  } else {
                    print('[DEBUG] userId is null. Cannot navigate to EditPassword1.');
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User data not loaded yet.')));
                  }
                }),
                const Divider(),
                SwitchListTile(
                  title: Text('Dark Mode', style: TextStyle(color: isDarkMode ? Colors.white : Colors.black)),
                  value: themeProvider.isDarkMode,
                  onChanged: (value) => themeProvider.toggleDarkMode(),
                  activeColor: Colors.blue,
                ),
                const Divider(),
                _buildSettingsOption(Icons.logout, 'Sign Out', '', () => _confirmLogout(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsOption(IconData icon, String title, String subtitle, VoidCallback onTap) => ListTile(
        leading: Icon(icon, color: Colors.blue),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: subtitle.isNotEmpty ? Text(subtitle, style: const TextStyle(fontSize: 12)) : null,
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      );
}