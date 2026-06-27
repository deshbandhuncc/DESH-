import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'home_screen.dart';
import 'login_screen.dart';

class WaitingApprovalScreen extends StatefulWidget {
  final String requestId;
  const WaitingApprovalScreen({super.key, required this.requestId});

  @override
  State<WaitingApprovalScreen> createState() =>
      _WaitingApprovalScreenState();
}

class _WaitingApprovalScreenState
    extends State<WaitingApprovalScreen> {
  final _supabase = Supabase.instance.client;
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
    // Check every 5 seconds if request was approved
    _timer = Timer.periodic(const Duration(seconds: 5), (_) async {
      await _checkStatus();
    });
  }

  Future<void> _checkStatus() async {
    try {
      final result = await _supabase
          .from('login_requests')
          .select('status, device_id')
          .eq('id', widget.requestId)
          .single();

      final status = result['status'] as String;
      final deviceId = result['device_id'] as String;

      if (status == 'approved') {
        _timer?.cancel();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_trusted_device', true);
        await prefs.setString('device_id', deviceId);
        await prefs.remove('pending_request_id');

        // Mark device as trusted in Supabase
        final deviceName =
            prefs.getString('device_name') ?? 'Unknown Device';
        await _supabase.from('devices').upsert({
          'device_id': deviceId,
          'device_name': deviceName,
          'is_trusted': true,
        });

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const HomeScreen()),
          );
        }
      } else if (status == 'rejected') {
        _timer?.cancel();
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('pending_request_id');
        await prefs.remove('device_id');

        setState(() => _status = 'rejected');
      } else {
        setState(() => _status = 'pending');
      }
    } catch (e) {
      // Keep polling silently
    }
  }

  Future<void> _cancelRequest() async {
    _timer?.cancel();
    await _supabase
        .from('login_requests')
        .delete()
        .eq('id', widget.requestId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pending_request_id');
    await prefs.remove('device_id');
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_status == 'pending') ...[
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
                    'Your login request has been sent.\nAn admin will approve your device shortly.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This screen checks automatically every 5 seconds.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 32),
                  OutlinedButton(
                    onPressed: _cancelRequest,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                    child: const Text('Cancel Request'),
                  ),
                ] else ...[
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
                    'An admin has rejected this login request.\nContact your unit admin if you think this is a mistake.',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(color: Colors.grey, fontSize: 14),
                  ),
                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const LoginScreen()),
                    ),
                    child: const Text('Back to Login'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
