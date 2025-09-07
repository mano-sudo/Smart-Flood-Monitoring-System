import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'messenger.dart'; // Import the Messenger class

const String BASE_URL = 'http://smfs.somee.com/api';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  _ChatListScreenState createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  List<Map<String, dynamic>> _chatList = [];
  bool _isLoading = false;
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  String? _authenticatedUserId;

  @override
  void initState() {
    super.initState();
    _fetchAuthenticatedUserInfo();
    _loadCachedChatList(); // Load cached chat list first
    _fetchChatList(); // Fetch fresh data from the API
  }

  // Load cached chat list from storage
  Future<void> _loadCachedChatList() async {
    try {
      String? cachedChatList = await _secureStorage.read(key: 'cached_chat_list');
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
        key: 'cached_chat_list',
        value: json.encode(chatList),
      );
    } catch (e) {
      print('Error saving chat list to cache: $e');
    }
  }

  // Fetch authenticated user's ID
  Future<void> _fetchAuthenticatedUserInfo() async {
    String? token = await _secureStorage.read(key: 'auth_token');
    if (token != null) {
      try {
        final response = await http.get(
          Uri.parse('$BASE_URL/user/me'),
          headers: {
            'Authorization': 'Bearer $token',
          },
        );

        if (response.statusCode == 200) {
          var userInfo = json.decode(response.body);
          setState(() {
            _authenticatedUserId = userInfo['id'];
            print('Authenticated User ID: $_authenticatedUserId');
          });
        }
      } catch (e) {
        print('Error fetching authenticated user info: $e');
      }
    }
  }

  // Fetch chat list from the API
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
        List<Map<String, dynamic>> newChatList = data.map((chat) {
          final participants = chat['participants'] as List<dynamic>;
          print('Chat ID: ${chat['id']}');
          print('Participants: $participants');
          
          // Filter to find the other participant's name (not the authenticated user)
          final otherParticipant = participants.firstWhere(
            (participant) => participant['user']['id'] != _authenticatedUserId,
            orElse: () => null,
          );

          // If the other participant is null, we can't display their name
          print('Other Participant: $otherParticipant');

          return {
            'id': chat['id'], // Chat ID
            'name': otherParticipant != null ? otherParticipant['user']['fullname'] : 'Unknown User', // Name of other participant
            'participants': participants, // List of participants
            'inboxId': chat['id'], // Use chat ID as inboxId
            'otherParticipant': otherParticipant != null ? otherParticipant['user'] : null, // Other participant's user object
            'address': chat['address'] ?? 'No address', // Fetch address if available
          };
        }).where((chat) => chat['otherParticipant'] != null).toList(); // Filter out chats where the other participant is null

        // Save the new chat list to cache
        await _saveChatListToCache(newChatList);

        setState(() {
          _chatList = newChatList;
        });
      } else {
        print('Failed to load chat list: ${response.statusCode}');
        _showDialog("Error", "Failed to load chat list. Please try again.");
      }
    } catch (error) {
      print('Error fetching chat list: $error');
      _showDialog("Error", "An error occurred while fetching the chat list.");
    }
    setState(() => _isLoading = false);
  }

  // Show a dialog with a title and message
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

  // Pull-to-refresh functionality
  Future<void> _refreshChatList() async {
    await _fetchChatList();
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: isDarkMode ? Colors.black : const Color.fromARGB(255, 255, 255, 255),
        title: Text(
          'Chats',
          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
        ),
        elevation: 0,
      ),
      backgroundColor: isDarkMode ? Colors.black : Colors.white,
      body: RefreshIndicator(
        onRefresh: _refreshChatList, // Enable pull-to-refresh
        child: _isLoading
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
                      final otherParticipant = chat['otherParticipant'];
                      final inboxId = chat['inboxId'];
                      final fullname = otherParticipant != null
                          ? otherParticipant['fullname']
                          : 'Unknown User';
                      
                      // Extract the initials from the full name (first and last names)
                      String initials = '';
                      if (fullname != null) {
                        List<String> nameParts = fullname.split(' ');
                        if (nameParts.isNotEmpty) {
                          initials = nameParts[0][0]; // First letter of the first name
                        }
                        if (nameParts.length > 1) {
                          initials += nameParts[1][0]; // First letter of the last name
                        }
                      }

                      return ListTile(
                        leading: CircleAvatar(
                          radius: 28, // Adjust this value for size similar to Messenger (24–28 is a good range)
                          backgroundImage: otherParticipant?['profileImage'] != null
                              ? NetworkImage(otherParticipant['profileImage'])
                              : null, 
                          backgroundColor: Colors.grey[300], // Placeholder background color
                          child: otherParticipant?['profileImage'] == null
                              ? Text(
                                  initials,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18, // Adjust font size for better proportion
                                  ),
                                )
                              : null,
                        ),
                        title: Text(
                          fullname,
                          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
                        ),
                        subtitle: Text(
                          'Tap to open chat',
                          style: TextStyle(color: isDarkMode ? Colors.white70 : Colors.black54),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => Messenger(
                                inboxId: inboxId ?? 'default_inbox_id',
                                username: fullname,
                                profileImage: otherParticipant?['profileImage'], // Pass the profile image here
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
      ),
    );
  }
}