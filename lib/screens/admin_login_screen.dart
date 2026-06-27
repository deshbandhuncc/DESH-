import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'admin_dashboard_screen.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() =>
      _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _passcodeCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  Future<String> _getDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    String? id = prefs.getString('device_id');
    if (id != null) return id;
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final info = await deviceInfo.androidInfo;
      id = info.id;
    } else {
      id = DateTime.now().millisecondsSinceEpoch.toString();
    }
    await prefs.setString('device_id', id!);
    return id;
  }

  Future<void> _login() async {
    final passcode = _passcodeCtrl.text.trim();
    if (passcode.isEmpty) {
      setState(() => _error = 'Enter your admin passcode.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await Supabase.instance.client
          .from('admins')
          .select()
          .eq('passcode', passcode)
          .maybeSingle();

      if (result == null) {
        setState(() {
          _error = 'Incorrect passcode.';
          _loading = false;
        });
        return;
      }

      // Register device ID for this admin if not already set
      final deviceId = await _getDeviceId();
      if (result['device_id'] == null ||
          result['device_id'].toString().isEmpty) {
        await Supabase.instance.client
            .from('admins')
            .update({'device_id': deviceId})
            .eq('id', result['id']);
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => AdminDashboardScreen(
                admin: result),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _passcodeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(title: const Text('Admin Login')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 56,
                  color: Color(0xFF117A65)),
              const SizedBox(height: 16),
              const Text('Admin Access',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                        color:
                            Colors.black.withOpacity(0.06),
                        blurRadius: 10)
                  ],
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: _passcodeCtrl,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'Admin Passcode',
                        prefixIcon:
                            const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility_outlined
                              : Icons
                                  .visibility_off_outlined),
                          onPressed: () => setState(
                              () => _obscure = !_obscure),
                        ),
                        filled: true,
                        fillColor:
                            const Color(0xFFF4F6F8),
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _login(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red[50],
                          borderRadius:
                              BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                                Icons.error_outline,
                                color: Colors.red,
                                size: 16),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(_error!,
                                  style: const TextStyle(
                                      color: Colors.red,
                                      fontSize: 13)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed:
                            _loading ? null : _login,
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(0xFF117A65),
                        ),
                        child: _loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color:
                                            Colors.white))
                            : const Text('Sign In',
                                style: TextStyle(
                                    fontSize: 16)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}