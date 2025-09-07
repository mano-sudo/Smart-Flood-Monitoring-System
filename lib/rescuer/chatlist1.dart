import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:capstone_project/rescuer/messenger1.dart'; // Import Messenger1

const String BASE_URL = 'http://smfs.somee.com/api';

class ChatListScreen1 extends StatefulWidget {
  const ChatListScreen1({super.key});

  @override
  _ChatListScreen1State createState() => _ChatListScreen1State();
}

class _ChatListScreen1State extends State<ChatListScreen1> {
  List<Map<String, dynamic>> _chatList = [];
  bool _isLoading = false;
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  String? _authenticatedUserId;

  @override
  void initState() {
    super.initState();
    _fetchAuthenticatedUserInfo().then((_) {
      _loadCachedChatList(); // Load cached chat list first
      _fetchChatList(); // Fetch fresh data from the API
    });
  }

  // Load cached chat list from storage
  Future<void> _loadCachedChatList() async {
    try {
      String? cachedChatList = await _secureStorage.read(key: 'cached_chat_list_1');
      if (cachedChatList != null) {
        setState(() {
          _chatList = (json.decode(cachedChatList) as List<dynamic>).cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      print('Error loading cached chat list: $e');
    }
  }

  // Save chat list to storage
  Future<void> _saveChatListToCache(List<Map<String, dynamic>> chatList) async {
    try {
      await _secureStorage.write(
        key: 'cached_chat_list_1',
        value: json.encode(chatList),
      );
    } catch (e) {
      print('Error saving chat list to cache: $e');
    }
  }

  Future<void> _fetchAuthenticatedUserInfo() async {
    String? token = await _secureStorage.read(key: 'auth_token');
    String? userId = await _secureStorage.read(key: 'id'); // Retrieve the user's ID

    if (token != null && userId != null) {
      try {
        final response = await http.get(
          Uri.parse('$BASE_URL/user/$userId'),
          headers: {
            'Authorization': 'Bearer $token',
          },
        );

        if (response.statusCode == 200) {
          var userInfo = json.decode(response.body);
          setState(() {
            _authenticatedUserId = userInfo['id']; // Set the authenticated user's ID
          });
        } else {
          print('Failed to fetch user info. Status code: ${response.statusCode}');
        }
      } catch (e) {
        print('Error fetching authenticated user info: $e');
      }
    } else {
      print('Token or user ID is missing');
    }
  }

  Future<void> _fetchChatList() async {
    setState(() => _isLoading = true);
    try {
      String? token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        print('Error: No token found');
        _showDialog("Error", "No authorization token found.");
        return;
      }

      final response = await http.get(
        Uri.parse('$BASE_URL/messaging/user/list'),
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List<dynamic>;
        if (data.isEmpty) {
          setState(() {
            _chatList = [];
          });
          return;
        }

        List<Map<String, dynamic>> updatedChatList = [];
        for (var chat in data) {
          final participants = chat['participants'] as List<dynamic>;
          final firstParticipant = participants.firstWhere(
            (participant) => participant['user']?['id'] != _authenticatedUserId,
            orElse: () => participants.first,
          );

          final addressResponse = await http.get(
            Uri.parse('$BASE_URL/emergency/user/${firstParticipant['user']?['id']}'),
            headers: {
              'Authorization': 'Bearer $token',
            },
          );

          String address = 'No address';
          if (addressResponse.statusCode == 200) {
            final addressData = json.decode(addressResponse.body);
            address = addressData['location'] ?? 'No address';
          }

          updatedChatList.add({
            'id': chat['id'] ?? 'default_id',
            'name': chat['name'] ?? 'Unknown Chat',
            'participants': participants,
            'inboxId': chat['id'] ?? 'default_inbox_id',
            'firstParticipant': firstParticipant['user'] ?? {'fullname': 'Unknown User', 'id': 'default_id', 'profileImage': null},
            'address': address,
          });
        }

        // Save the updated chat list to cache
        await _saveChatListToCache(updatedChatList);

        setState(() {
          _chatList = updatedChatList;
        });
      } else {
        _showDialog("Error", "Failed to load chat list. Status code: ${response.statusCode}");
      }
    } catch (error) {
      _showDialog("Error", "An error occurred while fetching the chat list: $error");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('OK'),
            ),
          ],
        );
      },
    );
  }

  String getProfileInitials(String fullName) {
    List<String> nameParts = fullName.split(' ');
    if (nameParts.length > 1) {
      return '${nameParts[0][0]}${nameParts[1][0]}'.toUpperCase();
    } else {
      return nameParts[0][0].toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: isDarkMode ? Colors.black : Colors.white,
        title: Text(
          'Chats',
          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
        ),
        elevation: 0,
      ),
      backgroundColor: isDarkMode ? Colors.black : Colors.white,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _chatList.isEmpty
              ? Center(
                  child: Text(
                    'No chats available',
                    style: TextStyle(
                      color: isDarkMode ? Colors.white : Colors.black,
                      fontSize: 18,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _chatList.length,
                  itemBuilder: (context, index) {
                    final chat = _chatList[index];
                    final firstParticipant = chat['firstParticipant'];
                    final inboxId = chat['inboxId'];
                    final address = chat['address'];
                    final profilePic = firstParticipant['profileImage'];

                    return ListTile(
                      leading: profilePic == null || profilePic.isEmpty
                          ? CircleAvatar(
                              child: Text(getProfileInitials(firstParticipant['fullname'])),
                            )
                          : CircleAvatar(
                              backgroundImage: NetworkImage(profilePic),
                            ),
                      title: Text(
                        firstParticipant['fullname'] ?? 'Unknown User',
                        style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
                        overflow: TextOverflow.ellipsis, // Handle text overflow
                      ),
                      subtitle: Text(
                        address,
                        style: TextStyle(color: isDarkMode ? Colors.white70 : Colors.black54),
                        overflow: TextOverflow.ellipsis, // Handle text overflow
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => Messenger1(
                              reportId: chat['id'] ?? 'default_report_id',
                              username: firstParticipant['fullname'] ?? 'Unknown User',
                              address: address,
                              participantId: firstParticipant['id'] ?? 'default_participant_id',
                              inboxId: inboxId ?? 'default_inbox_id',
                              profileImage: profilePic, // Pass the profile image
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
    );
  }
}