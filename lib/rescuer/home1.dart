import 'package:capstone_project/consts.dart';
import 'package:flutter/material.dart';
import 'package:weather/weather.dart';
import 'dart:async'; // For Timer
import 'package:google_fonts/google_fonts.dart'; 
import 'package:http/http.dart' as http;
import 'dart:convert';

class Home1 extends StatefulWidget {
  const Home1({super.key});

  @override
  State<Home1> createState() => _Home1State();
}

class _Home1State extends State<Home1> {
  final WeatherFactory _wf = WeatherFactory(OPENWEATHER_API_KEY);
  Weather? _weather;
  String? formattedTime; // Nullable formattedTime

  // Example initial water levels
  double waterLevelKatipunan = 0.0; // This will be updated from API (Katipunan)
  double waterLevelSapangGoyo = 0.0;  // This will be updated from API (Sapang Goyo)
  String levelNameKatipunan = 'Normal'; // This will be updated from API (Katipunan)
  String levelNameSapangGoyo = 'Normal'; // This will be updated from API (Sapang Goyo)

  @override
  void initState() {
    super.initState();
    _fetchWeather();
    _fetchWaterLevelData(); // Fetch water level data from API
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        formattedTime = TimeOfDay.now().format(context); // Initialize time after context is available
      });
      _startTimeUpdater(); // Start timer to update time
    });

    // Auto-refresh every 1 second to fetch the latest data
    Timer.periodic(const Duration(seconds: 1), (timer) {
      _fetchWeather();  // Refresh weather data
      _fetchWaterLevelData();  // Refresh water level data
    });
  }

  // Fetch weather information
  Future<void> _fetchWeather() async {
    try {
      Weather w = await _wf.currentWeatherByCityName("City of Marikina");
      setState(() {
        _weather = w;
      });
    } catch (e) {
      print("Error fetching weather: $e");
      setState(() {
        _weather = null; // In case of error, reset to null
      });
    }
  }

// Function to fetch water level data from both sensors (Katipunan and Sapang Goyo)
Future<void> _fetchWaterLevelData() async {
  try {
    // Send the GET requests to both the flood sensors APIs
    final responseKatipunan = await http.get(Uri.parse('http://smfs.somee.com/api/scanner/e027ac7a-25bb-4c12-aa24-05603311a1c2'));
    final responseSapangGoyo = await http.get(Uri.parse('http://smfs.somee.com/api/scanner/a711b9d3-e2d7-45b7-9dc3-59859de24ccb'));

    if (responseKatipunan.statusCode == 200 && responseSapangGoyo.statusCode == 200) {
      // Parse the response JSON for both APIs
      final dataKatipunan = json.decode(responseKatipunan.body);
      final dataSapangGoyo = json.decode(responseSapangGoyo.body);

      setState(() {
        // Update the water levels based on the API responses
        waterLevelKatipunan = (dataKatipunan['waterLevels'] is int) ? (dataKatipunan['waterLevels'] as int).toDouble() : (dataKatipunan['waterLevels'] ?? 0.0).toDouble();
        waterLevelSapangGoyo = (dataSapangGoyo['waterLevels'] is int) ? (dataSapangGoyo['waterLevels'] as int).toDouble() : (dataSapangGoyo['waterLevels'] ?? 0.0).toDouble();

        if (waterLevelKatipunan < 0) waterLevelKatipunan = 0;
        if (waterLevelSapangGoyo < 0) waterLevelSapangGoyo = 0;

        // Update the level names based on the water level values
        levelNameSapangGoyo = _getWaterLevelStatusSapangGoyo(waterLevelSapangGoyo);
        levelNameKatipunan = _getWaterLevelStatusKatipunan(waterLevelKatipunan, levelNameSapangGoyo);
      });
    } else {
      print('Failed to fetch water level data');
    }
  } catch (e) {
    print('Error fetching water level data: $e');
  }
}

// Function to determine the water level status for Sapang Goyo
String _getWaterLevelStatusSapangGoyo(double waterLevel) {
  if (waterLevel <= 3.0) {
    return 'Normal';
  } else if (waterLevel <= 5.0) {
    return 'Warning';
  } else {
    return 'Danger';
  }
}

// Function to determine the water level status for Katipunan
String _getWaterLevelStatusKatipunan(double waterLevel, String sapangGoyoStatus) {
  if (sapangGoyoStatus == 'Danger') {
    if (waterLevel == 1.0) {
    return 'Danger';
    } else if (waterLevel > 1) {
      return 'Danger';
    }
    else{
      return 'Warning';
    }
  } else if (waterLevel <= 0.0) {
    return 'Normal';
  }else{
    return "Danger";
  }

}

  // Update time every minute
  void _startTimeUpdater() {
    Timer.periodic(const Duration(minutes: 1), (timer) {
      setState(() {
        formattedTime = TimeOfDay.now().format(context); // Update time every minute
      });
    });
  }

  // Function to get background color based on water level
  Color _getWaterFlowLevelBackgroundColor(String levelName) {
    switch (levelName) {
      case 'Normal':
        return Colors.green.shade300;
      case 'Warning':
        return Colors.orange.shade300;
      case 'Danger':
        return Colors.red.shade300;
      default:
        return Colors.grey.shade300;
    }
  }

  // Function to get text color based on water level
  Color _getTextColor(String levelName) {
    switch (levelName) {
      case 'Normal':
        return Colors.white;
      case 'Warning':
        return Colors.black;
      case 'Danger':
        return Colors.white;
      default:
        return Colors.black;
    }
  }

  // Function to get GIF height based on water level
  double _getGifHeight(String levelName) {
    switch (levelName) {
      case 'Normal':
        return 50.0; // Small height
      case 'Warning':
        return 150.0; // Medium height
      case 'Danger':
        return 250.0; // Large height
      default:
        return 50.0; // Default small height
    }
  }

void _showEmergencyNumbers(BuildContext context) {
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20), // Softer edges
        ),
        backgroundColor: Colors.white, // Clean, modern background
        title: Column(
          children: [
            Container(
              padding: EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: const Color.fromARGB(255, 255, 255, 255), // Light red background
                borderRadius: BorderRadius.circular(15),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset('assets/p1.png', height: 80, width: 80),
                  SizedBox(width: 30),
                  Image.asset('assets/p2.png', height: 80, width: 80),
                ],
              ),
            ),
            SizedBox(height: 15),
            Text(
              'Emergency & Hotline Numbers',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 10),
            Text(
              'In case there is no internet, you can call these numbers directly.',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.redAccent,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              _buildEmergencyTile("BDRRM", "0916 75731345"),
              Divider(thickness: 1, color: Colors.grey.shade300),
              _buildEmergencyTile("PANSOL FIRE", "0998 9601676"),
            ],
          ),
        ),
      );
    },
  );
}


// Helper function to create emergency contact tiles
Widget _buildEmergencyTile(String name, String number) {
  return Container(
    padding: EdgeInsets.symmetric(vertical: 10, horizontal: 15),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      color: Colors.grey.shade100,
      boxShadow: [
        BoxShadow(
          color: Colors.black12,
          blurRadius: 3,
          spreadRadius: 1,
        )
      ],
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          name,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Text(
          number,
          style: TextStyle(color: Colors.blue.shade700, fontSize: 16),
        ),
      ],
    ),
  );
}


 @override
Widget build(BuildContext context) {
  bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
  return Scaffold(
    backgroundColor: isDarkMode ? Colors.black : Colors.white,
appBar: AppBar(
  automaticallyImplyLeading: false, // Removes back button
  backgroundColor: isDarkMode ? Colors.black : const Color.fromARGB(255, 255, 255, 255), // Matches screen background
  elevation: 0, // Removes shadow for a cleaner look
  title: Text(
    'Sinfarosa',
    style: GoogleFonts.pacifico(
      fontSize: 28,
      fontWeight: FontWeight.w500,
      color: isDarkMode ? Colors.white : Colors.black,
    ),
  ),
  actions: [
    // Red Telephone Button (Smaller Size)
    Padding(
      padding: const EdgeInsets.only(right: 10), // Add some spacing
      child: Container(
        width: 40, // Smaller width
        height: 40, // Smaller height
        decoration: BoxDecoration(
          color: const Color.fromARGB(255, 114, 240, 75), // Red background
          shape: BoxShape.circle, // Circular shape
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2), // Add a subtle shadow
              blurRadius: 5,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: IconButton(
          icon: Icon(Icons.phone, color: Colors.white), // White telephone icon
          iconSize: 20, // Smaller icon size
          onPressed: () => _showEmergencyNumbers(context),
        ),
      ),
    ),
  ],
),
    body: SafeArea(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              _buildWeatherWidget(isDarkMode),
              const SizedBox(height: 20),
              _buildForecastWidget(isDarkMode),
            ],
          ),
        ),
      ),
    ),
  );
}

  // Build the weather widget
  Widget _buildWeatherWidget(bool isDarkMode) {
    if (_weather == null) {
      return Center(
        child: CircularProgressIndicator(
          color: isDarkMode ? Colors.white : Colors.blueAccent,
        ),
      );
    } else {
      return Container(
        decoration: BoxDecoration(
          color: isDarkMode ? Colors.grey.shade800 : Colors.blueAccent,
          borderRadius: BorderRadius.circular(20),
          gradient: isDarkMode
              ? null
              : const LinearGradient(
                  colors: [Color(0xFF4A90E2), Color(0xFF56CCF2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                      "Barangay \nPansol",
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode ? Colors.white : Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis, // Prevent overflow with ellipsis
                      ),
                      const SizedBox(height: 5),
                      Text(
                        _weather?.weatherDescription?.toUpperCase() ?? '',
                        style: TextStyle(
                          fontSize: 16,
                          color: isDarkMode ? Colors.white70 : Colors.white70,
                        ),
                        overflow: TextOverflow.ellipsis, // Prevent overflow with ellipsis
                      ),
                    ],
                  ),
                ),
                Text(
                  '${_weather?.temperature?.celsius?.toStringAsFixed(1)}°C',
                  style: TextStyle(
                    fontSize: 50,
                    fontWeight: FontWeight.bold,
                    color: isDarkMode ? Colors.white : Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildWeatherDetail(
                  icon: Icons.thermostat,
                  label: 'Min Temp',
                  value: '${_weather?.tempMin?.celsius?.toStringAsFixed(1)}°C',
                  isDarkMode: isDarkMode,
                ),
                _buildWeatherDetail(
                  icon: Icons.thermostat,
                  label: 'Max Temp',
                  value: '${_weather?.tempMax?.celsius?.toStringAsFixed(1)}°C',
                  isDarkMode: isDarkMode,
                ),
                _buildWeatherDetail(
                  icon: Icons.water_drop,
                  label: 'Humidity',
                  value: '${_weather?.humidity ?? 0}%',
                  isDarkMode: isDarkMode,
                ),
              ],
            ),
          ],
        ),
      );
    }
  }

  // Helper method to create weather details
  Widget _buildWeatherDetail({
    required IconData icon,
    required String label,
    required String value,
    required bool isDarkMode,
  }) {
    return Column(
      children: [
        Icon(icon, color: isDarkMode ? Colors.white : Colors.white, size: 28),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: isDarkMode ? Colors.white70 : Colors.white70,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isDarkMode ? Colors.white : Colors.white,
          ),
        ),
      ],
    );
  }

Widget _buildForecastWidget(bool isDarkMode) {
  return SingleChildScrollView(
    child: Column(
      children: [
        // Sapang Goyo River Container
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.grey.shade800 : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: IntrinsicHeight(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/waterflow.gif',
                      height: _getGifHeight(levelNameSapangGoyo),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.water, color: Colors.teal),
                            const SizedBox(width: 5),
                            const Text(
                              "Sapang Goryo River",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          "Time: ${formattedTime ?? "Loading..."}",
                          style: TextStyle(
                              color: isDarkMode ? Colors.white70 : Colors.black54),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          decoration: BoxDecoration(
                            color: _getWaterFlowLevelBackgroundColor(levelNameSapangGoyo),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            levelNameSapangGoyo,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _getTextColor(levelNameSapangGoyo),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.arrow_forward, color: Colors.black54),
                        const SizedBox(width: 10),
                        Text(
                          "Depth: ${waterLevelSapangGoyo.toStringAsFixed(1)}",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Katipunan Extension Container
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDarkMode ? Colors.grey.shade800 : Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: IntrinsicHeight(
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/waterflow.gif',
                      height: _getGifHeight(levelNameKatipunan),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.location_on, color: Colors.blueAccent),
                            const SizedBox(width: 5),
                            const Text(
                              "Katipunan Extension",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          "Time: ${formattedTime ?? "Loading..."}",
                          style: TextStyle(
                              color: isDarkMode ? Colors.white70 : Colors.black54),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 8),
                          decoration: BoxDecoration(
                            color: _getWaterFlowLevelBackgroundColor(levelNameKatipunan),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            levelNameKatipunan,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _getTextColor(levelNameKatipunan),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.arrow_forward, color: Colors.black54),
                        const SizedBox(width: 10),
                        Text(
                          "Depth: ${waterLevelKatipunan.toStringAsFixed(1)}",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 30),
      ],
    ),
  );
}
}