import 'dart:io';

import 'package:clothlyn/Service/Remote_Config_Service.dart';
import 'package:clothlyn/View/Constant/App_Colors.dart';
import 'package:clothlyn/View/Constant/App_Font.dart';
import 'package:clothlyn/View/Utills/App_Routes.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get_navigation/src/root/get_material_app.dart';
import 'package:get_storage/get_storage.dart';
import 'package:media_store_plus/media_store_plus.dart';
import 'View/Utills/App_Pages.dart';

final mediaStorePlugin = MediaStore();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid || Platform.isIOS) {
    // await Firebase.initializeApp();
    try {
      await RemoteConfigService().init().timeout(const Duration(seconds: 4));
    } catch (_) {}
  }
  GetStorage.init();
  if (Platform.isAndroid) {
    await MediaStore.ensureInitialized();
    MediaStore.appFolder = "Clothlyn";

  }
  runApp(const MyApp());

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.dark,
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.dark,
      ),
      child: GetMaterialApp(
        title: 'Clothlyn',
        debugShowCheckedModeBanner: false,
        // same compact text as the website on every phone, whatever the system font size is
        builder: (context, child) {
          final media = MediaQuery.of(context);
          final scale = media.textScaler.scale(1).clamp(0.9, 1.0);
          return MediaQuery(data: media.copyWith(textScaler: TextScaler.linear(scale)), child: child!);
        },
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: FontFamily.hanKenRegular,
          scaffoldBackgroundColor: AppColors.bgCream,
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.appBtnColor).copyWith(
            primary: AppColors.appBtnColor,
            secondary: AppColors.goldLine,
            surface: const Color(0xFFF9F6F1),
            onSurface: AppColors.titleColor,
          ),
          dialogTheme: const DialogThemeData(backgroundColor: Color(0xFFF9F6F1), surfaceTintColor: Colors.transparent),
          bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Color(0xFFF9F6F1), surfaceTintColor: Colors.transparent),
          dividerColor: const Color(0xFFE8DFD4),
          textTheme: const TextTheme(
            bodyLarge: TextStyle(fontSize: 14),
            bodyMedium: TextStyle(fontSize: 13),
            bodySmall: TextStyle(fontSize: 12),
            titleMedium: TextStyle(fontSize: 14),
            titleLarge: TextStyle(fontSize: 16),
            labelLarge: TextStyle(fontSize: 14),
          ),
          inputDecorationTheme: InputDecorationTheme(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            hintStyle: TextStyle(fontSize: 14, color: AppColors.hintTextColor),
            errorStyle: const TextStyle(fontSize: 11.5),
          ),
        ),
        getPages: AppPages.routes,
        initialRoute: AppRoutes.splashScreen,
        // initialRoute: AppRoutes.adminHomeScreen,
      ),
    );
  }
}

