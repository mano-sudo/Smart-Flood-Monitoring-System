import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'dart:async';

class Messenger1 extends StatefulWidget {
  final String reportId;
  final String username;
  final String address;
  final String participantId;
  final String inboxId;
  final String? profileImage;

  const Messenger1({
    super.key,
    required this.reportId,
    required this.username,
    required this.address,
    required this.participantId,
    required this.inboxId,
    this.profileImage,
  });

  @override
  _Messenger1State createState() => _Messenger1State();
}

class _Messenger1State extends State<Messenger1> {
  final TextEditingController _messageController = TextEditingController();
  final List<Map<String, dynamic>> _messages = [];
  late ScrollController _scrollController;
  bool _isLoading = false;
  late Timer _timer;
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  String? _authenticatedUserId;
  final ImagePicker _picker = ImagePicker();
  File? _mediaFile;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _fetchAuthenticatedUserInfo().then((_) {
      _fetchMessages();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _fetchMessages();
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchAuthenticatedUserInfo() async {
    String? token = await _secureStorage.read(key: 'auth_token');
    if (token == null) {
      print('Token is missing');
      return;
    }

    try {
      final response = await http.get(
        Uri.parse('http://smfs.somee.com/api/user/me'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        var userInfo = json.decode(response.body);
        setState(() {
          _authenticatedUserId = userInfo['id'];
        });
      } else {
        print('Failed to fetch user info. Status code: ${response.statusCode}');
      }
    } catch (e) {
      print('Error fetching authenticated user info: $e');
    }
  }

  Future<void> _fetchMessages() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      String? token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No token found')));
        return;
      }

      final response = await http.get(
        Uri.parse('http://smfs.somee.com/api/messaging/inbox/${widget.inboxId}/messages'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        var messages = json.decode(response.body) as List;
        setState(() {
          _messages.clear();
          _messages.addAll(messages.map((msg) {
            return {
              'sender': msg['sender']['fullname'],
              'senderId': msg['sender']['id'],
              'senderProfileImage': msg['sender']['profileImage'],
              'content': msg['content'],
              'image': msg['image'],
              'video': msg['video'],
              'created_at': msg['dateCreated'],
              'showTimestamp': false,
            };
          }).toList());
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to load messages')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error fetching messages')));
      print('Error fetching messages: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.isEmpty && _mediaFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message cannot be empty')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No token found')));
        return;
      }

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('http://smfs.somee.com/api/messaging/message/add'),
      );

      request.headers['Authorization'] = 'Bearer $token';
      request.fields['InboxId'] = widget.inboxId;

      if (_messageController.text.isNotEmpty) {
        request.fields['Message'] = _messageController.text;
      }

      if (_mediaFile != null) {
        String fileType = _mediaFile!.path.endsWith('.mp4') || _mediaFile!.path.endsWith('.mov') ? 'fileVideo' : 'file';
        request.files.add(await http.MultipartFile.fromPath(fileType, _mediaFile!.path));
      }

      var response = await request.send();

      if (response.statusCode == 200) {
        var responseData = await response.stream.bytesToString();
        var jsonResponse = json.decode(responseData);
        print('API Response: $jsonResponse');

        setState(() {
          _messages.add({
            'report_id': widget.reportId,
            'sender': widget.username,
            'senderId': _authenticatedUserId,
            'content': _messageController.text,
            'image': _mediaFile != null && !_mediaFile!.path.endsWith('.mp4') && !_mediaFile!.path.endsWith('.mov') ? 'http://smfs.somee.com/api/messaging/image/${_mediaFile!.path}' : null,
            'video': _mediaFile != null && (_mediaFile!.path.endsWith('.mp4') || _mediaFile!.path.endsWith('.mov')) ? 'http://smfs.somee.com/api/messaging/videos/${_mediaFile!.path}' : null,
            'created_at': DateTime.now().toString(),
            'showTimestamp': false,
          });
        });

        _messageController.clear();
        _mediaFile = null;

        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to send message')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Error sending message')));
      print('Error sending message: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    try {
      final pickedFile = await _picker.pickMedia(
        imageQuality: 50,
        maxWidth: 800,
        maxHeight: 800,
      );

      if (pickedFile != null) {
        setState(() {
          _mediaFile = File(pickedFile.path);
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to pick media: $e')));
      print('Error picking media: $e');
    }
  }

  Future<void> _takePhotoOrVideo() async {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Choose Media'),
          content: const Text('Do you want to take a photo or record a video?'),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                final pickedFile = await _picker.pickImage(source: ImageSource.camera);
                if (pickedFile != null) {
                  setState(() {
                    _mediaFile = File(pickedFile.path);
                  });
                }
              },
              child: const Text('Photo'),
            ),
          ],
        );
      },
    );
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

  Future<void> _goToMaps() async {
    setState(() => _isLoading = true);

    String location = widget.address;

    if (location.isNotEmpty) {
      PermissionStatus permission = await Permission.location.request();

      if (permission.isGranted) {
        Position position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.best);

        String formattedLocation = location.replaceAll(' ', '+');
        String googleMapsUrl = 'https://www.google.com/maps/dir/?api=1&origin=${position.latitude},${position.longitude}&destination=$formattedLocation';

        if (await canLaunch(googleMapsUrl)) {
          await launch(googleMapsUrl);
        } else {
          setState(() => _isLoading = false);
          print('Could not open Google Maps');
        }
      }
    } else {
      setState(() => _isLoading = false);
      print('Invalid address or location.');
    }

    setState(() => _isLoading = false);
  }

  void _completeAction() async {
    bool? isConfirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Are you sure?'),
          content: const Text('Do you want to mark this report as completed?'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Yes'),
            ),
          ],
        );
      },
    );

    if (isConfirmed == true) {
      await updateReportStatus(widget.reportId, 'Done');
      Navigator.pop(context);
    }
  }

  Future<void> updateReportStatus(String reportId, String newStatus) async {
    final url = 'http://smfs.somee.com/api/emergency/edit/$reportId';

    try {
      String? token = await _secureStorage.read(key: 'auth_token');

      final response = await http.put(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode({'status': newStatus}),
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

  void _showFullMedia(String mediaUrl) async {
    if (mediaUrl.endsWith('.mp4') || mediaUrl.endsWith('.mov')) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return Dialog(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: SizedBox(
                width: MediaQuery.of(context).size.width * 0.9,
                height: MediaQuery.of(context).size.height * 0.8,
                child: VideoPlayerWidget(videoUrl: mediaUrl),
              ),
            ),
          );
        },
      );
    } else {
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
                    image: NetworkImage(mediaUrl),
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          );
        },
      );
    }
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
            CircleAvatar(
              backgroundImage: widget.profileImage != null
                  ? NetworkImage(widget.profileImage!)
                  : null,
              child: widget.profileImage == null
                  ? Text(
                      widget.username[0],
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Text(
              '${widget.username}',
              style: TextStyle(
                color: isDarkMode ? Colors.white : Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: _completeAction,
              icon: const Icon(Icons.check_circle, color: Colors.green),
              tooltip: 'Complete',
            ),
          ],
        ),
        iconTheme: IconThemeData(color: isDarkMode ? Colors.white : Colors.black),
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.username,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: isDarkMode ? Colors.white : Colors.black,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: MediaQuery.of(context).size.width * 0.6,
                          child: Text(
                            widget.address,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontStyle: FontStyle.italic,
                              color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Column(
                  children: [
                    IconButton(
                      onPressed: _goToMaps,
                      icon: Icon(
                        Icons.location_on,
                        color: isDarkMode ? Colors.white : Colors.black,
                      ),
                    ),
                    Text(
                      'Go to Maps',
                      style: TextStyle(
                        color: isDarkMode ? Colors.white : Colors.black,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
         Expanded(
  child: ListView.builder(
    controller: _scrollController,
    itemCount: _messages.length,
    itemBuilder: (context, index) {
      final message = _messages[index];
      bool isMe = message['senderId'] == _authenticatedUserId;
      String content = message['content'] ?? '';
      String? mediaUrl = message['image'];
      String? videoUrl = message['video'];
      String timestamp = message['created_at'] ?? '';
      String formattedTimestamp = _getFormattedTimestamp(timestamp);
      String? profileImage = message['senderProfileImage'];
      String senderName = message['sender'] ?? 'Unknown';

      // Check if the current message is from a different sender than the previous one
      bool isDifferentSender = index == 0 || _messages[index - 1]['senderId'] != message['senderId'];

      return Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          // Add extra padding if the sender is different
          if (isDifferentSender && !isMe)
            Padding(
              padding: const EdgeInsets.only(top: 16, left: 75, bottom: 4), // Adjust left padding to align with the message bubble
              child: Text(
                senderName,
                style: TextStyle(
                  color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (!isMe)
                Padding(
                  padding: const EdgeInsets.only(left: 10, right: 10, top: 5),
                  child: CircleAvatar(
                    backgroundImage: profileImage != null
                        ? NetworkImage(profileImage)
                        : null,
                    child: profileImage == null
                        ? Text(
                            senderName[0],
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
                  margin: EdgeInsets.only(
                    top: isDifferentSender ? 4 : 2, // Add less padding if the sender is the same
                    bottom: 8,
                    left: isMe ? 0 : 10,
                    right: isMe ? 10 : 0,
                  ),
                  padding: const EdgeInsets.all(12.0),
                  decoration: BoxDecoration(
                    color: isMe ? Colors.blueAccent : (isDarkMode ? Colors.grey[900] : Colors.white),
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
                      if (mediaUrl != null && mediaUrl.isNotEmpty)
                        GestureDetector(
                          onTap: () => _showFullMedia(mediaUrl),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              mediaUrl,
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
                                    color: Colors.grey[300],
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
                                  color: Colors.grey[300],
                                  child: Center(
                                    child: Icon(Icons.image_not_supported, size: 50, color: Colors.grey[600]),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      if (videoUrl != null && videoUrl.isNotEmpty)
                        GestureDetector(
                          onTap: () => _showFullMedia(videoUrl),
                          child: Container(
                            width: 200,
                            height: 200,
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: VideoPlayerWidget(videoUrl: videoUrl),
                            ),
                          ),
                        ),
                      if (content.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            content,
                            style: TextStyle(
                              color: isMe ? Colors.white : (isDarkMode ? Colors.white : Colors.black),
                            ),
                          ),
                        ),
                      const SizedBox(height: 5),
                      if (message['showTimestamp'])
                        Text(
                          formattedTimestamp,
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ),
              if (isMe)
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
        ],
      );
    },
  ),
),
          Padding(
            padding: const EdgeInsets.all(10.0),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.camera_alt, color: Colors.blueAccent),
                  onPressed: _takePhotoOrVideo,
                ),
                IconButton(
                  icon: const Icon(Icons.image, color: Colors.blueAccent),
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

class VideoPlayerWidget extends StatefulWidget {
  final String videoUrl;

  const VideoPlayerWidget({super.key, required this.videoUrl});

  @override
  _VideoPlayerWidgetState createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<VideoPlayerWidget> {
  late VideoPlayerController _videoController;
  bool _isError = false;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    try {
      Uri videoUri = Uri.parse(widget.videoUrl);
      _videoController = VideoPlayerController.networkUrl(videoUri);

      await _videoController.initialize();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isError = true;
        });
      }
      print('Error initializing video: $error');
    }
  }

  @override
  void dispose() {
    _videoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isError) {
      return Center(
        child: Text(
          'Failed to load video',
          style: TextStyle(color: Colors.red),
        ),
      );
    }

    if (!_isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    return AspectRatio(
      aspectRatio: _videoController.value.aspectRatio,
      child: VideoPlayer(_videoController),
    );
  }
}