import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../Controller/Splash_Controller.dart';
import '../../Constant/App_Colors.dart';
import '../../Constant/App_Images.dart';
import '../../Widget/Brand.dart';

class SplashScreen extends StatelessWidget {
  SplashScreen({super.key});

  final SplashController controller = Get.put(SplashController());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const PageBackground(),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 4),
                Image.asset(AppImages.logo, width: 220),
                const SizedBox(height: 36),
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.appBtnColor),
                ),
                const Spacer(flex: 5),
                const PoweredBy(),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
