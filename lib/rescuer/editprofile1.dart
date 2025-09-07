import 'package:flutter/material.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

class EditProfile1 extends StatefulWidget {
  const EditProfile1({super.key});

  @override
  _EditProfile1State createState() => _EditProfile1State();
}

class _EditProfile1State extends State<EditProfile1> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _phoneNumberController = TextEditingController();
  File? _imageFile;
  final ImagePicker _picker = ImagePicker();
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  String? token;
  String? userId;
  bool _isLoading = true;
  bool _isUpdating = false; // New loading state for updating the profile

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      String? storedToken = await _secureStorage.read(key: 'auth_token');
      if (storedToken == null) {
        setState(() => _isLoading = false);
        return;
      }
      token = storedToken;

      final response = await http.get(
        Uri.parse('http://smfs.somee.com/api/user/me'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          userId = data['id'];
          _fullNameController.text = data['fullname'] ?? '';
          _emailController.text = data['email'] ?? '';
          _usernameController.text = data['username'] ?? '';
          _phoneNumberController.text = data['phoneNumber'] ?? '';
        });
      }
    } catch (e) {
      print("Error loading user data: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isUpdating = true; // Show loading indicator while updating profile
    });

    token = await _secureStorage.read(key: 'auth_token');
    userId = await _secureStorage.read(key: 'user_id');
    if (token == null || userId == null) return;

    final url = Uri.parse('http://smfs.somee.com/api/user/edit/$userId');
    final request = http.MultipartRequest('PUT', url);
    request.headers['Authorization'] = 'Bearer $token';
    request.fields['fullname'] = _fullNameController.text;
    request.fields['email'] = _emailController.text;
    request.fields['username'] = _usernameController.text;
    request.fields['phoneNumber'] = _phoneNumberController.text;

    if (_imageFile != null) {
      request.files.add(await http.MultipartFile.fromPath('file', _imageFile!.path));
    }

    final response = await request.send();
    if (response.statusCode == 200 && mounted) {
      // You can fetch the updated profile data again to reflect changes
      _loadUserData();
      Navigator.pop(context);
    }

    setState(() {
      _isUpdating = false; // Hide the loading indicator once update is done
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Edit Profile", style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      backgroundColor: Colors.white, 
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Stack(
                          children: [
                            CircleAvatar(
                              radius: 60,
                              backgroundColor: Colors.grey.shade300,
                              backgroundImage:
                                  _imageFile != null ? FileImage(_imageFile!) : null,
                              child: _imageFile == null
                                  ? Icon(Icons.person, size: 60, color: Colors.white)
                                  : null,
                            ),
                            Positioned(
                              bottom: 5,
                              right: 5,
                              child: GestureDetector(
                                onTap: _pickImage,
                                child: Container(
                                  padding: EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Color(0xFF4FBBFF),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.camera_alt, color: Colors.white, size: 20),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20),
                      _buildTextField("Full Name", Icons.person, _fullNameController),
                      _buildTextField("E-Mail", Icons.email, _emailController),
                      _buildTextField("Username", Icons.account_circle, _usernameController),
                      _buildTextField("Phone No", Icons.phone, _phoneNumberController),
                      SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          backgroundColor: Color(0xFF4FBBFF),
                        ),
                        onPressed: _updateProfile,
                        child: _isUpdating
                            ? CircularProgressIndicator(color: Colors.white) // Show loading indicator when updating
                            : Text("Edit Profile",
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildTextField(String label, IconData icon, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextFormField(
        controller: controller,
        validator: (value) => value!.isEmpty ? "$label cannot be empty" : null,
        decoration: InputDecoration(
          hintText: label,
          filled: true,
          fillColor: Colors.white,
          prefixIcon: Icon(icon, color: Colors.black54),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}
