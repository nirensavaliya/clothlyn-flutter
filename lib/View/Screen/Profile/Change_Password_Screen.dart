import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../Common/Get_storage_data.dart';
import '../../Common/Toast.dart';
import '../../Constant/Api_Service.dart';
import '../../Constant/App_Colors.dart';
import '../../Widget/App_Buttons.dart';
import '../../Widget/Custom_Appbar.dart';

/// "Change password" for the logged-in admin (same API and rules as the website).
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  String _error = '';
  bool _saving = false;
  bool _hidden = true;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_next.text.length < 6) return setState(() => _error = 'New password must be at least 6 characters.');
    if (_next.text != _again.text) return setState(() => _error = 'The two new passwords do not match.');
    setState(() {
      _saving = true;
      _error = '';
    });
    try {
      await ApiService().postRequest(
        'users/change-password',
        data: {'currentPassword': _current.text, 'newPassword': _next.text},
        headers: {'Authorization': 'Bearer ${GetStorageData.readString(GetStorageData.token) ?? ''}'},
      );
      ToastWidget.showToastCustom('Password changed', color: const Color(0xFF2E7D32));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      final data = e is DioException ? e.response?.data : null;
      if (mounted) {
        setState(() {
          _saving = false;
          _error = data is Map && data['message'] != null ? '${data['message']}' : 'Could not change the password';
        });
      }
    }
  }

  Widget _field(TextEditingController ctl, String label, [String? hint]) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextField(
          controller: ctl,
          obscureText: _hidden,
          decoration: InputDecoration(
            labelText: label,
            helperText: hint,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: IconButton(
              icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _hidden = !_hidden),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: commonAppBar(title: 'Change password'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _field(_current, 'Current password', 'Leave empty if you have never set a password.'),
          _field(_next, 'New password', 'At least 6 characters.'),
          _field(_again, 'New password again'),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error, style: const TextStyle(color: Colors.red)),
            ),
          SizedBox(
            width: double.infinity,
            child: appPrimaryButton(_saving ? 'Saving...' : 'Save', _saving ? null : _save),
          ),
        ],
      ),
    );
  }
}
