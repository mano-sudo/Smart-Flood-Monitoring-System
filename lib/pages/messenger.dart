import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:async';

const String BASE_URL = 'http://smfs.somee.com/api';

class Messenger extends StatefulWidget {
  final String inboxId;
  final String username;
  final String? profileImage; // Add profile image URL

  const Messenger({
    super.key,
    required this.inboxId,
    required this.username,
    this.profileImage, // Add profile image parameter
  });

  @override
  State<Messenger> createState() => _MessengerState();
}

class _MessengerState extends State<Messenger> {
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  late ScrollController _scrollController;
  bool _isLoading = false;
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  String? _authenticatedUserId;
  late Timer _timer; // Timer for auto-refresh
  final ImagePicker _picker = ImagePicker();
  File? _imageFile; // Add this field to store the image file temporarily

  @override
  void initState() {
    super.initState();
    _fetchAuthenticatedUserInfo();
    _fetchMessages();
    _scrollController = ScrollController();

    // Set up periodic auto-refresh (fetch new messages every 2 seconds)
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      _fetchMessages();
    });
  }

  @override
  void dispose() {
    // Cancel the timer when the widget is disposed to prevent memory leaks
    _timer.cancel();
    super.dispose();
  }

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
          });
        }
      } catch (e) {
        print('Error fetching authenticated user info: $e');
      }
    }
  }

  Future<void> _fetchMessages() async {
    if (_isLoading) return;

    setState(() => _isLoading = true);

    try {
      final response = await http.get(
        Uri.parse('$BASE_URL/messaging/inbox/${widget.inboxId}/messages'),
      );

      if (response.statusCode == 200) {
        var messages = json.decode(response.body) as List;

        setState(() {
          _messages.clear();
          _messages.addAll(messages.map((msg) {
            return {
              'sender': msg['sender']['fullname'],
              'senderId': msg['sender']['id'],
              'senderProfileImage': msg['sender']['profileImage'], // Add profile image
              'content': msg['content'],
              'image': msg['image'],
              'created_at': msg['dateCreated'],
              'showTimestamp': false, // Add this field to control timestamp visibility
            };
          }).toList());
        });

        // Mark messages as read
        final markReadResponse = await http.post(
          Uri.parse('$BASE_URL/messaging/inbox/${widget.inboxId}/mark-read'),
          headers: {
            'Authorization': 'Bearer ${await _secureStorage.read(key: 'auth_token')}',
          },
        );

        print('Mark as Read Response: ${markReadResponse.statusCode}');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load messages')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error fetching messages')),
      );
      print('Error fetching messages: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.isNotEmpty || _imageFile != null) {
      setState(() {
        _isLoading = true;
      });

      try {
        String? token = await _secureStorage.read(key: 'auth_token');

        if (token == null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No token found')));
          return;
        }

        var request = http.MultipartRequest(
          'POST',
          Uri.parse('$BASE_URL/messaging/message/add'),
        );

        request.headers['Authorization'] = 'Bearer $token';
        request.fields['inboxId'] = widget.inboxId;

        // If there is a message, include it
        if (_messageController.text.isNotEmpty) {
          request.fields['message'] = _messageController.text;
        }

        // If there is an image, include it as a file
        if (_imageFile != null) {
          request.files.add(await http.MultipartFile.fromPath('file', _imageFile!.path));
        }

        var response = await request.send();

        if (response.statusCode == 200) {
          setState(() {
            _messages.add({
              'sender': widget.username,
              'senderId': _authenticatedUserId,
              'content': _messageController.text,
              'image': _imageFile != null ? 'http://smfs.somee.com/api/messaging/image/${_imageFile!.path}' : null, // Adjust this URL as needed
              'created_at': DateTime.now().toString(),
              'showTimestamp': false, // Initially hide the timestamp
            });
          });

          _messageController.clear();
          _imageFile = null; // Clear the image file after sending

          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: Duration(milliseconds: 100),
            curve: Curves.easeOut,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to send message')));
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error sending message')));
        print('Error sending message: $e');
      } finally {
        setState(() {
          _isLoading = false;
        });
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message cannot be empty')));
    }
  }

  Future<void> _pickImage() async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.gallery);

      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to pick image: $e')));
      print('Error picking image: $e');
    }
  }

  Future<void> _takePhoto() async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.camera);

      if (pickedFile != null) {
        setState(() {
          _imageFile = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to take photo: $e')));
      print('Error taking photo: $e');
    }
  }

  String _getFormattedTimestamp(String timestamp) {
    if (timestamp.isEmpty) return 'No timestamp';

    try {
      DateTime parsedTimestamp = DateTime.parse(timestamp);
      return DateFormat('hh:mm a').format(parsedTimestamp);
    } catch (e) {
      print('Invalid timestamp: $e');
      return 'Invalid timestamp';
    }
  }

  void _showFullImage(String imageUrl) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: MediaQuery.of(context).size.width * 0.9,
              height: MediaQuery.of(context).size.height * 0.8,
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: NetworkImage(imageUrl),
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDarkMode ? Colors.black : Colors.white,
        title: Row(
          children: [
            // Profile Picture in AppBar
            CircleAvatar(
              backgroundImage: widget.profileImage != null
                  ? NetworkImage(widget.profileImage!)
                  : null,
              child: widget.profileImage == null
                  ? Text(
                      widget.username[0], // Display the first letter of the username
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10), // Add spacing between the profile picture and the name
            Text(
              '${widget.username}',
              style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
            ),
          ],
        ),
        iconTheme: IconThemeData(color: isDarkMode ? Colors.white : Colors.black),
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                bool isMe = message['senderId'] == _authenticatedUserId;
                String content = message['content'] ?? '';
                String? image = message['image'];
                String timestamp = message['created_at'] ?? '';
                String formattedTimestamp = _getFormattedTimestamp(timestamp);
                String? profileImage = message['senderProfileImage'];

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      // Toggle the visibility of the timestamp
                      _messages[index]['showTimestamp'] = !_messages[index]['showTimestamp'];
                    });
                  },
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                    children: [
                      if (!isMe) // Show profile image only for the other user
                        Padding(
                          padding: const EdgeInsets.only(left: 10, right: 10, top: 5),
                          child: CircleAvatar(
                            backgroundImage: profileImage != null
                                ? NetworkImage(profileImage)
                                : null,
                            child: profileImage == null
                                ? Text(
                                    message['sender'][0], // Display the first letter of the sender's name
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      Flexible(
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 5.0, horizontal: 10.0),
                          padding: const EdgeInsets.all(12.0),
                          decoration: BoxDecoration(
                            color: isMe ? Colors.blueAccent : (Theme.of(context).brightness == Brightness.dark ? Colors.grey[900] : Colors.white),
                            borderRadius: BorderRadius.circular(15.0),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 4.0,
                                spreadRadius: 1.0,
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (image != null && image.isNotEmpty)
                                GestureDetector(
                                  onTap: () => _showFullImage(image),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      image,
                                      width: 200,
                                      height: 200,
                                      fit: BoxFit.cover,
                                      loadingBuilder: (BuildContext context, Widget child, ImageChunkEvent? loadingProgress) {
                                        if (loadingProgress == null) {
                                          return child;
                                        } else {
                                          return Container(
                                            width: 200,
                                            height: 200,
                                            color: Colors.grey[300], // Default background while loading
                                            child: Center(
                                              child: CircularProgressIndicator(
                                                value: loadingProgress.expectedTotalBytes != null
                                                    ? loadingProgress.cumulativeBytesLoaded / (loadingProgress.expectedTotalBytes ?? 1)
                                                    : null,
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                      errorBuilder: (context, error, stackTrace) {
                                        return Container(
                                          width: 200,
                                          height: 200,
                                          color: Colors.grey[300], // Default blank background ONLY for images
                                          child: Center(
                                            child: Icon(Icons.image_not_supported, size: 50, color: Colors.grey[600]),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              if (content.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 5),
                                  child: Text(
                                    content,
                                    style: TextStyle(
                                      color: isMe ? Colors.white : (Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black),
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 5),
                              if (message['showTimestamp']) // Show timestamp only if showTimestamp is true
                                Text(
                                  formattedTimestamp,
                                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (isMe) // Show a small indicator for the current user's messages
                        Padding(
                          padding: const EdgeInsets.only(left: 10, right: 10, top: 5),
                          child: CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.blueAccent,
                            child: Icon(Icons.check, size: 12, color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.camera_alt, color: Colors.blueAccent),
                  onPressed: _takePhoto,
                ),
                IconButton(
                  icon: Icon(Icons.image, color: Colors.blueAccent),
                  onPressed: _pickImage,
                ),
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: InputDecoration(
                      hintText: 'Type a message...',
                      filled: true,
                      fillColor: isDarkMode ? Colors.grey[800] : Colors.grey[200],
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25.0),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                FloatingActionButton(
                  backgroundColor: Colors.blueAccent,
                  onPressed: _sendMessage,
                  child: const Icon(Icons.send, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}