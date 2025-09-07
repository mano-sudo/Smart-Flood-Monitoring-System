import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:capstone_project/consts.dart';
import 'package:flutter/material.dart';
import 'package:weather/weather.dart';
import 'dart:async'; // For Timer
import 'package:google_fonts/google_fonts.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final WeatherFactory _wf = WeatherFactory(OPENWEATHER_API_KEY);
  Weather? _weather;
  String? formattedTime; // Nullable formattedTime

  // Example initial water levels
  double waterLevelKatipunan = 0.0; // This will be updated from API (Katipunan)
  double waterLevelSapangGoyo = 0.0;  // This will be updated from API (Sapang Goyo)
  String levelNameKatipunan = 'No Warning'; // This will be updated from API (Katipunan)
  String levelNameSapangGoyo = 'No Warning'; // This will be updated from API (Sapang Goyo)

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
      Weather w = await _wf.currentWeatherByCityName("Quezon City");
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

          // Update the level names based on the levelId
          levelNameKatipunan = _mapLevelIdToWarning(dataKatipunan['levelId']);
          levelNameSapangGoyo = _mapLevelIdToWarning(dataSapangGoyo['levelId']);
        });
      } else {
        print('Failed to fetch water level data');
      }
    } catch (e) {
      print('Error fetching water level data: $e');
    }
  }

  // Map the levelId to a corresponding warning level
  String _mapLevelIdToWarning(int levelId) {
    switch (levelId) {
      case 1:
        return 'No Warning';
      case 2:
        return 'Level 1: Warning';
      case 3:
        return 'Level 2: Danger';
      case 4:
        return 'Level 3: Force Evacuation';
      default:
        return 'No Warning';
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
      case 'No Warning':
        return Colors.green.shade300;
      case 'Level 1: Warning':
        return Colors.orange.shade300;
      case 'Level 2: Danger':
        return Colors.red.shade300;
      case 'Level 3: Force Evacuation':
        return Colors.red.shade700;
      default:
        return Colors.grey.shade300;
    }
  }

  // Function to get text color based on water level
  Color _getTextColor(String levelName) {
    switch (levelName) {
      case 'No Warning':
        return Colors.white;
      case 'Level 1: Warning':
        return Colors.black;
      case 'Level 2: Danger':
        return Colors.white;
      case 'Level 3: Force Evacuation':
        return Colors.white;
      default:
        return Colors.black;
    }
  }

  // Function to get GIF height based on water level
  double _getGifHeight(String levelName) {
    switch (levelName) {
      case 'No Warning':
        return 50.0; // Small height
      case 'Level 1: Warning':
        return 120.0; // Medium height
      case 'Level 2: Danger':
        return 200.0; // Large height
      case 'Level 3: Force Evacuation':
        return 250.0; // Extra large height
      default:
        return 50.0; // Default small height
    }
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
      ),
body: SafeArea(
  child: SingleChildScrollView(
    physics: const BouncingScrollPhysics(),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.0), // Adjusted horizontal padding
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _weather?.areaName ?? 'Unknown Location',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: isDarkMode ? Colors.white : Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _weather?.weatherDescription?.toUpperCase() ?? '',
                      style: TextStyle(
                        fontSize: 16,
                        color: isDarkMode ? Colors.white70 : Colors.white70,
                      ),
                    ),
                  ],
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
  return Column(
    children: [
      // First Forecast Section: Katipunan Extension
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
        child: Stack(
          children: [
            // Background GIF for Katipunan
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Image.asset(
                'assets/waterflow.gif',
                height: _getGifHeight(levelNameKatipunan),
                fit: BoxFit.cover,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Katipunan Extension",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      "Time: ${formattedTime ?? "Loading..."}",
                      style: TextStyle(color: isDarkMode ? Colors.white : Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
                    const Icon(Icons.arrow_forward, color: Colors.black),
                    const SizedBox(width: 10),
                    // Wrap the text in Expanded to avoid overflow
                    Expanded(
                      child: Text(
  "Depth: ${waterLevelKatipunan.toStringAsFixed(0) ?? '0'}", // Default to '0.0' if null
  style: const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 16,
  ),
),

                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ],
        ),
      ),

      const SizedBox(height: 20), // Add space between forecast sections

      // Second Forecast Section: Sapang Goyo River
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
        child: Stack(
          children: [
            // Background GIF for Sapang Goyo
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Image.asset(
                'assets/waterflow.gif',
                height: _getGifHeight(levelNameSapangGoyo),
                fit: BoxFit.cover,
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Sapang Goyo River",
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      "Time: ${formattedTime ?? "Loading..."}",
                      style: TextStyle(color: isDarkMode ? Colors.white : Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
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
                    const Icon(Icons.arrow_forward, color: Colors.black),
                    const SizedBox(width: 10),
                    // Wrap the text in Expanded to avoid overflow
                    Expanded(
                      child: Text(
  "Depth: ${waterLevelSapangGoyo.toStringAsFixed(0) ?? '0.0'}",
  style: const TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 16,
  ),
),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
          ],
        ),
      ),
    ],
  );
}
}

