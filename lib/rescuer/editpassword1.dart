import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class EditPassword1 extends StatefulWidget {
  final String? userId; // Accept the userId from the previous screen
  const EditPassword1({super.key, this.userId});

  @override
  State<EditPassword1> createState() => _EditPassword1State();
}

class _EditPassword1State extends State<EditPassword1> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _currentPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  bool _isUpdating = false;
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isUpdating = true);

    final userId = widget.userId;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("User information missing. Please log in again.")),
      );
      setState(() => _isUpdating = false);
      return;
    }

    final url = Uri.parse('http://smfs.somee.com/api/user/edit/password/$userId');
    final response = await http.put(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        "currentPassword": _currentPasswordController.text,
        "newPassword": _newPasswordController.text,
        "confirmPassword": _confirmPasswordController.text,
      }),
    );

    setState(() => _isUpdating = false);

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Password updated successfully.")),
      );
      Navigator.pop(context);
    } else {
      final errorMessage = json.decode(response.body)['message'] ?? 'Password update failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Edit Password", style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPasswordField("Current Password", _currentPasswordController, _obscureCurrentPassword, () {
                  setState(() => _obscureCurrentPassword = !_obscureCurrentPassword);
                }),
                _buildPasswordField("New Password", _newPasswordController, _obscureNewPassword, () {
                  setState(() => _obscureNewPassword = !_obscureNewPassword);
                }),
                _buildPasswordField("Confirm New Password", _confirmPasswordController, _obscureConfirmPassword, () {
                  setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                }),
                SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    backgroundColor: Color(0xFF4FBBFF),
                  ),
                  onPressed: _isUpdating ? null : _updatePassword,
                  child: _isUpdating
                      ? CircularProgressIndicator(color: Colors.white)
                      : Text("Update Password", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField(String label, TextEditingController controller, bool obscureText, VoidCallback toggleVisibility) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        validator: (value) {
          if (value!.isEmpty) return "$label cannot be empty";
          if (label.contains("Confirm") && value != _newPasswordController.text) return "Passwords do not match";
          return null;
        },
        decoration: InputDecoration(
          hintText: label,
          filled: true,
          fillColor: Colors.white,
          prefixIcon: Icon(Icons.lock, color: Colors.black54),
          suffixIcon: IconButton(
            icon: Icon(obscureText ? Icons.visibility_off : Icons.visibility, color: Colors.black54),
            onPressed: toggleVisibility,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(30),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }
}