import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();

  static Future<bool> isSelfieEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('selfie_mode') ?? false;
  }
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _selfieMode = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _selfieMode = prefs.getBool('selfie_mode') ?? false;
      _loading = false;
    });
  }

  Future<void> _toggleSelfie(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('selfie_mode', value);
    setState(() => _selfieMode = value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                const SizedBox(height: 16),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 6,
                      )
                    ],
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text(
                          'Selfie mode',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'When ON — camera opens each time a cadet is marked present. Use this when proxy is suspected.',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: _selfieMode,
                        activeColor: const Color(0xFF1A5276),
                        onChanged: _toggleSelfie,
                      ),
                      if (_selfieMode)
                        Container(
                          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3CD),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: Colors.orange.shade300),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  color: Colors.orange, size: 18),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Selfie mode is ON. Camera will open for every cadet marked present.',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.brown),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F6F8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('How selfie mode works',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13)),
                      SizedBox(height: 6),
                      Text(
                        '• Normal days: keep selfie mode OFF. Attendance is fast.\n'
                        '• Problem days: turn selfie mode ON. Every "Present" tap opens the front camera.\n'
                        '• Cadet takes their own selfie — saved with name, date and timestamp.\n'
                        '• Admin can review all selfies in the Day View tab.',
                        style:
                            TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}