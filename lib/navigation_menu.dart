import 'package:flutter/material.dart';
import 'package:capstone_project/rescuer/home1.dart';
import 'package:capstone_project/pages/notification.dart';
import 'package:capstone_project/pages/report.dart';
import 'package:capstone_project/rescuer/settings1.dart';
import 'package:capstone_project/pages/chatlist.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'dart:async';

class NavigationMenu extends StatefulWidget {
  const NavigationMenu({super.key});

  @override
  State<NavigationMenu> createState() => _NavigationMenuState();
}

class _NavigationMenuState extends State<NavigationMenu> {
  int _selectedIndex = 0;
  DateTime? currentBackPressTime;

  final List<Widget> _pages = [
    Home1(),
    Report(),
    ChatListScreen(),
    UserNotif(),
    Settings1(),
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  Future<bool> _onWillPop() {
    DateTime now = DateTime.now();
    if (currentBackPressTime == null ||
        now.difference(currentBackPressTime!) > Duration(seconds: 2)) {
      currentBackPressTime = now;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Press back again to exit')),
      );
      return Future.value(false);
    }
    return Future.value(true);
  }

  @override
  Widget build(BuildContext context) {
    bool isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return WillPopScope(
      onWillPop: _onWillPop,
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