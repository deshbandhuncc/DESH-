import 'package:flutter/material.dart';
import 'class_attendance_screen.dart';
import 'event_screen.dart';

class AttendanceTypeScreen extends StatelessWidget {
  const AttendanceTypeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mark Attendance')),
      backgroundColor: const Color(0xFFF4F6F8),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            const Text(
              'Select type',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A5276),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Class attendance counts toward percentage.\nEvents are recorded separately.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 32),
            _TypeCard(
              icon: Icons.school_rounded,
              title: 'Class',
              subtitle: 'Parade or Practice',
              color: const Color(0xFF1A5276),
              options: const ['Parade', 'Practice'],
              onSelect: (type) => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ClassAttendanceScreen(classType: type),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _TypeCard(
              icon: Icons.event_rounded,
              title: 'Event',
              subtitle: 'Drill, Camp, Volunteers and more',
              color: const Color(0xFF7D3C98),
              options: const [
                'Drill',
                'Camp',
                'Volunteers',
                'Lecture',
                'Unit Work',
              ],
              onSelect: (type) => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EventScreen(eventType: type),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final List<String> options;
  final Function(String) onSelect;

  const _TypeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.options,
    required this.onSelect,
  });

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select $title type',
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            ...options.map((opt) => ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withOpacity(0.1),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  title: Text(opt),
                  onTap: () {
                    Navigator.pop(context);
                    onSelect(opt);
                  },
                )),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showOptions(context),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 30),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: color)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 13, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: options
                        .map((o) => Chip(
                              label: Text(o,
                                  style: const TextStyle(
                                      fontSize: 11)),
                              backgroundColor:
                                  color.withOpacity(0.08),
                              padding: EdgeInsets.zero,
                              materialTapTargetSize:
                                  MaterialTapTargetSize
                                      .shrinkWrap,
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios,
                size: 16, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }
}
