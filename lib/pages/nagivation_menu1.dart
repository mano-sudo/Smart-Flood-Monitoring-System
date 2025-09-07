import 'package:flutter/material.dart';
import 'package:capstone_project/rescuer/home1.dart';
import 'package:capstone_project/rescuer/notification1.dart';
import 'package:capstone_project/rescuer/report1.dart';
import 'package:capstone_project/rescuer/settings1.dart';
import 'package:capstone_project/rescuer/chatlist1.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'dart:async';

class NavigationMenu1 extends StatefulWidget {
  const NavigationMenu1({super.key});

  @override
  State<NavigationMenu1> createState() => _NavigationMenu1State();
}

class _NavigationMenu1State extends State<NavigationMenu1> {
  int _selectedIndex = 0;
  DateTime? currentBackPressTime; // Tracks the time of the last back button press

  final List<Widget> _pages = [
    Home1(),
    Report1(),
    ChatListScreen1(),
    UserNotif1(),
    Settings1(),
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  // Function to handle back button press
  Future<bool> _onWillPop() {
    DateTime now = DateTime.now();
    if (currentBackPressTime == null ||
        now.difference(currentBackPressTime!) > Duration(seconds: 2)) {
      // If the back button is pressed once, show a SnackBar
      currentBackPressTime = now;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Press back again to exit')),
      );
      return Future.value(false); // Prevent the app from closing
    }
    return Future.value(true); // Close the app on the second press
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return WillPopScope(
      onWillPop: _onWillPop, // Handle back button press
      child: Scaffold(
        extendBody: true,
        body: _pages[_selectedIndex],
        bottomNavigationBar: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(40),
            child: BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              currentIndex: _selectedIndex,
              backgroundColor: isDarkMode ? Colors.grey[900] : Colors.white,
              elevation: 10,
              selectedItemColor: Colors.blueAccent,
              unselectedItemColor: Colors.black,
              selectedFontSize: 12,
              unselectedFontSize: 10,
              iconSize: 26,
              showUnselectedLabels: true,
              onTap: _onItemTapped,
              items: const [
                BottomNavigationBarItem(
                  icon: FaIcon(FontAwesomeIcons.house, color: Colors.black),
                  activeIcon: FaIcon(FontAwesomeIcons.house, color: Colors.blueAccent),
                  label: 'Home',
                ),
                BottomNavigationBarItem(
                  icon: FaIcon(FontAwesomeIcons.shieldHalved, color: Colors.black),
                  activeIcon: FaIcon(FontAwesomeIcons.shield, color: Colors.blueAccent),
                  label: 'Report',
                ),
                BottomNavigationBarItem(
                  icon: FaIcon(FontAwesomeIcons.message, color: Colors.black),
                  activeIcon: FaIcon(FontAwesomeIcons.solidMessage, color: Colors.blueAccent),
                  label: 'Chat',
                ),
                BottomNavigationBarItem(
                  icon: FaIcon(FontAwesomeIcons.bell, color: Colors.black),
                  activeIcon: FaIcon(FontAwesomeIcons.solidBell, color: Colors.blueAccent),
                  label: 'Alerts',
                ),
                BottomNavigationBarItem(
                  icon: FaIcon(FontAwesomeIcons.circleUser, color: Colors.black),
                  activeIcon: FaIcon(FontAwesomeIcons.solidCircleUser, color: Colors.blueAccent),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}