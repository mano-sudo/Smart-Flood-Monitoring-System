import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:capstone_project/rescuer/messenger1.dart'; // Messenger1
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Report1 extends StatefulWidget {
  const Report1({super.key});

  @override
  State<Report1> createState() => _Report1State();
}

class _Report1State extends State<Report1> {
  List<Map<String, dynamic>> reports = [];
  bool isLoading = true;
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  Timer? _timer; // Declare a Timer instance to trigger auto-refresh

  @override
  void initState() {
    super.initState();
    fetchReports();

    // Set the timer to fetch reports every 5 seconds
    _timer = Timer.periodic(Duration(seconds: 5), (_) {
      fetchReports(); // Call fetchReports every 5 seconds
    });
  }

  // Fetch the reports from the API
  Future<void> fetchReports() async {
    const url = 'http://smfs.somee.com/api/emergency/list'; // Change IP if needed

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        setState(() {
          reports = data.cast<Map<String, dynamic>>(); // Update reports list
          isLoading = false;
        });
      } else {
        throw Exception('Failed to load reports');
      }
    } catch (e) {
      setState(() {
        isLoading = false;
      });
      print('Error fetching reports: $e');
    }
  }

  // Function to update the report status via API
  Future<void> updateReportStatus(String reportId, String newStatus) async {
    final url = 'http://smfs.somee.com/api/emergency/edit/$reportId';

    try {
      String? token = await _secureStorage.read(key: 'auth_token');

      final response = await http.put(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token', // Set the content type as JSON
        },
        body: jsonEncode({'status': newStatus}), // Include the new status in the body
      );

      if (response.statusCode == 200) {
        print('Status updated successfully');
      } else {
        print('Failed to update status. Response: ${response.body}');
      }
    } catch (e) {
      print('Error updating report status: $e');
    }
  }

  // Function to store the participantId and name via API
  Future<void> storeParticipantId(String name, String participantId, String reportId, String address) async {
    const url = 'http://smfs.somee.com/api/messaging/add'; // The provided API URL

    try {
      // Get the authentication token from secure storage
      String? token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        print('Error: No token found');
        _showDialog("Error", "No authorization token found.");
        return;
      }

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token', // Add the Authorization header
        },
        body: jsonEncode({
          'name': name, // Pass name here
          'participantId': [participantId], // Pass participantId as an array
        }),
      );

      // Log the request body
      print('Request Body: ${jsonEncode({
        'name': name,
        'participantId': [participantId],
      })}');

      // Check if the response is successful (status code 200)
      if (response.statusCode == 200) {
        final Map<String, dynamic> responseBody = jsonDecode(response.body);
        print('Response Body: $responseBody'); // Log the full response for debugging

        if (responseBody['status'] == 'success') {
          // If status is success, we have successfully added the participant
          String inboxId = responseBody['inboxId'] ?? '';
          print('Participant added successfully. Inbox ID: $inboxId');

          // Navigate to Messenger1 with the inboxId
          _navigateToMessenger(reportId, name, address, participantId, inboxId);
        } else {
          // Handle failure based on API response
          print('Failed to add participant: ${responseBody['message'] ?? 'Unknown error'}');
          _showDialog("Error", "Failed to add participant ID. Please try again.");
        }
      } else {
        // Log and show the error if the response status is not 200
        print('Failed to store Participant ID. Response: ${response.body}');
        _showDialog("Error", "Failed to store participant ID. Please try again.");
      }
    } catch (e) {
      print('Error storing Participant ID: $e');
      _showDialog("Error", "An error occurred while adding participant ID.");
    }
  }

  // Function to show a dialog with success or error message
  void _showDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Close the dialog
              },
              child: Text('OK'),
            ),
          ],
        );
      },
    );
  }

  // Navigate to the messenger page after updating the status
  void _navigateToMessenger(String reportId, String username, String address, String participantId, String inboxId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Messenger1(
          reportId: reportId, // Pass the reportId as a string
          username: username,
          address: address,
          participantId: participantId, // Pass the participantId here
          inboxId: inboxId, // Pass the inboxId here
        ),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel(); // Cancel the timer when the widget is disposed
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? Colors.black : Colors.white,
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 30.0),
              child: Text(
                'Reports Pending \nAction',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Poppins',
                  color: isDarkMode ? Colors.white : Colors.black87,
                ),
              ),
            ),
            Text(
              'Check the incoming reports and take necessary action.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontFamily: 'Poppins',
                color: isDarkMode ? Colors.white70 : Colors.black54,
              ),
            ),
            const SizedBox(height: 0),
            isLoading
                ? const Center(child: CircularProgressIndicator())
                : Expanded(
                    child: ListView.builder(
                      itemCount: reports.length,
                      itemBuilder: (context, index) {
                        final report = reports[index];
                        final reportId = report['id'].toString(); // Ensure it's a string
                        final username = report['user']['fullname'] ?? 'Unknown'; // Corrected field name
                        final address = report['location'] ?? 'No address provided';
                        final status = report['status'] ?? 'No status'; // Fetch status

                        // Determine the next status
                        String nextStatus;
                        String buttonText;
                        if (status == 'Pending') {
                          nextStatus = 'Ongoing';
                          buttonText = 'Start Action';
                        } else if (status == 'Ongoing') {
                          nextStatus = 'Done';
                          buttonText = 'Complete Action';
                        } else {
                          nextStatus = 'Ongoing';
                          buttonText = 'Re-Open Action'; // To switch back to Ongoing
                        }

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          elevation: 5,
                          color: isDarkMode ? Colors.grey[850] : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(15),
                            title: Text(
                              username,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Poppins',
                                color: isDarkMode ? Colors.white : Colors.black87,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  address,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontFamily: 'Poppins',
                                    color: isDarkMode ? Colors.white70 : Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Status: $status', // Display the status here
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontFamily: 'Poppins',
                                    color: isDarkMode ? Colors.white70 : Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                            trailing: ElevatedButton(
                              onPressed: () async {
                                // Prevent navigation if the status is 'Done'
                                if (status == 'Done') return;

                                // Update the status when the button is pressed
                                await updateReportStatus(reportId, nextStatus);

                                // Update the local report status and change the button text
                                setState(() {
                                  reports[index]['status'] = nextStatus;
                                });

                                // If the status is now 'Ongoing', navigate to the messenger page
                                if (nextStatus == 'Ongoing') {
                                  // Extract participantId and name from the report
                                  String participantId = report['user']['id'].toString(); // or however you get the participantId
                                  String name = report['user']['fullname'] ?? 'Unknown'; // Assuming fullname is the name

                                  // Store the participantId using the API
                                  await storeParticipantId(name, participantId, reportId, address);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: status == 'Done'
                                    ? const Color.fromARGB(255, 57, 192, 36) // Success green for "Completed"
                                    : status == 'Pending'
                                        ? const Color.fromARGB(255, 220, 53, 69) // Danger red for "Start Action"
                                        : const Color.fromARGB(255, 255, 193, 7), // Yellow for "Re-Open Action" (Optional)
                                textStyle: TextStyle(fontFamily: 'Poppins'),
                                foregroundColor: Colors.white, // Set the text color to white
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Text(
                                status == 'Done' ? 'Completed' : buttonText, // Show 'Completed' when status is 'Done'
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
