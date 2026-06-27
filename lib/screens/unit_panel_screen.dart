import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'dart:async';
import 'home_screen.dart';

class UnitPanelScreen extends StatefulWidget {
  const UnitPanelScreen({super.key});

  @override
  State<UnitPanelScreen> createState() =>
      _UnitPanelScreenState();
}

class _UnitPanelScreenState extends State<UnitPanelScreen> {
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
      setState(() => _error = 'Enter the unit passcode.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Verify passcode
      final result = await Supabase.instance.client
          .from('app_settings')
          .select('value')
          .eq('key', 'attendance_passcode')
          .single();

      final correct = result['value'] as String;
      if (passcode != correct) {
        setState(() {
          _error = 'Incorrect passcode.';
          _loading = false;
        });
        return;
      }

      final deviceId = await _getDeviceId();
      final deviceName = await _getDeviceName();
      final today = DateTime.now()
          .toIso8601String()
          .substring(0, 10);

      // Check if this device belongs to an admin
      // Admins are trusted forever — no daily approval
      final adminCheck = await Supabase.instance.client
          .from('admins')
          .select('id')
          .eq('device_id', deviceId)
          .maybeSingle();

      if (adminCheck != null) {
        // Admin device — go straight in, no approval needed
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
                builder: (_) => const HomeScreen()),
          );
        }
        return;
      }

      // Check if already approved today (for non-admins)
      final existing = await Supabase.instance.client
          .from('unit_panel_requests')
          .select()
          .eq('device_id', deviceId)
          .eq('request_date', today)
          .eq('status', 'approved')
          .maybeSingle();

      if (existing != null) {
        // Already approved today — go straight in
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
                builder: (_) => const HomeScreen()),
          );
        }
        return;
      }

      // Check if pending request exists for today
      final pending = await Supabase.instance.client
          .from('unit_panel_requests')
          .select()
          .eq('device_id', deviceId)
          .eq('request_date', today)
          .eq('status', 'pending')
          .maybeSingle();

      String requestId;
      if (pending != null) {
        requestId = pending['id'] as String;
      } else {
        // Delete any old rejected requests from this device
        await Supabase.instance.client
            .from('unit_panel_requests')
            .delete()
            .eq('device_id', deviceId)
            .neq('status', 'pending');

        final inserted = await Supabase.instance.client
            .from('unit_panel_requests')
            .insert({
              'device_id': deviceId,
              'device_name': deviceName,
              'request_date': today,
              'status': 'pending',
            })
            .select()
            .single();
        requestId = inserted['id'] as String;
      }

      // Go to waiting screen
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => _UnitPanelWaitingScreen(
              requestId: requestId,
              deviceId: deviceId,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _error = 'Error. Check internet connection.';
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
      appBar: AppBar(title: const Text('Unit Panel')),
      body: Center(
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
                child: const Icon(Icons.lock_outlined,
                    size: 48, color: Colors.white),
              ),
              const SizedBox(height: 24),
              const Text(
                'DBC Panel Access',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A5276),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Enter the passcode to request access',
                style: TextStyle(
                    color: Colors.grey, fontSize: 14),
              ),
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
                        prefixIcon: const Icon(
                            Icons.lock_outline),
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
                        child: _loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color:
                                            Colors.white))
                            : const Text('Request Access',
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

// ── Waiting screen ────────────────────────────────────────────

class _UnitPanelWaitingScreen extends StatefulWidget {
  final String requestId;
  final String deviceId;

  const _UnitPanelWaitingScreen({
    required this.requestId,
    required this.deviceId,
  });

  @override
  State<_UnitPanelWaitingScreen> createState() =>
      _UnitPanelWaitingScreenState();
}

class _UnitPanelWaitingScreenState
    extends State<_UnitPanelWaitingScreen> {
  Timer? _timer;
  String _status = 'pending';

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _timer =
        Timer.periodic(const Duration(seconds: 5), (_) {
      _checkStatus();
    });
  }

  Future<void> _checkStatus() async {
    try {
      final result = await Supabase.instance.client
          .from('unit_panel_requests')
          .select('status')
          .eq('id', widget.requestId)
          .single();

      final status = result['status'] as String;

      if (status == 'approved') {
        _timer?.cancel();
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
                builder: (_) => const HomeScreen()),
          );
        }
      } else if (status == 'rejected') {
        _timer?.cancel();
        setState(() => _status = 'rejected');
      }
    } catch (e) {
      // Keep polling silently
    }
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    await Supabase.instance.client
        .from('unit_panel_requests')
        .delete()
        .eq('id', widget.requestId);
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => const UnitPanelScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(title: const Text('Unit Panel')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: _status == 'pending'
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(
                      color: Color(0xFF1A5276),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Waiting for Admin Approval',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A5276),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Your request has been sent to the admin.\nOnce approved you will get access automatically.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Checking every 5 seconds...',
                      style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12),
                    ),
                    const SizedBox(height: 32),
                    OutlinedButton(
                      onPressed: _cancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(
                            color: Colors.red),
                      ),
                      child: const Text('Cancel Request'),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cancel_outlined,
                        size: 64, color: Colors.red),
                    const SizedBox(height: 24),
                    const Text(
                      'Request Rejected',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.red,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'An admin has rejected this request.\nContact your unit admin if this is a mistake.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: Colors.grey,
                          fontSize: 14),
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: () =>
                          Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                const UnitPanelScreen()),
                      ),
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}