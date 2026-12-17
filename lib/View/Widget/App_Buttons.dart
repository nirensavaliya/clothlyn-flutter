import 'package:flutter/material.dart';

import '../Constant/App_Colors.dart';
import '../Constant/App_Font.dart';

/// The app's own button styles (as on the Salary Paid screen and its dialogs), in one place.

/// Filled button: "Yes, Delete", "Save".
Widget appPrimaryButton(String label, VoidCallback? onPressed, {IconData? icon}) => ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.floatingBtnColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 2,
      ),
      child: _content(label, icon, TextStyle(color: Colors.white, fontFamily: FontFamily.hanKenBold, fontWeight: FontWeight.w600)),
    );

/// Outlined button: "Cancel".
Widget appSecondaryButton(String label, VoidCallback? onPressed, {IconData? icon}) => OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: _content(label, icon, TextStyle(color: Colors.black, fontFamily: FontFamily.hanKenMedium, fontWeight: FontWeight.w500)),
    );

/// Small action button: "Add Salary Paid".
Widget appActionButton(String label, IconData icon, VoidCallback onPressed) => ElevatedButton.icon(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.floatingBtnColor,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 20),
      label: Text(label, style: TextStyle(fontFamily: FontFamily.hanKenSemiBold, fontSize: 14, color: Colors.white)),
    );

Widget _content(String label, IconData? icon, TextStyle style) => icon == null
    ? Text(label, style: style)
    : Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 20),
        const SizedBox(width: 8),
        Flexible(child: Text(label, style: style, overflow: TextOverflow.ellipsis)),
      ]);
