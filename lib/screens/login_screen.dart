import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';
import 'home_screen.dart';
import 'waiting_approval_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _passcodeCtrl = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  String? _error;
  final _supabase = Supabase.instance.client;

  Future<String> _getDeviceId() async {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final info = await deviceInfo.androidInfo;
      return info.id;
    }
    return 'unknown_device';
  }

  Future<String> _getDeviceName() async {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final info = await deviceInfo.androidInfo;
      return '${info.brand} ${info.model}';
    }
    return 'Unknown Device';
  }

  Future<void> _login() async {
    final passcode = _passcodeCtrl.text.trim();
    if (passcode.isEmpty) {
      setState(() => _error = 'Please enter your passcode.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Check passcode in app_settings
      final result = await _supabase
          .from('app_settings')
          .select('value')
          .eq('key', 'attendance_passcode')
          .single();

      final correctPasscode = result['value'] as String;

      if (passcode != correctPasscode) {
        setState(() {
          _error = 'Incorrect passcode. Try again.';
          _loading = false;
        });
        return;
      }

      // Passcode correct — check if device is trusted
      final deviceId = await _getDeviceId();
      final deviceName = await _getDeviceName();
      final prefs = await SharedPreferences.getInstance();

      final trusted = await _supabase
          .from('devices')
          .select()
          .eq('device_id', deviceId)
          .eq('is_trusted', true)
          .maybeSingle();

      if (trusted != null) {
        // Known trusted device — go straight to home
        await prefs.setBool('is_trusted_device', true);
        await prefs.setString('device_id', deviceId);
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
        }
        return;
      }

      // New device — create login request
      final existing = await _supabase
          .from('login_requests')
          .select()
          .eq('device_id', deviceId)
          .eq('status', 'pending')
          .maybeSingle();

      String requestId;
      if (existing != null) {
        requestId = existing['id'] as String;
      } else {
        final inserted = await _supabase
            .from('login_requests')
            .insert({
              'device_id': deviceId,
              'device_name': deviceName,
              'status': 'pending',
            })
            .select()
            .single();
        requestId = inserted['id'] as String;
      }

      await prefs.setString('pending_request_id', requestId);
      await prefs.setString('device_id', deviceId);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                WaitingApprovalScreen(requestId: requestId),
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A5276),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.shield_outlined,
                      size: 48, color: Colors.white),
                ),
                const SizedBox(height: 24),
                const Text(
                  'NCC Attendance',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A5276),
                  ),
                ),
                const SizedBox(height: 6),
                const Text('Enter your passcode to continue',
                    style:
                        TextStyle(color: Colors.grey, fontSize: 14)),
                const SizedBox(height: 36),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 10,
                      )
                    ],
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _passcodeCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'Passcode',
                          prefixIcon:
                              const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () => setState(
                                () => _obscure = !_obscure),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF4F6F8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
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
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline,
                                  color: Colors.red, size: 16),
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
                          onPressed: _loading ? null : _login,
                          child: _loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white))
                              : const Text('Sign In',
                                  style:
                                      TextStyle(fontSize: 16)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
