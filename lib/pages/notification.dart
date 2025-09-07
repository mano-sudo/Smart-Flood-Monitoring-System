import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';

class UserNotif extends StatefulWidget {
  const UserNotif({super.key});

  @override
  State<UserNotif> createState() => _UserNotifState();
}

class _UserNotifState extends State<UserNotif> {
  List<Map<String, dynamic>> notifications = [];
  Set<String> shownNotificationIds = {}; // Use String for IDs
  Timer? _timer;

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
    final url = Uri.parse("http://smfs.somee.com/api/scanner/notification/list");
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        List newNotifications = json.decode(response.body);

        setState(() {
          for (var notif in newNotifications) {
            String notifId = notif['id']; // Use String for IDs
            if (!shownNotificationIds.contains(notifId)) {
              DateTime dateCreated = DateTime.parse(notif['dateCreated']);
              Map<String, dynamic> notification = {
                'id': notifId,
                'location': notif['title'], // Assuming 'title' is the location
                'status': notif['content'], // Assuming 'content' is the status
                'message': _getStatusMessage(notif['content']),
                'dateCreated': dateCreated.toLocal().toString(),
              };

              notifications.insert(0, notification);
              shownNotificationIds.add(notifId); // Add the ID to the set
            }
          }

          notifications.sort((a, b) => DateTime.parse(b['dateCreated'])
              .compareTo(DateTime.parse(a['dateCreated'])));
        });
      }
    } catch (e) {
      print("Error fetching notifications: $e");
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        backgroundColor: isDarkMode ? Colors.grey[900] : Colors.white,
        title: Text(
          notif['location'],
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isDarkMode ? Colors.white : Colors.black,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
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
            const SizedBox(height: 8),
            Text(
              "Received: ${notif['dateCreated']}",
              style: TextStyle(
                fontSize: 14,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close", style: TextStyle(color: Colors.blue)),
          )
        ],
      ),
    );
  }

  Future<void> _refreshNotifications() async {
    await fetchNotifications();
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDarkMode ? Colors.black : Colors.white,
        title: Text(
          'Notifications',
          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
        ),
        iconTheme: IconThemeData(color: isDarkMode ? Colors.white : Colors.black),
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshNotifications,
        child: notifications.isEmpty
            ? Center(
                child: Text(
                  "No notifications",
                  style: TextStyle(fontSize: 16, color: isDarkMode ? Colors.white : Colors.black),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(10),
                itemCount: notifications.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final notif = notifications[index];
                  return GestureDetector(
                    onTap: () => _showNotificationDetails(notif),
                    child: Card(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 3,
                      color: isDarkMode ? Colors.grey[900] : Colors.white,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              notif['location'],
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDarkMode ? Colors.white : Colors.black,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "Status: ${notif['status']}",
                              style: TextStyle(
                                fontSize: 14,
                                color: _getStatusColor(notif['status']),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Date & Time: ${notif['dateCreated']}",
                              style: TextStyle(
                                fontSize: 12,
                                color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}