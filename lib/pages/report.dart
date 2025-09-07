import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:capstone_project/pages/chatlist.dart';

class Report extends StatefulWidget {
  const Report({super.key});

  @override
  State<Report> createState() => _ReportState();
}

class _ReportState extends State<Report> {
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  String _locationMessage = "";
  String _placeName = "Your Location";
  bool _isLoading = false;
  late Timer _timer;
  double _circleScale = 1.0;
  late Timer _statusCheckTimer;

  String currentUserId = "4dd71171-5e40-4e2f-a69c-d0d7af138d6e"; // Replace with the authenticated user's ID

  @override
  void initState() {
    super.initState();
    // Start a timer to periodically check the status of the emergency request
    _statusCheckTimer = Timer.periodic(Duration(seconds: 10), (timer) {
      _checkStatusAndNavigate();
    });
  }

  @override
  void dispose() {
    _statusCheckTimer.cancel(); // Cancel the timer to avoid memory leaks
    super.dispose();
  }

  // Method to fetch the current location
  Future<void> _getLocation() async {
    setState(() => _isLoading = true);

    // Check if the user has a pending or ongoing request
    bool hasPendingOrOngoingRequest = await _checkPendingRequest();
    if (hasPendingOrOngoingRequest) {
      setState(() {
        _locationMessage = 'You already have a pending or ongoing request. Please wait until it is completed.';
        _isLoading = false;
      });
      return;
    }

    PermissionStatus permission = await Permission.location.request();

    if (permission.isGranted) {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationMessage = 'Location services are disabled. Please enable them to proceed.';
          _isLoading = false;
        });
        return;
      }

      try {
        // Fetch the current position with high accuracy
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.bestForNavigation,
        ).timeout(Duration(seconds: 10)); // Add a timeout of 10 seconds

        // Log the raw GPS data for debugging
        print("Raw GPS Data - Latitude: ${position.latitude}, Longitude: ${position.longitude}, Accuracy: ${position.accuracy} meters");

        // Reverse geocode the coordinates to get a human-readable address (optional)
        List<Placemark> placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
        Placemark place = placemarks.first;

        setState(() {
          _placeName = '${place.name}, ${place.locality}, ${place.country}';  // or use latitude and longitude if preferred
          _locationMessage = 'Location sent, please wait...';
        });

        // Optionally, send location as latitude and longitude
        String location = '${position.latitude}, ${position.longitude}';  // Send latitude and longitude if that's your preference
        _sendLocationToApi(currentUserId, location);  // Send either the address or coordinates to API

      } on TimeoutException {
        setState(() => _locationMessage = 'Location request timed out due to slow internet. Try again later.');
      } catch (e) {
        setState(() => _locationMessage = 'Failed to get location: $e');
      }
    } else {
      setState(() => _locationMessage = 'Location permission denied. Please allow permission to access your location.');
    }

    setState(() => _isLoading = false);
  }

  // Method to check if the user has a pending or ongoing request
  Future<bool> _checkPendingRequest() async {
    try {
      String? token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        return false;
      }

      final response = await http.get(
        Uri.parse('http://smfs.somee.com/api/emergency/list'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        for (var report in data) {
          // Check if the report belongs to the authenticated user and has a status of "Pending" or "Ongoing"
          if (report['user']['id'] == currentUserId &&
              (report['status'] == 'Pending' || report['status'] == 'Ongoing')) {
            return true; // User has a pending or ongoing request
          }
        }
      }
    } catch (e) {
      print("Error checking pending request: $e");
    }
    return false; // No pending or ongoing request found
  }

  // Method to send the location to the online API
  Future<void> _sendLocationToApi(String userId, String location) async {
    setState(() {
      _isLoading = true;
      _locationMessage = 'Sending your report...';
    });

    try {
      // Retrieve the stored token from secure storage
      String? token = await _secureStorage.read(key: 'auth_token');

      // Ensure that the token is not null
      if (token == null) {
        setState(() {
          _locationMessage = 'No authorization token found. Please log in again.';
        });
        return;
      }

      // Create headers with the Authorization token
      Map<String, String> headers = {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

      // Prepare the body as a JSON
      Map<String, dynamic> body = {
        "location": location,  // Send either address or coordinates
      };

      // Convert the body to JSON
      String bodyJson = json.encode(body);

      // Send the POST request
      final response = await http.post(
        Uri.parse('http://smfs.somee.com/api/emergency/add'), // Your API endpoint
        headers: headers,
        body: bodyJson, // Pass the JSON body
      );

      // Handle the response
      setState(() {
        if (response.statusCode == 200) {
          _locationMessage = 'Help is on the way, please wait';
        } else {
          // Print the error response for debugging
          print("Error response: ${response.body}");
          _locationMessage = 'Failed to send location. Server returned: ${response.statusCode}';
        }
      });
    } catch (e) {
      print("Error: $e"); // Log the error for better debugging
      setState(() {
        _locationMessage = 'An error occurred. Please try again later.';
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Method to check the status and navigate to messenger if status is Ongoing
 Future<void> _checkStatusAndNavigate() async {
    try {
      String? token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        return;
      }

      final response = await http.get(
        Uri.parse('http://smfs.somee.com/api/emergency/list'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        for (var report in data) {
          // Check if the report belongs to the authenticated user and has a status of "Ongoing"
          if (report['user']['id'] == currentUserId && report['status'] == 'Ongoing') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => ChatListScreen()),
            );
            break; // Stop checking once the ongoing request is found
          }
        }
      }
    } catch (e) {
      print("Error checking status: $e");
    }
  }


  // Handle long press for sending location
  void _onLongPress() {
    setState(() => _circleScale = 1.2);
    _timer = Timer(const Duration(seconds: 3), _getLocation); // Wait for 3 seconds before fetching location
  }

  // Reset circle scale on long press end
  void _onLongPressEnd(LongPressEndDetails details) {
    setState(() => _circleScale = 1.0);
    _timer.cancel();
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDarkMode ? Colors.black : Colors.white,
      body: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Emergency help \nneeded?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Poppins',
                    color: isDarkMode ? Colors.white : Colors.black87,
                  ),
                ),
                Text(
                  'Just hold the button to notify the rescuers',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontFamily: 'Poppins',
                    color: isDarkMode ? Colors.white70 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 30),
                GestureDetector(
                  onLongPress: _onLongPress,
                  onLongPressEnd: _onLongPressEnd,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 280 * _circleScale,
                    width: 280 * _circleScale,
                    decoration: BoxDecoration(
                      color: const Color.fromARGB(255, 172, 43, 34),
                      shape: BoxShape.circle,
                      image: const DecorationImage(
                        image: AssetImage('assets/sound1.png'),
                        fit: BoxFit.contain,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 30),
                if (_isLoading) const CircularProgressIndicator(),
                if (!_isLoading)
                  Text(
                    _locationMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontFamily: 'Poppins',
                      color: isDarkMode ? Colors.white70 : Colors.black54,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Method to store token when user logs in
  Future<void> storeToken(String token) async {
    await _secureStorage.write(key: 'auth_token', value: token);
  }
}
