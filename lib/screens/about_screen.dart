import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      backgroundColor: const Color(0xFFF4F6F8),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Column(
              children: [
                Icon(Icons.shield_outlined,
                    size: 56, color: Color(0xFF1A5276)),
                SizedBox(height: 12),
                Text(
                  'DESH ',
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A5276)),
                ),
                SizedBox(height: 4),
                Text('Version 2.0.0',
                    style: TextStyle(
                        color: Colors.grey, fontSize: 13)),
                SizedBox(height: 16),
                Text(
                  'Built for NCC units to digitally manage cadet attendance, events, and leave reports.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Contact',
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15)),
                SizedBox(height: 12),
                Text(
                  'For any issues contact your admin.',
                  style: TextStyle(
                      color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}