import 'package:flutter/material.dart';

import '../Constant/App_Colors.dart';
import '../Constant/App_Font.dart';
import '../Constant/App_Images.dart';

/// The website's soft fabric background.
class PageBackground extends StatelessWidget {
  const PageBackground({super.key, this.opacity = 0.42});

  final double opacity;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: AppColors.bgCream,
        child: Opacity(
          opacity: opacity,
          child: Image.asset(AppImages.pageBg, fit: BoxFit.cover, width: double.infinity, height: double.infinity),
        ),
      );
}

/// "Powered by Gelai", as at the bottom of the website's login page.
class PoweredBy extends StatelessWidget {
  const PoweredBy({super.key});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Powered by',
            style: TextStyle(fontFamily: FontFamily.zenDots, fontSize: 10, color: AppColors.appBtnColor.withValues(alpha: 0.7)),
          ),
          const SizedBox(width: 10),
          Image.asset(AppImages.gelaiLogo, height: 26),
        ],
      );
}
