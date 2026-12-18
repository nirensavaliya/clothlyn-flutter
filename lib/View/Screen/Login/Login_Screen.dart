import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';

import '../../../Controller/Login_Controller.dart';
import '../../Constant/App_Colors.dart';
import '../../Constant/App_Font.dart';
import '../../Constant/App_Images.dart';
import '../../Utills/Global.dart';
import '../../Widget/Brand.dart';

/// Login, laid out like the website: logo, one card, "Powered by" at the bottom.
/// Client Code first, then admin or worker login (password or OTP, as the client is set).
class LoginScreen extends StatelessWidget {
  LoginScreen({super.key});

  final LoginController c = Get.put(LoginController());

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => disposeKeyboard(context),
      child: Scaffold(
        backgroundColor: AppColors.bgCream,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const PageBackground(),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SizedBox(height: 16),
                        Column(
                          children: [
                            Image.asset(AppImages.logo, width: 118),
                            const SizedBox(height: 28),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 400),
                              child: Obx(() => _view()),
                            ),
                          ],
                        ),
                        const Padding(padding: EdgeInsets.only(top: 20, bottom: 12), child: PoweredBy()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _view() {
    if (c.showClientCode.value) return _clientCode();
    if (c.isEmployeeFlowCompleted.value && c.isOtpSentForEmployeeFlow.value) return _adminOtp();
    if (c.isEmployeeView.value) return _admin();
    if (c.isOtpSent.value) return _workerOtp();
    return _worker();
  }

  // ---------------------------------------------------------------- views

  Widget _clientCode() {
    final forAdmin = c.clientCodeForAdmin.value;
    return _Card(
      formKey: c.clientCodeFormKey,
      title: 'Client Code',
      subtitle: 'Enter your company client code',
      children: [
        const _Label('Client Code'),
        _Field(
          controller: c.employeeCodeController,
          hint: 'e.g. GI1001',
          formatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
            LengthLimitingTextInputFormatter(6),
            TextInputFormatter.withFunction((_, v) => v.copyWith(text: v.text.toUpperCase())),
          ],
          validator: (v) => (v == null || v.trim().isEmpty) ? 'Client code is required' : null,
          onSubmitted: (_) => c.continueWithClientCode(),
        ),
        const SizedBox(height: 20),
        _Button(
          label: c.isLoading.value ? 'Verifying...' : 'Continue',
          onTap: c.isLoading.value ? null : c.continueWithClientCode,
        ),
        const SizedBox(height: 18),
        _Switch(
          question: forAdmin ? 'Are you an employee?' : 'Are you an administrator?',
          onTap: () => c.openClientCode(admin: !forAdmin),
        ),
      ],
    );
  }

  Widget _admin() {
    final password = c.usePassword.value;
    return _Card(
      formKey: c.adminFlipFormKey,
      title: 'Admin',
      code: c.activeClientCode.value,
      subtitle: password ? 'Sign in with your mobile number and password' : 'Sign in with your admin phone number',
      children: [
        const _Label('Phone Number'),
        _mobileField(c.employeeMobileNumberController),
        if (password) ..._passwordFields('Ask your admin, or Clothlyn support, to set a new one.', c.sendOtpForAdmin),
        const SizedBox(height: 20),
        _backAndSubmit(
          admin: true,
          label: c.isRequestOTP.value ? 'Please wait...' : (password ? 'Sign In' : 'Send OTP'),
          onTap: c.isRequestOTP.value ? null : c.sendOtpForAdmin,
        ),
        const SizedBox(height: 18),
        _Switch(question: 'Are you an employee?', onTap: () => c.openClientCode(admin: false)),
      ],
    );
  }

  Widget _worker() {
    final password = c.workerUsesPassword.value;
    return _Card(
      formKey: c.formKey,
      title: 'Employee login',
      code: c.activeClientCode.value,
      subtitle: password ? 'Sign in with your mobile number and password' : 'Enter your registered mobile number',
      children: [
        const _Label('Mobile Number'),
        _mobileField(c.mobileNumberController),
        if (password) ..._passwordFields('Ask your admin to set a new one.', c.sendOtpForEmployee),
        const SizedBox(height: 20),
        _backAndSubmit(
          admin: false,
          label: c.isRequestOTP.value ? 'Please wait...' : (password ? 'Sign In' : 'Send OTP'),
          onTap: c.isRequestOTP.value ? null : c.sendOtpForEmployee,
        ),
        const SizedBox(height: 18),
        _Switch(question: 'Are you an administrator?', onTap: () => c.openClientCode(admin: true)),
      ],
    );
  }

  Widget _adminOtp() => _otp(
        formKey: c.formKey,
        mobile: c.employeeMobileNumberController.text,
        controller: c.employeeOtpController,
        onVerify: c.verifyOtp,
        onChangeNumber: () {
          c.employeeOtpController.clear();
          c.isOtpSentForEmployeeFlow.value = false;
          c.isEmployeeFlowCompleted.value = false;
        },
      );

  Widget _workerOtp() => _otp(
        formKey: c.formKey,
        mobile: c.mobileNumberController.text,
        controller: c.otpController,
        onVerify: c.verifyOtpForEmployee,
        onChangeNumber: () {
          c.otpController.clear();
          c.isOtpSent.value = false;
        },
      );

  Widget _otp({
    required GlobalKey<FormState> formKey,
    required String mobile,
    required TextEditingController controller,
    required VoidCallback onVerify,
    required VoidCallback onChangeNumber,
  }) {
    final otp = c.getOtp.value;
    final box = PinTheme(
      width: 40,
      height: 44,
      textStyle: TextStyle(fontSize: 17, fontFamily: FontFamily.hanKenBold, color: AppColors.titleColor),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.borderColor)),
    );
    return _Card(
      formKey: formKey,
      title: 'Enter OTP',
      subtitle: otp.isEmpty ? 'An OTP has been sent to $mobile' : 'An OTP has been sent to $mobile\nOTP: $otp',
      children: [
        Center(
          child: Pinput(
            controller: controller,
            length: 6,
            keyboardType: TextInputType.number,
            defaultPinTheme: box,
            focusedPinTheme: box.copyWith(
              decoration: box.decoration!.copyWith(border: Border.all(color: AppColors.appBtnColor, width: 1.5)),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _Button(label: c.isLogin.value ? 'Verifying...' : 'Login', onTap: c.isLogin.value ? null : onVerify),
        const SizedBox(height: 16),
        Center(child: _Link('Change mobile number', onChangeNumber)),
      ],
    );
  }

  // ---------------------------------------------------------------- pieces

  Widget _mobileField(TextEditingController controller) => _Field(
        controller: controller,
        hint: 'Enter mobile number',
        prefix: '+91',
        keyboard: TextInputType.phone,
        formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
        validator: (v) {
          if (v == null || v.isEmpty) return 'Mobile number is required';
          if (v.length != 10) return 'Mobile number must be 10 digits';
          return null;
        },
      );

  List<Widget> _passwordFields(String help, VoidCallback onSubmit) => [
        const SizedBox(height: 14),
        const _Label('Password'),
        _Field(
          controller: c.adminPasswordController,
          hint: 'Enter password',
          obscure: c.hidePassword.value,
          keyboard: TextInputType.visiblePassword,
          suffix: IconButton(
            iconSize: 19,
            icon: Icon(c.hidePassword.value ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: AppColors.hintTextColor),
            onPressed: () => c.hidePassword.value = !c.hidePassword.value,
          ),
          validator: (v) => (v == null || v.isEmpty) ? 'Password is required' : null,
          onSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 6),
        Text('Forgot password? $help',
            style: TextStyle(fontSize: 11.5, fontFamily: FontFamily.hanKenRegular, color: AppColors.hintTextColor)),
      ];

  /// "Back" (to the Client Code step) beside the main button, as on the website.
  Widget _backAndSubmit({required bool admin, required String label, required VoidCallback? onTap}) => Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: () => c.openClientCode(admin: admin),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.borderColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('Back',
                    style: TextStyle(fontSize: 14, fontFamily: FontFamily.hanKenSemiBold, color: AppColors.appBtnColor)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: _Button(label: label, onTap: onTap)),
        ],
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.formKey, required this.title, required this.subtitle, required this.children, this.code});

  final GlobalKey<FormState> formKey;
  final String title;
  final String subtitle;
  final String? code;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 22),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      decoration: BoxDecoration(
        color: const Color(0xF7F9F6F1),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE8DFD4)),
        boxShadow: const [BoxShadow(color: Color(0x1F4B443A), blurRadius: 30, offset: Offset(0, 14), spreadRadius: -8)],
      ),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontFamily: FontFamily.hanKenBold, color: AppColors.titleColor)),
            const SizedBox(height: 6),
            if (code != null)
              Text('Client: $code',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, fontFamily: FontFamily.hanKenMedium, color: AppColors.titleColor)),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, fontFamily: FontFamily.hanKenRegular, color: AppColors.textColor)),
            const SizedBox(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
          TextSpan(text: text, children: const [TextSpan(text: ' *', style: TextStyle(color: Colors.red))]),
          style: TextStyle(fontSize: 12.5, fontFamily: FontFamily.hanKenSemiBold, color: AppColors.titleColor),
        ),
      );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.prefix,
    this.suffix,
    this.obscure = false,
    this.keyboard,
    this.formatters,
    this.validator,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final String? prefix;
  final Widget? suffix;
  final bool obscure;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: color, width: width));

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 14.5, fontFamily: FontFamily.hanKenRegular, color: AppColors.titleColor);
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      inputFormatters: formatters,
      validator: validator,
      onFieldSubmitted: onSubmitted,
      textInputAction: TextInputAction.done,
      cursorColor: AppColors.accentBrown,
      style: style,
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        hintText: hint,
        hintStyle: style.copyWith(color: AppColors.hintTextColor.withValues(alpha: 0.75)),
        prefixIcon: prefix == null
            ? null
            : Padding(padding: const EdgeInsets.only(left: 12), child: Text(prefix!, style: style)),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: suffix,
        suffixIconConstraints: const BoxConstraints(maxHeight: 40),
        errorStyle: const TextStyle(fontSize: 11.5),
        border: _border(AppColors.borderColor),
        enabledBorder: _border(AppColors.borderColor),
        focusedBorder: _border(AppColors.appBtnColor, 1.4),
        errorBorder: _border(Colors.red),
        focusedErrorBorder: _border(Colors.red, 1.4),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.appBtnColor,
            disabledBackgroundColor: AppColors.appBtnColor.withValues(alpha: 0.6),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: Text(label, style: TextStyle(fontSize: 14, fontFamily: FontFamily.hanKenSemiBold, color: Colors.white)),
        ),
      );
}

class _Link extends StatelessWidget {
  const _Link(this.text, this.onTap);

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Text(text, style: TextStyle(fontSize: 13, fontFamily: FontFamily.hanKenBold, color: AppColors.appBtnColor)),
      );
}

/// "Are you an employee?  Click here"
class _Switch extends StatelessWidget {
  const _Switch({required this.question, required this.onTap});

  final String question;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        children: [
          Text('$question ',
              style: TextStyle(fontSize: 13, fontFamily: FontFamily.hanKenMedium, color: AppColors.textColor)),
          _Link('Click here', onTap),
        ],
      );
}
