import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;



class Report extends StatefulWidget {
  const Report({super.key});

  @override
  State<Report> createState() => _ReportState();
}

class _ReportState extends State<Report> {
  String _locationMessage = "";
  String _placeName = "Your Location"; 
  bool _isLocationFetched = false;
  bool _isLoading = false;
  bool _isPlaceNameVisible = false; 
  late Timer _timer;
  double _circleScale = 1.0;

  // Fetch current userId from authentication or SharedPreferences
  String currentUserId = "1"; // Replace with actual user ID logic

  Future<void> _getLocation() async {
    setState(() {
      _isLoading = true;
    });

    PermissionStatus permission = await Permission.location.request();
    if (permission.isGranted) {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationMessage = 'Location services are disabled.';
          _isLoading = false;
        });
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best);

      try {
        List<Placemark> placemarks = await placemarkFromCoordinates(
            position.latitude, position.longitude);
        Placemark place = placemarks.first;

        setState(() {
          _placeName = '${place.name}, ${place.locality}, ${place.country}';
          _locationMessage = 'Location sent please wait...';
          _isLocationFetched = true;
          _isPlaceNameVisible = true;
        });

        // Send the location to the database using the actual userId
        _sendLocationToDatabase(currentUserId, _placeName); // Use the actual userId

      } catch (e) {
        setState(() {
          _locationMessage = 'Failed to get location: $e';
        });
      }
    } else {
      setState(() {
        _locationMessage = 'Location permission denied';
      });
    }

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _sendLocationToDatabase(String userId, String address) async {
    try {
      final response = await http.post(
        Uri.parse('http://192.168.100.9/FLUTTER_LOGIN/insert_location.php'), // Replace with your server IP
        body: {
          'id': userId,  // Pass userId instead of username
          'address': address,
        },
      );

      print("Response status: ${response.statusCode}");
      print("Response body: ${response.body}");

      if (response.statusCode == 200) {
        setState(() {
          _locationMessage = 'Help is on the way please wait';
        });
      } else {
        setState(() {
          _locationMessage = 'Failed to send location. Please try again.';
        });
      }
    } catch (e) {
      print("Error: $e");
      setState(() {
        _locationMessage = 'An error occurred. Please try again later.';
      });
    }
  }

  Future<void> _goToMaps() async {
    setState(() {
      _isLoading = true;
    });

    PermissionStatus permission = await Permission.location.request();
    if (permission.isGranted) {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.best);
      String googleMapsUrl =
          'https://www.google.com/maps/search/?api=1&query=${position.latitude},${position.longitude}';
      
      if (await canLaunch(googleMapsUrl)) {
        await launch(googleMapsUrl);
      } else {
        setState(() {
          _locationMessage = 'Could not open Google Maps';
        });
      }
    }

    setState(() {
      _isLoading = false;
    });
  }

  void _onLongPress() {
    setState(() {
      _circleScale = 1.2;
    });
    _timer = Timer(Duration(seconds: 3), () {
      _getLocation();
    });
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    setState(() {
      _circleScale = 1.0;
    });
    _timer.cancel();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade50, 
      body: Center(
        child: SingleChildScrollView(  // Wrap the Column with SingleChildScrollView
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
                    color: Colors.black87,
                  ),
                ),
                Text(
                  'Just hold the button to notify the rescuers',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontFamily: 'Poppins',
                    color: Colors.black54,
                  ),
                ),
                SizedBox(height: 30),

                GestureDetector(
                  onLongPress: _onLongPress,
                  onLongPressEnd: _onLongPressEnd,
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: 200),
                    height: 280 * _circleScale,
                    width: 280 * _circleScale,
                    decoration: BoxDecoration(
                      color: const Color.fromARGB(255, 162, 20, 10),
                      shape: BoxShape.circle,
                      image: DecorationImage(
                        image: AssetImage('assets/sound1.png'),
                        fit: BoxFit.contain,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 30),

                if (_isLoading)
                  CircularProgressIndicator(),
                if (!_isLoading)
                  Text(
                    _locationMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontFamily: 'Poppins',
                      color: Colors.black54,
                    ),
                  ),
                SizedBox(height: 20),

                if (_isPlaceNameVisible)
                  Text(
                    'Your Location: $_placeName',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontFamily: 'Poppins',
                      color: Colors.black87,
                    ),
                  ),
                SizedBox(height: 20),

                if (_isLocationFetched && _isPlaceNameVisible)
                  ElevatedButton(
                    onPressed: _goToMaps,
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      "Go to Maps",
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        color: const Color.fromARGB(255, 0, 0, 0),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ), 
    );
  }
}
