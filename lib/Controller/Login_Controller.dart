import 'dart:convert';
import 'dart:developer';

import 'package:clothlyn/Model/Admin_Model.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../Model/Employee_Model.dart';
import '../Model/company_model.dart';
import '../View/Common/Get_storage_data.dart';
import '../View/Common/Toast.dart';
import '../View/Constant/Api_Constants.dart';
import '../View/Constant/Api_Service.dart';
import '../View/Constant/App_Colors.dart';
import '../View/Constant/Screen_Protector_Service.dart';
import '../View/Utills/App_Routes.dart';
import '../View/Utills/Global.dart';
import 'Profile_Controller.dart';

class LoginController extends GetxController {
  TextEditingController mobileNumberController = TextEditingController();
  TextEditingController employeeMobileNumberController = TextEditingController();
  TextEditingController otpController = TextEditingController();
  TextEditingController employeeOtpController = TextEditingController();
  Rx<LoginViewState> currentView = LoginViewState.mobile.obs;

  RxBool isOtpSent = false.obs;
  RxBool isEmployeeView = false.obs;
  RxBool isEmployeeFlowCompleted = false.obs;
  RxBool isOtpSentForEmployeeFlow = false.obs;
  RxString getOtp = ''.obs;

  /// Client Code card: the first step of every login, as on the website.
  RxBool showClientCode = true.obs;
  /// true: admin login follows the client code; false: employee login.
  RxBool clientCodeForAdmin = true.obs;
  /// Client of the current login (empty until the client code is verified).
  RxString activeClientCode = ''.obs;

  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  /// Form on FlipCard back ("Welcome Back, Admin") — separate from [formKey] to avoid duplicate GlobalKey
  final GlobalKey<FormState> adminFlipFormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> clientCodeFormKey = GlobalKey<FormState>();
  final mobileFormKey = GlobalKey<FormState>();
  final otpFormKey = GlobalKey<FormState>();

  final employeeCodeController = TextEditingController();

  // final companies = ["Google", "Microsoft", "Amazon", "Infosys"].obs;
  RxString employeeCode = ''.obs;

  final ApiService _apiService = ApiService();
  RxBool isLoading = false.obs;
  RxBool isLogin = false.obs;
  RxBool isRequestOTP = false.obs;
  final companies = <CompanyModel>[].obs;
  var selectedCompany = "".obs;
  RxBool showCompanyDropdown = false.obs;
  RxBool isLogoutLoading = false.obs;

  /// Admin login for this client: password (mobile number + password) or OTP.
  /// Comes from the client code check (`loginMethod`); missing = OTP (Sitaram).
  RxBool usePassword = false.obs;
  RxBool hidePassword = true.obs;
  /// Workers of this client log in with a password (`workerLoginMethod`); missing = OTP.
  RxBool workerUsesPassword = false.obs;
  final TextEditingController adminPasswordController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    // fill in the client code used last on this phone
    final saved = GetStorageData.readString(GetStorageData.companyCode);
    if (saved is String) activeClientCode.value = saved.trim();
    employeeCodeController.text = activeClientCode.value;
  }

  void _applyLoginMethod(dynamic body) {
    final data = body is Map ? (body['data'] is Map ? body['data'] : body) : null;
    usePassword.value = data is Map && data['loginMethod'] == 'password';
    workerUsesPassword.value = data is Map && data['workerLoginMethod'] == 'password';
    adminPasswordController.clear();
    hidePassword.value = true;
  }

  /// Admin login with mobile number + password.
  Future<void> loginWithPassword() async {
    final mobile = employeeMobileNumberController.text.trim();
    final password = adminPasswordController.text;
    if (password.isEmpty) {
      ToastWidget.showToastCustom("Password required", color: Colors.red);
      return;
    }
    try {
      isRequestOTP.value = true;
      final response = await _apiService.postRequest(
        ApiConstants.passwordLogin,
        data: {
          "phoneNumber": mobile,
          "password": password,
          "clientCode": _clientCodeForAuth,
        },
      );
      if (response.statusCode == 200 && response.data != null) {
        final savedClientCode = _clientCodeForAuth;
        GetStorageData.clearAll();
        final data = AdminModel.fromJson(response.data).data;
        ToastWidget.showToastCustom("Login Successfully.", color: AppColors.greenColor);
        await GetStorageData.saveString(GetStorageData.token, data.token);
        await GetStorageData.saveString(GetStorageData.userId, data.id);
        await GetStorageData.saveString(GetStorageData.userType, data.accountRole);
        await GetStorageData.saveString(GetStorageData.loginData, jsonEncode(data.toJson()));
        await GetStorageData.saveString(GetStorageData.isOtpVerified, "true");
        await GetStorageData.saveString(GetStorageData.companyCode, savedClientCode);
        adminPasswordController.clear();
        Get.offAllNamed(AppRoutes.adminHomeScreen);
      } else {
        ToastWidget.showToastCustom(response.data?['message']?.toString() ?? "Login failed", color: Colors.red);
      }
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (msg.contains('logs in with OTP')) {
        usePassword.value = false; // client was switched back to OTP
      }
      adminPasswordController.clear();
      ToastWidget.showToastCustom(msg.isNotEmpty ? msg : "Login failed", color: Colors.red);
    } finally {
      isRequestOTP.value = false;
    }
  }

  String get _clientCodeForAuth => activeClientCode.value.trim();

  void sendOtp() {
    if (formKey.currentState!.validate()) {
      isOtpSent.value = true;
    }
  }

  // void verifyOtp() {
  //   if (formKey.currentState!.validate()) {
  //     Get.snackbar('Success', 'OTP Verified!');
  //     Get.toNamed(AppRoutes.homeScreen);
  //   }
  // }

  /// Show the Client Code card; admin or employee login comes after it.
  void openClientCode({required bool admin}) {
    clientCodeForAdmin.value = admin;
    showClientCode.value = true;
    isEmployeeView.value = false;
    isEmployeeFlowCompleted.value = false;
    isOtpSentForEmployeeFlow.value = false;
    isOtpSent.value = false;
    isRequestOTP.value = false;
    showCompanyDropdown.value = false;
    companies.clear();
    adminPasswordController.clear();
    employeeCodeController.text = activeClientCode.value;
    employeeCode.value = '';
    currentView.value = LoginViewState.mobile;
  }

  /// Verify the client code, then show the admin or employee login.
  Future<void> continueWithClientCode() async {
    if (!(clientCodeFormKey.currentState?.validate() ?? false)) return;
    disposeKeyboard(Get.context!);

    final code = employeeCodeController.text.trim().toUpperCase();
    if (!RegExp(r'^GI[A-Z0-9]{4}$').hasMatch(code)) {
      ToastWidget.showToastCustom("Enter a valid client code (e.g. GI1001)", color: Colors.red);
      return;
    }

    try {
      isLoading.value = true;

      final response = await _apiService.getRequest(
        "${ApiConstants.getClientByCode}$code",
      );
      log("Verify client: ${ApiConstants.getClientByCode}$code");
      log("Status Code: ${response.statusCode}");
      log("Response Data: ${response.data}");

      if (response.statusCode == 200) {
        _applyLoginMethod(response.data);
        activeClientCode.value = code;
        employeeCode.value = code;
        await GetStorageData.saveString(GetStorageData.companyCode, code);
        showClientCode.value = false;
        isOtpSent.value = false;
        if (clientCodeForAdmin.value) {
          isEmployeeView.value = true;
          currentView.value = LoginViewState.employee;
        }
        ToastWidget.showToastCustom(
          "Client verified",
          color: AppColors.greenColor,
        );
      } else {
        ToastWidget.showToastCustom(
          response.data?['message']?.toString() ?? "Invalid Client Code",
          color: Colors.red,
        );
      }
    } catch (e) {
      ToastWidget.showToastCustom(
        e.toString().isNotEmpty ? e.toString() : "Invalid Client Code",
        color: Colors.red,
      );
    } finally {
      isLoading.value = false;
    }
  }

  EmployeeLoginResponse? _loginResponse;
  EmployeeLoginResponse? get loginResponse => _loginResponse;
  set loginResponse(EmployeeLoginResponse? value) {
    _loginResponse = value;
    update();
  }

  Future<void> loadCompanies() async {
    final code = employeeCodeController.text.trim();

    if (code.isEmpty) {
      Get.snackbar(
        "Required",
        "Please enter employee code",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    try {
      isLoading.value = true;
      showCompanyDropdown.value = false;
      companies.clear();

      final response = await _apiService.getRequest( "${ApiConstants.getClientByCode}$code");
      log("Calling API: ${ApiConstants.getClientByCode}$code");

      log("Status Code: ${response.statusCode}");
      log("Response Data: ${response.data}");

      if (response.statusCode == 200) {
        final data = response.data;
        GetStorageData.saveString(GetStorageData.companyCode, code);
        showCompanyDropdown.value = true;

        if (data is List) {
          companies.assignAll(
            data.map((e) => CompanyModel.fromJson(e)).toList(),
          );
        } else if (data["data"] is List) {
          companies.assignAll(
            (data["data"] as List)
                .map((e) => CompanyModel.fromJson(e))
                .toList(),
          );
        }
        isEmployeeFlowCompleted.value = true;

        // if (companies.isNotEmpty) {
        //   showCompanyDropdown.value = true;
        // } else {
        //   ToastWidget.showToastCustom("No companies found");
        // }
      }
    } catch (e) {
      ToastWidget.showToastCustom(e.toString() ?? "Invalid Client Code");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> sendOtpForAdmin() async {
    final onAdminFlip = isEmployeeView.value && !isEmployeeFlowCompleted.value;
    if (onAdminFlip) {
      if (!(adminFlipFormKey.currentState?.validate() ?? false)) return;
    } else {
      if (!formKey.currentState!.validate()) return;
    }
    disposeKeyboard(Get.context!);

    if (usePassword.value) {
      await loginWithPassword();
      return;
    }

    final mobile = employeeMobileNumberController.text.trim();

    try {
      isRequestOTP.value = true;

      final response = await _apiService.postRequest(
        ApiConstants.requestOTP,
        data: {
            "phoneNumber": mobile,
            "clientCode": _clientCodeForAuth,
            // "country_code": "+91",
        },

      );

      log("OTP Response: ${response.data}");

      if (response.statusCode == 200) {
        final responseData = response.data;

        if (responseData["status"] == "success") {
          final otp = responseData["data"]?["otp"] ?? "";
          getOtp.value = otp;
          GetStorageData.saveString(GetStorageData.userType, 'admin');

          ToastWidget.showToastCustom(
            "OTP Sent Successfully: $otp",
            color: AppColors.greenColor
          );

          isOtpSentForEmployeeFlow.value = true;
          isEmployeeFlowCompleted.value = true;
        } else {
          ToastWidget.showToastCustom(responseData["message"]);
        }
      }
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (msg.contains('mobile number and password')) {
        usePassword.value = true;
        ToastWidget.showToastCustom("Enter your password and tap Login", color: Colors.red);
      } else {
        ToastWidget.showToastCustom(msg);
      }
    } finally {
      isRequestOTP.value = false;
    }
  }

  Future<void> verifyOtp() async {
    final enteredOtp = employeeOtpController.text.trim();

    if (enteredOtp.isEmpty) {
      ToastWidget.showToastCustom("OTP required",color: Colors.red);
      return;
    }

    if (enteredOtp.length != 6) {
      ToastWidget.showToastCustom("Enter 6 digit OTP");
      return;
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(enteredOtp)) {
      ToastWidget.showToastCustom("OTP must contain only digits");
      return;
    }

    if (enteredOtp != getOtp.value) {
      ToastWidget.showToastCustom("Invalid OTP. Please try again.");
      return;
    }

    try {
      isLogin.value = true;

      final response = await _apiService.postRequest(
        ApiConstants.login,
        data: {
          "phoneNumber": employeeMobileNumberController.text.trim(),
          "otp": enteredOtp,
          "clientCode": _clientCodeForAuth,
        },
      );
      log("ADMIN---LOGIN Response: ${response.data}");

      if (response.statusCode == 200 && response.data != null) {
        final savedClientCode = _clientCodeForAuth;
         GetStorageData.clearAll();
        final adminResponseModel = AdminModel.fromJson(response.data);
        // loginResponse = loginResponseModel;
        final data = adminResponseModel.data;
        // final data = response.data['data'];

        ToastWidget.showToastCustom("Login Successfully.",
            color: AppColors.greenColor
        );
        await GetStorageData.saveString(GetStorageData.token, data.token);
        await GetStorageData.saveString(GetStorageData.userId, data.id);
        await GetStorageData.saveString(GetStorageData.userType, data.accountRole);
        await GetStorageData.saveString(GetStorageData.loginData, jsonEncode(data.toJson()));
        await GetStorageData.saveString(GetStorageData.isOtpVerified, "true");
        await GetStorageData.saveString(GetStorageData.companyCode, savedClientCode);
         Get.offAllNamed(AppRoutes.adminHomeScreen);

      // if (data['accountRole'] == "admin") {
      //     Get.offAllNamed(AppRoutes.adminHomeScreen);
      //   } else {
      //     Get.offAllNamed(AppRoutes.homeScreen);
      //   }
      }else {
        ToastWidget.showToastCustom(
          response.data['message'] ?? "",
          color: Colors.red,
        );
      }

    } catch (e) {
      ToastWidget.showToastCustom("Login failed",color: Colors.red);
    } finally {
      isLogin.value = false;
    }
  }

  Future<void> sendOtpForEmployee() async {
    if (!formKey.currentState!.validate()) return;
    disposeKeyboard(Get.context!);
    final mobile = mobileNumberController.text.trim();

    if (workerUsesPassword.value) {
      await loginWorkerWithPassword();
      return;
    }

    try {
      isRequestOTP.value = true;

      final response = await _apiService.postRequest(
        ApiConstants.requestOTP,
        data: {
          "phoneNumber": mobile,
          "clientCode": _clientCodeForAuth,
          "loginType": "employee",
        },

      );

      log("OTP Response: ${response.data}");

      if (response.statusCode == 200) {
        final responseData = response.data;

        if (responseData["status"] == "success") {
          final otp = responseData["data"]?["otp"] ?? "";
          getOtp.value = otp;
          GetStorageData.saveString(GetStorageData.userType, 'admin');

          ToastWidget.showToastCustom(
            "OTP Sent Successfully: $otp",
              color: AppColors.greenColor
          );

          isOtpSent.value = true;
        } else {
          ToastWidget.showToastCustom(responseData["message"]);
        }
      }
    } catch (e) {
      ToastWidget.showToastCustom(e.toString());
    } finally {
      isRequestOTP.value = false;
    }
  }

  Future<void> verifyOtpForEmployee() async {
    final enteredOtp = otpController.text.trim();

    if (enteredOtp.isEmpty) {
      ToastWidget.showToastCustom("OTP required",color: Colors.red);
      return;
    }

    if (enteredOtp.length != 6) {
      ToastWidget.showToastCustom("Enter 6 digit OTP");
      return;
    }

    if (!RegExp(r'^[0-9]{6}$').hasMatch(enteredOtp)) {
      ToastWidget.showToastCustom("OTP must contain only digits");
      return;
    }

    if (enteredOtp != getOtp.value) {
      ToastWidget.showToastCustom("Invalid OTP. Please try again.");
      return;
    }

    try {
      isLogin.value = true;

      final response = await _apiService.postRequest(
        ApiConstants.employeeLogin,
        data: {
          "phoneNumber": mobileNumberController.text.trim(),
          "otp": enteredOtp,
          "clientCode": _clientCodeForAuth,
        },
      );
      log("EMPLOYEE---LOGIN Response: ${response.data}");

      if (response.statusCode == 200) {
        await _finishWorkerLogin(response.data);
      }

    } catch (e) {
      ToastWidget.showToastCustom("Login failed",color: Colors.red);
    } finally {
      isLogin.value = false;
    }
  }


  /// Worker login with mobile number + password.
  Future<void> loginWorkerWithPassword() async {
    try {
      isRequestOTP.value = true;
      final response = await _apiService.postRequest(
        ApiConstants.passwordLogin,
        data: {
          "phoneNumber": mobileNumberController.text.trim(),
          "password": adminPasswordController.text,
          "clientCode": _clientCodeForAuth,
          "loginType": "employee",
        },
      );
      if (response.statusCode == 200 && response.data != null) {
        adminPasswordController.clear();
        await _finishWorkerLogin(response.data);
      } else {
        ToastWidget.showToastCustom(response.data?['message']?.toString() ?? "Login failed", color: Colors.red);
      }
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      adminPasswordController.clear();
      ToastWidget.showToastCustom(msg.isNotEmpty ? msg : "Login failed", color: Colors.red);
    } finally {
      isRequestOTP.value = false;
    }
  }

  Future<void> _finishWorkerLogin(dynamic body) async {
    final data = EmployeeLoginResponse.fromJson(body).data;
    ToastWidget.showToastCustom("Login Successfully.", color: AppColors.greenColor);
    await GetStorageData.saveString(GetStorageData.token, data.token);
    await GetStorageData.saveString(GetStorageData.userId, data.user.id);
    await GetStorageData.saveString(GetStorageData.userType, data.user.employeeRole);
    await GetStorageData.saveString(GetStorageData.loginData, jsonEncode(data.user.toJson()));
    await GetStorageData.saveString(GetStorageData.isOtpVerified, "true");
    await GetStorageData.saveString(GetStorageData.companyCode, _clientCodeForAuth);
    await ScreenSecurityService.enableForEmployee();
    Get.offAllNamed(AppRoutes.homeScreen);
  }

  Future<void> logout() async {
    try {
      isLogoutLoading.value = true;

      final token = GetStorageData.readString(GetStorageData.token);

      if (token == null) {
        ToastWidget.showToastCustom("User not logged in");
        return;
      }

      final response = await _apiService.postRequest(
        ApiConstants.logOut,
        headers: {
          "Authorization": "Bearer $token",
          // "accept": "*/*",
        },
      );

      log("Logout Response: ${response.data}");

      if (response.statusCode == 200) {
        ToastWidget.showToastCustom(
          response.data['message'] ?? "Logout Successfully!",
            color: AppColors.greenColor
        );
        await GetStorageData.removeData(GetStorageData.loginData);
        await ScreenSecurityService.disable();
        final lastClientCode = GetStorageData.readString(GetStorageData.companyCode);
        GetStorageData.clearAll();
        await GetStorageData.saveString(GetStorageData.isOtpVerified, "false");
        if (lastClientCode is String && lastClientCode.isNotEmpty) {
          await GetStorageData.saveString(GetStorageData.companyCode, lastClientCode);
        }
        openClientCode(admin: true);
        Get.delete<UserProfileController>();

        Get.offAllNamed(AppRoutes.loginScreen);
      }

    } catch (e) {
      ToastWidget.showToastCustom(
        "Logout failed",
        color: Colors.red,
      );
      isLogoutLoading.value = false;
    }finally{
      isLogoutLoading.value = false;

    }
  }

}
