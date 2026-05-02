import 'package:flutter/material.dart';
import 'package:untitled/theme.dart';
import 'package:untitled/main.dart';
import 'package:untitled/admin_login_view.dart';

class RoleSelectionView extends StatelessWidget {
  const RoleSelectionView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'COLLEGE SPORTS CENTRAL',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 3.0,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'How would you like to enter?',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 16,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 80),
            // I'M A FAN - Pure Transparent Text Button
            InkWell(
              onTap: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const MainScreen()),
                );
              },
              splashColor: AppColors.accentBlue.withOpacity(0.1),
              highlightColor: Colors.transparent,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 20, horizontal: 40),
                child: Text(
                  "I'M A FAN",
                  style: TextStyle(
                    color: AppColors.accentBlue,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 5.0,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 30),
            // I'M AN ADMIN - Pure Transparent Text Button
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AdminLoginView()),
                );
              },
              splashColor: AppColors.accentOrange.withOpacity(0.1),
              highlightColor: Colors.transparent,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 20, horizontal: 40),
                child: Text(
                  "I'M AN ADMIN",
                  style: TextStyle(
                    color: AppColors.accentOrange,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 5.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
