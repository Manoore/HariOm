import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.cream,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('ॐ', style: TextStyle(fontSize: 72, color: AppColors.saffron)),
            SizedBox(height: 12),
            Text(
              'Divine App',
              style: TextStyle(
                fontFamily: AppTheme.headingFont,
                fontSize: 28,
                color: AppColors.maroon,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 24),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
