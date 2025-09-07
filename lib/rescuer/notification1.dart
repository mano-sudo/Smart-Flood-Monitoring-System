import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class UserNotif1 extends StatefulWidget {
  const UserNotif1({super.key});

  @override
  State<UserNotif1> createState() => _UserNotif1State();
}

class _UserNotif1State extends State<UserNotif1> {
  List<Map<String, dynamic>> notifications = [];
  Timer? _timer;
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  @override
  void initState() {
    super.initState();
    fetchNotifications();
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) {
      fetchNotifications();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> fetchNotifications() async {
    await fetchScannerNotifications();
  }



  Future<void> fetchScannerNotifications() async {
    final url = Uri.parse("http://smfs.somee.com/api/scanner/notification/list");
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        List newNotifications = json.decode(response.body);
        setState(() {
          for (var notif in newNotifications) {
            notifications.add({
              'type': 'scanner',
              'id': notif['id'],
              'location': notif['title'], // Assuming 'title' is the location
              'status': notif['content'], // Assuming 'content' is the status
              'message': _getStatusMessage(notif['content']),
              'dateCreated': DateTime.parse(notif['dateCreated']).toLocal().toString(),
            });
          }
        });
      } else {
        print("Failed to fetch scanner notifications. Status code: ${response.statusCode}");
      }
    } catch (e) {
      print("Error fetching scanner notifications: $e");
    }
  }

  String _getStatusMessage(String status) {
    switch (status) {
      case "Warning":
        return "Ready for evacuation";
      case "Danger":
        return "Force evacuation";
      default:
        return "";
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case "Normal":
        return Colors.green;
      case "Warning":
        return Colors.orange;
      case "Danger":
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  void _showNotificationDetails(Map<String, dynamic> notif) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: isDarkMode ? Colors.grey[900] : Colors.white,
        title: Text(
          notif['type'] == 'emergency'
              ? 'Help Request from ${notif['fullname']}'
              : 'Notification from ${notif['location']}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (notif['type'] == 'emergency')
              Text(
                "Address: ${notif['location']}",
                style: TextStyle(fontSize: 16, color: isDarkMode ? Colors.white : Colors.black),
              ),
            if (notif['type'] == 'scanner')
              Column(
                children: [
                  Text(
                    "Status: ${notif['status']}",
                    style: TextStyle(
                      fontSize: 16,
                      color: _getStatusColor(notif['status']),
                    ),
                  ),
                  if (notif['message'].isNotEmpty)
                    Text(
                      "${notif['message']}",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _getStatusColor(notif['status']),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            Text(
              "Received: ${notif['dateCreated']}",
              style: TextStyle(fontSize: 14, color: isDarkMode ? Colors.grey : Colors.grey[700]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Close", style: TextStyle(color: isDarkMode ? Colors.blue : Colors.blue[800])),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? Colors.grey[900] : Colors.grey[100],
      appBar: AppBar(
        backgroundColor: isDarkMode ? Colors.grey[900] : Colors.white,
        title: Text(
          'Notifications',
          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
        ),
        iconTheme: IconThemeData(color: isDarkMode ? Colors.white : Colors.black),
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: notifications.isEmpty
          ? Center(
              child: Text(
                "No notifications",
                style: TextStyle(fontSize: 16, color: isDarkMode ? Colors.white : Colors.black),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notif = notifications[index];
                return GestureDetector(
                  onTap: () => _showNotificationDetails(notif),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.only(bottom: 16),
                    child: NotificationCard(
                      notif: notif,
                      isDarkMode: isDarkMode,
                      getStatusColor: _getStatusColor, // Pass the function here
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class NotificationCard extends StatelessWidget {
  final Map<String, dynamic> notif;
  final bool isDarkMode;
  final Color Function(String status) getStatusColor; // Add this parameter

  const NotificationCard({
    super.key,
    required this.notif,
    required this.isDarkMode,
    required this.getStatusColor, // Add this parameter
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 4,
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: isDarkMode ? Colors.grey[800] : Colors.white,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDarkMode ? Colors.grey[800] : Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Icon(
              notif['type'] == 'emergency' ? Icons.warning_rounded : Icons.notifications,
              color: notif['type'] == 'emergency'
                  ? Colors.red[400]
                  : getStatusColor(notif['status']), // Use the passed function
              size: 30,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notif['type'] == 'emergency'
                        ? 'Help Request from ${notif['fullname']}'
                        : 'Notification from ${notif['location']}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (notif['type'] == 'emergency')
                    Text(
                      'Location: ${notif['location']}',
                      style: TextStyle(fontSize: 14, color: isDarkMode ? Colors.white70 : Colors.black87),
                    ),
                  if (notif['type'] == 'scanner')
                    Text(
                      'Status: ${notif['status']}',
                      style: TextStyle(
                        fontSize: 14,
                        color: getStatusColor(notif['status']), // Use the passed function
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Received: ${notif['dateCreated']}',
                    style: TextStyle(fontSize: 12, color: isDarkMode ? Colors.grey : Colors.grey[700]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}