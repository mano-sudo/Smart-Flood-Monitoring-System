import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

class MyLogin extends StatefulWidget {
  const MyLogin({super.key});

  @override
  State<MyLogin> createState() => _MyLoginState();
}

class _MyLoginState extends State<MyLogin> {
  TextEditingController emailController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  bool rememberMe = false;
  bool isLoading = false; // Added to track loading state
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;

  // Function to store login data securely
  Future<void> storeLoginData(Map<String, dynamic> data) async {
    String token = data['token'];
    String expirationTime = data['exp'].toString(); // Expiration date from token (or custom 7 days expiry)

    // Store user data in secure storage
    await _secureStorage.write(key: 'auth_token', value: token); // Consistent key name here
    await _secureStorage.write(key: 'expiration_time', value: expirationTime);
    await _secureStorage.write(key: 'user_id', value: data['id']);
    await _secureStorage.write(key: 'username', value: data['username']);
    await _secureStorage.write(key: 'role', value: data['role'] ?? ''); // Role might be null in some cases
    await _secureStorage.write(key: 'email', value: data['email']);

    // Get FCM token and store it in secure storage
    String? fcmToken = await _firebaseMessaging.getToken();
    print('FCM Token: $fcmToken');
    if (fcmToken != null) {
      await _secureStorage.write(key: 'fcm_token', value: fcmToken); // Store FCM token
      await sendFcmTokenToServer(fcmToken, data['id']); // Send FCM token to the server
    }
  }

  // Function to send FCM token to the server
  Future<void> sendFcmTokenToServer(String fcmToken, String userId) async {
    var url = Uri.parse('http://smfs.somee.com/api/store_fcm_token'); // Your API URL

    try {
      var response = await http.post(
        url,
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json"
        },
        body: jsonEncode({
          "userId": userId,
          "deviceToken": fcmToken,
        }),
      );

      if (response.statusCode == 200) {
        print('FCM token stored successfully');
      } else {
        print('Failed to store FCM token: ${response.statusCode}');
      }
    } catch (e) {
      print('Error sending FCM token: $e');
    }
  }

  // Function to check if the token is valid
  Future<bool> isTokenValid() async {
    String? token = await _secureStorage.read(key: 'auth_token');
    String? expirationTime = await _secureStorage.read(key: 'expiration_time');

    if (token == null || expirationTime == null) return false;

    DateTime tokenExpiration = DateTime.parse(expirationTime);
    DateTime now = DateTime.now();

    if (now.isAfter(tokenExpiration)) {
      await clearStoredData(); // Remove stored data if token expired
      return false;
    }

    return true;
  }

  // Function to clear the stored data (e.g., when token expires)
  Future<void> clearStoredData() async {
    await _secureStorage.delete(key: 'auth_token');
    await _secureStorage.delete(key: 'expiration_time');
    await _secureStorage.delete(key: 'user_id');
    await _secureStorage.delete(key: 'username');
    await _secureStorage.delete(key: 'role');
    await _secureStorage.delete(key: 'email');
    await _secureStorage.delete(key: 'fcm_token'); // Clear FCM token
  }

  // Function to check login status on app startup
  Future<void> checkLoginStatus() async {
    String? token = await _secureStorage.read(key: 'auth_token');
    if (token == null) {
      // No valid token, show login screen
      print("No valid token found, please log in.");
      return;
    }

    String? expirationTime = await _secureStorage.read(key: 'expiration_time');
    if (expirationTime == null) {
      // Expiration time is missing, logout automatically
      await clearStoredData();
      print("No expiration time, logging out.");
      return;
    }

    DateTime tokenExpiration = DateTime.parse(expirationTime);
    DateTime now = DateTime.now();

    String? role = await _secureStorage.read(key: 'role');

    if (now.isAfter(tokenExpiration)) {
      // Token has expired, clear data and force logout
      await clearStoredData();
      print("Token expired, logging out.");
    } else {
      // Token is valid, auto-login the user
      if (role == "User") {
        Navigator.pushReplacementNamed(context, 'navigation_menu');
      } else {
        Navigator.pushReplacementNamed(context, 'navigation_menu1');
      }
    }
  }

  @override
  void initState() {
    super.initState();
    checkLoginStatus(); // Check if the user is already logged in when the app starts
  }

  // Function to handle login
  Future<void> login() async {
    setState(() {
      isLoading = true; // Disable the button
    });

    var url = Uri.parse('http://smfs.somee.com/api/login'); // Your API URL

    try {
      var response = await http.post(
        url,
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json"
        },
        body: jsonEncode({
          "email": emailController.text,
          "password": passwordController.text,
        }),
      );

      if (response.statusCode == 200) {
        var data = json.decode(response.body);

        if (data != null && data['status'] == "success") {
          Fluttertoast.showToast(
            msg: "Login Successful (${data['role']})",
            backgroundColor: Colors.green,
            textColor: Colors.white,
          );

          var userData = data['data'];

          if (userData != null) {
            DateTime expirationDate = DateTime.now().add(Duration(days: 7));
            String expirationTime = expirationDate.toIso8601String();

            await storeLoginData({
              'token': data['token'] ?? '',
              'exp': expirationTime,
              'id': userData['id'] ?? '',
              'username': userData['username'] ?? '',
              'email': userData['email'] ?? '',
              'role': data['role'] ?? '',
            });

            if (data['role'] == "User") {
              Navigator.pushReplacementNamed(context, 'navigation_menu');
            } else {
              Navigator.pushReplacementNamed(context, 'navigation_menu1');
            }
          } else {
            Fluttertoast.showToast(
              msg: "User data is missing",
              backgroundColor: Colors.red,
              textColor: Colors.white,
            );
          }
        } else {
          Fluttertoast.showToast(
            msg: "Invalid credentials",
            backgroundColor: Colors.red,
            textColor: Colors.white,
          );
        }
      } else {
        Fluttertoast.showToast(
          msg: "Server error: ${response.statusCode}",
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: "Connection error: $e",
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      setState(() {
        isLoading = false; // Re-enable the button
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDarkMode
                ? [Colors.black87, Colors.black54] // Dark mode gradient
                : [Color(0xFF7AA9EF), Color(0xFF7AA9EF)], // Light mode gradient
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Image.asset('assets/newbg.png', height: 230),
                  const SizedBox(height: 40),
                  Text(
                    'Smart Flood Monitoring System',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: isDarkMode ? Colors.white : Colors.white,
                      letterSpacing: 1.5,
                      shadows: [
                        Shadow(
                          color: Colors.black45,
                          offset: Offset(2, 2),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'Login to your account',
                    style: TextStyle(fontSize: 18, color: Colors.white70),
                  ),
                  const SizedBox(height: 30),
                  TextField(
                    controller: emailController,
                    decoration: InputDecoration(
                      hintText: 'Email',
                      prefixIcon: Icon(Icons.email, color: Colors.grey[700]),
                      filled: true,
                      fillColor: isDarkMode ? Colors.grey[800] : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      hintText: 'Password',
                      prefixIcon: Icon(Icons.lock, color: Colors.grey[700]),
                      filled: true,
                      fillColor: isDarkMode ? Colors.grey[800] : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Checkbox(
                        value: rememberMe,
                        onChanged: (value) {
                          setState(() {
                            rememberMe = value!;
                          });
                        },
                      ),
                      const Text(
                        'Remember me',
                        style: TextStyle(color: Colors.white),
                      ),
                      Spacer(),
                      TextButton(
                        onPressed: () {},
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : login, // Disable button if loading
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDarkMode ? Colors.white : Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      child: isLoading
                          ? CircularProgressIndicator( // Show loading indicator
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isDarkMode ? Colors.black : Colors.white,
                              ),
                            )
                          : Text(
                              'LOGIN',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDarkMode ? Colors.black : Colors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "Don't have an account? ",
                        style: TextStyle(color: Colors.white),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.pushNamed(context, 'register');
                        },
                        child: const Text(
                          'Sign up',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}