import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'settings_screen.dart';
import 'cadet_detail_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final Map<String, dynamic> admin;
  const AdminDashboardScreen({super.key, required this.admin});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _supabase = Supabase.instance.client;
  int _selectedTab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin['name']),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _tab('Day View', 0),
                  _tab('% Report', 1),
                  _tab('Cadets', 2),
                  _tab('Events', 3),
                  _tab('Leave', 4),
                  _tab('Approvals', 5),
                ],
              ),
            ),
          ),
          Expanded(
            child: _selectedTab == 0
                ? _DayViewTab(supabase: _supabase)
                : _selectedTab == 1
                    ? _PercentTab(supabase: _supabase)
                    : _selectedTab == 2
                        ? _CadetsTab(supabase: _supabase)
                        : _selectedTab == 3
                            ? _EventsTab(supabase: _supabase)
                            : _selectedTab == 4
                                ? _LeaveTab(
                                    supabase: _supabase,
                                    adminName: widget.admin['name'])
                                : _ApprovalsTab(
                                    supabase: _supabase,
                                    adminName: widget.admin['name']),
          ),
        ],
      ),
    );
  }

  Widget _tab(String label, int index) {
    final selected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? const Color(0xFF1A5276) : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            color: selected ? const Color(0xFF1A5276) : Colors.grey,
          ),
        ),
      ),
    );
  }
}

// ── Shared date range picker widget ──────────────────────────

class _DateRangeRow extends StatelessWidget {
  final DateTime from;
  final DateTime to;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;
  final String label;

  const _DateRangeRow({
    required this.from,
    required this.to,
    required this.onPickFrom,
    required this.onPickTo,
    this.label = 'Range:',
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onPickFrom,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              DateFormat('dd MMM yy').format(from),
              style: const TextStyle(
                  color: Color(0xFF1A5276),
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text('→', style: TextStyle(color: Colors.grey)),
        ),
        GestureDetector(
          onTap: onPickTo,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              DateFormat('dd MMM yy').format(to),
              style: const TextStyle(
                  color: Color(0xFF1A5276),
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Quick range chips ─────────────────────────────────────────

class _QuickRanges extends StatelessWidget {
  final Function(DateTime from, DateTime to) onSelect;

  const _QuickRanges({required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final ranges = {
      'Today': [now, now],
      '7 Days': [now.subtract(const Duration(days: 6)), now],
      '30 Days': [now.subtract(const Duration(days: 29)), now],
      'This Month': [DateTime(now.year, now.month, 1), now],
      'All': [DateTime(2024, 1, 1), now],
    };

    return SizedBox(
      height: 32,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: ranges.entries.map((e) {
          return GestureDetector(
            onTap: () => onSelect(e.value[0], e.value[1]),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1A5276).withOpacity(0.08),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: const Color(0xFF1A5276).withOpacity(0.3)),
              ),
              child: Text(
                e.key,
                style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF1A5276),
                    fontWeight: FontWeight.w500),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Day View ──────────────────────────────────────────────────

class _DayViewTab extends StatefulWidget {
  final SupabaseClient supabase;
  const _DayViewTab({required this.supabase});

  @override
  State<_DayViewTab> createState() => _DayViewTabState();
}

class _DayViewTabState extends State<_DayViewTab> {
  DateTime _from = DateTime.now();
  DateTime _to = DateTime.now();
  List<Map<String, dynamic>> _records = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final fromStr = DateFormat('yyyy-MM-dd').format(_from);
      final toStr = DateFormat('yyyy-MM-dd').format(_to);

      final data = await widget.supabase
          .from('attendance')
          .select('*, cadets(name, regimental_no, rank)')
          .gte('date', fromStr)
          .lte('date', toStr)
          .order('date', ascending: false)
          .order('marked_at', ascending: true);

      setState(() {
        _records = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _pickFrom() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(2024),
      lastDate: _to,
    );
    if (picked != null) {
      setState(() => _from = picked);
      await _load();
    }
  }

  Future<void> _pickTo() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _to,
      firstDate: _from,
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _to = picked);
      await _load();
    }
  }

  Future<void> _exportCSV() async {
    if (_records.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('No records to export.')));
      return;
    }

    final fromStr = DateFormat('dd MMM yyyy').format(_from);
    final toStr = DateFormat('dd MMM yyyy').format(_to);

    final rows = [
      ['Date', 'Name', 'Regimental No', 'Rank', 'Class Type', 'Marked At'],
      ..._records.map((r) {
        final cadet = r['cadets'] as Map;
        final time = DateTime.parse(r['marked_at']).toLocal();
        return [
          r['date'],
          cadet['name'],
          cadet['regimental_no'],
          cadet['rank'] ?? '',
          r['class_type'],
          DateFormat('dd MMM yyyy hh:mm:ss a').format(time),
        ];
      }),
    ];

    final csv = const ListToCsvConverter().convert(rows);
    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'attendance_${DateFormat('ddMMMyy').format(_from)}_to_${DateFormat('ddMMMyy').format(_to)}.csv';
    final file = File('${dir.path}/$filename');
    await file.writeAsString(csv);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'NCC Attendance $fromStr to $toStr',
      text: '${_records.length} records from $fromStr to $toStr',
    );
  }

  void _viewSelfie(String url, String name, DateTime markedAt) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Color(0xFF1A5276),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Row(children: [
                    const Icon(Icons.calendar_today,
                        size: 12, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(DateFormat('dd MMM yyyy').format(markedAt),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                    const SizedBox(width: 12),
                    const Icon(Icons.access_time,
                        size: 12, color: Colors.white70),
                    const SizedBox(width: 4),
                    Text(DateFormat('hh:mm:ss a').format(markedAt),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ]),
                ],
              ),
            ),
            Image.network(url,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, prog) => prog == null
                    ? child
                    : const Padding(
                        padding: EdgeInsets.all(40),
                        child: CircularProgressIndicator())),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(DateFormat('hh:mm:ss a').format(markedAt),
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Close')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Group records by date for cleaner display
  Map<String, List<Map<String, dynamic>>> get _grouped {
    final Map<String, List<Map<String, dynamic>>> map = {};
    for (final r in _records) {
      final date = r['date'] as String;
      map.putIfAbsent(date, () => []).add(r);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _grouped;
    final dates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateRangeRow(
                from: _from,
                to: _to,
                onPickFrom: _pickFrom,
                onPickTo: _pickTo,
              ),
              const SizedBox(height: 10),
              _QuickRanges(onSelect: (f, t) {
                setState(() {
                  _from = f;
                  _to = t;
                });
                _load();
              }),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_records.length} records across ${dates.length} day(s)',
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              TextButton.icon(
                onPressed: _exportCSV,
                icon: const Icon(Icons.download_outlined, size: 16),
                label: const Text('Export'),
                style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF1A5276)),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _records.isEmpty
                  ? const Center(
                      child: Text('No records in this range',
                          style: TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      itemCount: dates.length,
                      itemBuilder: (_, di) {
                        final date = dates[di];
                        final dayRecords = grouped[date]!;
                        final displayDate = DateFormat('dd MMM yyyy')
                            .format(DateTime.parse(date));
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Date header
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 6),
                              color: const Color(0xFFF4F6F8),
                              child: Row(
                                children: [
                                  Text(
                                    displayDate,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: Color(0xFF1A5276)),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${dayRecords.length} present',
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            // Cadets for that date
                            ...dayRecords.map((r) {
                              final cadet = r['cadets'] as Map;
                              final time =
                                  DateTime.parse(r['marked_at']).toLocal();
                              final selfieUrl = r['selfie_url'] as String?;
                              return ListTile(
                                leading:
                                    selfieUrl != null && selfieUrl.isNotEmpty
                                        ? GestureDetector(
                                            onTap: () => _viewSelfie(
                                                selfieUrl, cadet['name'], time),
                                            child: CircleAvatar(
                                              backgroundImage:
                                                  NetworkImage(selfieUrl),
                                            ),
                                          )
                                        : const CircleAvatar(
                                            backgroundColor: Color(0xFF117A65),
                                            child: Icon(Icons.check,
                                                color: Colors.white, size: 18)),
                                title: Text(cadet['name'],
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w500)),
                                subtitle: Text(
                                    '${cadet['regimental_no']} • ${r['class_type']}'),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(DateFormat('hh:mm a').format(time),
                                        style: const TextStyle(
                                            fontSize: 12, color: Colors.grey)),
                                    if (selfieUrl != null &&
                                        selfieUrl.isNotEmpty)
                                      const Text('selfie',
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF117A65))),
                                  ],
                                ),
                              );
                            }),
                          ],
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

// ── Percent Report ────────────────────────────────────────────

class _PercentTab extends StatefulWidget {
  final SupabaseClient supabase;
  const _PercentTab({required this.supabase});

  @override
  State<_PercentTab> createState() => _PercentTabState();
}

class _PercentTabState extends State<_PercentTab> {
  DateTime _from = DateTime.now().subtract(const Duration(days: 29));
  DateTime _to = DateTime.now();
  List<Map<String, dynamic>> _data = [];
  bool _loading = false;
  int _totalSessions = 0;
  Map<String, String> _cadetsIdMap = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final fromStr = DateFormat('yyyy-MM-dd').format(_from);
      final toStr = DateFormat('yyyy-MM-dd').format(_to);

      final cadets = await widget.supabase
          .from('cadets')
          .select('id, name, regimental_no, rank');

      final sessions = await widget.supabase
          .from('attendance')
          .select('date, class_type')
          .gte('date', fromStr)
          .lte('date', toStr);

      final uniqueSessions = <String>{};
      for (final s in sessions) {
        uniqueSessions.add('${s['date']}_${s['class_type']}');
      }
      final totalSessions = uniqueSessions.length;

      final List<Map<String, dynamic>> result = [];
      final Map<String, String> idMap = {};

      for (final cadet in cadets) {
        idMap[cadet['regimental_no'] as String] = cadet['id'] as String;

        final att = await widget.supabase
            .from('attendance')
            .select('id')
            .eq('cadet_id', cadet['id'])
            .gte('date', fromStr)
            .lte('date', toStr);

        final present = att.length;
        final pct = totalSessions == 0 ? 0.0 : (present / totalSessions * 100);

        result.add({
          'name': cadet['name'],
          'regimental_no': cadet['regimental_no'],
          'rank': cadet['rank'] ?? '',
          'present': present,
          'total': totalSessions,
          'percentage': pct,
        });
      }

      result.sort((a, b) =>
          (b['percentage'] as double).compareTo(a['percentage'] as double));

      setState(() {
        _data = result;
        _totalSessions = totalSessions;
        _cadetsIdMap = idMap;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _pickFrom() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(2024),
      lastDate: _to,
    );
    if (picked != null) {
      setState(() => _from = picked);
      await _load();
    }
  }

  Future<void> _pickTo() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _to,
      firstDate: _from,
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _to = picked);
      await _load();
    }
  }

  Future<void> _exportCSV() async {
    if (_data.isEmpty) return;
    setState(() => _loading = true);

    try {
      final fromStr = DateFormat('dd MMM yyyy').format(_from);
      final toStr = DateFormat('dd MMM yyyy').format(_to);
      final fromDb = DateFormat('yyyy-MM-dd').format(_from);
      final toDb = DateFormat('yyyy-MM-dd').format(_to);

      // Get all sessions in range
      final sessions = await widget.supabase
          .from('attendance')
          .select('date, class_type')
          .gte('date', fromDb)
          .lte('date', toDb)
          .order('date', ascending: true);

      // Build unique session columns (date + class type)
      final Map<String, String> sessionCols = <String, String>{};
      for (final s in sessions) {
        final key = '${s['date']}_${s['class_type']}';
        if (!sessionCols.containsKey(key)) {
          final d = DateTime.parse(s['date'] as String);
          sessionCols[key] =
              '${DateFormat('dd MMM').format(d)} ${s['class_type']}';
        }
      }
      final sessionKeys = sessionCols.keys.toList();

      // Get all attendance records in range
      final allRecords = await widget.supabase
          .from('attendance')
          .select('cadet_id, date, class_type')
          .gte('date', fromDb)
          .lte('date', toDb);

      // Build presence lookup: cadetId → set of session keys
      final Map<String, Set<String>> presence = {};
      for (final r in allRecords) {
        final cid = r['cadet_id'] as String;
        final key = '${r['date']}_${r['class_type']}';
        presence.putIfAbsent(cid, () => {}).add(key);
      }

      // Header row
      final header = <dynamic>[
        'Name',
        'Regimental No',
        'Rank',
        ...sessionCols.values,
        'Present',
        'Total',
        'Percentage',
      ];

      // Data rows
      final dataRows = <List<dynamic>>[];
      for (final cadet in _data) {
        final regNo = cadet['regimental_no'] as String;
        final cid = _cadetsIdMap[regNo] ?? '';
        final presentSessions = presence[cid] ?? {};

        final marks = sessionKeys
            .map((k) => presentSessions.contains(k) ? 'P' : '-')
            .toList();

        final presentCount =
            sessionKeys.where((k) => presentSessions.contains(k)).length;
        final total = sessionKeys.length;
        final pct = total == 0
            ? '0.0%'
            : '${(presentCount / total * 100).toStringAsFixed(1)}%';

        dataRows.add([
          cadet['name'],
          regNo,
          cadet['rank'] ?? '',
          ...marks,
          presentCount,
          total,
          pct,
        ]);
      }

      final allRows = [header, ...dataRows];
      final csv = const ListToCsvConverter().convert(allRows);

      final dir = await getApplicationDocumentsDirectory();
      final filename =
          'ncc_attendance_${DateFormat('ddMMMyy').format(_from)}_to_${DateFormat('ddMMMyy').format(_to)}.csv';
      final file = File('${dir.path}/$filename');
      await file.writeAsString(csv);

      await Share.shareXFiles(
        [XFile(file.path)],
        subject: 'NCC Attendance — $fromStr to $toStr',
        text:
            '${_data.length} cadets • ${sessionKeys.length} sessions\n$fromStr to $toStr',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Export failed: ${e.toString()}'),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      setState(() => _loading = false);
    }
  }

  Color _color(double pct) {
    if (pct >= 75) return const Color(0xFF117A65);
    if (pct >= 50) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateRangeRow(
                from: _from,
                to: _to,
                onPickFrom: _pickFrom,
                onPickTo: _pickTo,
              ),
              const SizedBox(height: 10),
              _QuickRanges(onSelect: (f, t) {
                setState(() {
                  _from = f;
                  _to = t;
                });
                _load();
              }),
            ],
          ),
        ),
        if (!_loading)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '$_totalSessions sessions • ${_data.length} cadets',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                TextButton.icon(
                  onPressed: _exportCSV,
                  icon: const Icon(Icons.download_outlined, size: 16),
                  label: const Text('Export Matrix'),
                  style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF1A5276)),
                ),
              ],
            ),
          ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _data.isEmpty
                  ? const Center(
                      child: Text('No data in this range',
                          style: TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _data.length,
                      itemBuilder: (_, i) {
                        final r = _data[i];
                        final pct = (r['percentage'] as double);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withOpacity(0.04),
                                  blurRadius: 4)
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(r['name'],
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600)),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: _color(pct).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '${pct.toStringAsFixed(1)}%',
                                      style: TextStyle(
                                          color: _color(pct),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                  '${r['regimental_no']} • ${r['rank']} • ${r['present']}/${r['total']} sessions',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey)),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: pct / 100,
                                  backgroundColor: const Color(0xFFF0F0F0),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      _color(pct)),
                                  minHeight: 6,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
// ── Cadets Tab ────────────────────────────────────────────────

class _CadetsTab extends StatefulWidget {
  final SupabaseClient supabase;
  const _CadetsTab({required this.supabase});

  @override
  State<_CadetsTab> createState() => _CadetsTabState();
}

class _CadetsTabState extends State<_CadetsTab> {
  List<Map<String, dynamic>> _cadets = [];
  bool _loading = true;
  bool _importing = false;
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _filtered = [];

  @override
  void initState() {
    super.initState();
    _load();
    _searchCtrl.addListener(_filter);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cadets = await widget.supabase
        .from('cadets')
        .select()
        .order('name', ascending: true);
    setState(() {
      _cadets = List<Map<String, dynamic>>.from(cadets);
      _filtered = _cadets;
      _loading = false;
    });
  }

  void _filter() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = _cadets
          .where((c) =>
              c['name'].toString().toLowerCase().contains(q) ||
              c['regimental_no'].toString().toLowerCase().contains(q))
          .toList();
    });
  }

  String _normalizeCollegeType(String value) {
    final v = value.trim().toLowerCase();
    if (v == 'regular') return 'Regular';
    if (v == 'open') return 'Open';
    return 'Open';
  }

  Future<void> _importCSV() async {
    try {
      setState(() => _importing = true);
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (result == null || result.files.isEmpty) {
        setState(() => _importing = false);
        return;
      }
      final file = File(result.files.single.path!);
      final contents = await file.readAsString();
      final rows = const CsvToListConverter().convert(contents);
      if (rows.length < 2) {
        _showMessage('CSV is empty.', error: true);
        setState(() => _importing = false);
        return;
      }

      int added = 0;
      int updated = 0;
      int skipped = 0;

      for (int i = 1; i < rows.length; i++) {
        final row = rows[i];
        if (row.length < 2) continue;

        final name = row[0].toString().trim();
        final regNo = row[1].toString().trim();
        if (name.isEmpty || regNo.isEmpty) continue;

        final data = {
          'name': name,
          'regimental_no': regNo,
          'rank': row.length > 2 ? row[2].toString().trim() : '',
          'fathers_name': row.length > 3 ? row[3].toString().trim() : '',
          'phone': row.length > 4 ? row[4].toString().trim() : '',
          'fathers_phone': row.length > 5 ? row[5].toString().trim() : '',
          'address': row.length > 6 ? row[6].toString().trim() : '',
          'blood_group': row.length > 7 ? row[7].toString().trim() : '',
          'college_type': row.length > 8
              ? _normalizeCollegeType(row[8].toString())
              : 'Open',
        };

        try {
          final existing = await widget.supabase
              .from('cadets')
              .select('id')
              .eq('regimental_no', regNo)
              .maybeSingle();

          if (existing != null) {
            await widget.supabase
                .from('cadets')
                .update(data)
                .eq('regimental_no', regNo);
            updated++;
          } else {
            await widget.supabase.from('cadets').insert(data);
            added++;
          }
        } catch (e) {
          skipped++;
        }
      }

      await _load();
      _showMessage(
          '$added new, $updated updated${skipped > 0 ? ', $skipped failed' : ''}.');
    } catch (e) {
      _showMessage('Failed to read CSV.', error: true);
    } finally {
      setState(() => _importing = false);
    }
  }

  Future<void> _addCadet() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CadetDetailScreen(supabase: widget.supabase),
      ),
    );
    if (result == true) await _load();
  }

  Future<void> _editCadet(Map<String, dynamic> cadet) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CadetDetailScreen(supabase: widget.supabase, cadet: cadet),
      ),
    );
    if (result == true) await _load();
  }

  Future<void> _deleteCadet(String id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Cadet'),
        content: Text('Remove $name? Attendance records will also be deleted.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await widget.supabase.from('cadets').delete().eq('id', id);
      await _load();
    }
  }

  void _showMessage(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red[700] : const Color(0xFF117A65),
      duration: const Duration(seconds: 4),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            color: const Color(0xFFF4F6F8),
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _importing ? null : _importCSV,
                        icon: _importing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.upload_file_outlined, size: 18),
                        label: Text(_importing ? 'Importing...' : 'Import CSV'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1A5276),
                          side: const BorderSide(color: Color(0xFF1A5276)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A5276).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('${_cadets.length} cadets',
                          style: const TextStyle(
                              color: Color(0xFF1A5276),
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search cadets...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    'CSV: name, regimental_no, rank, fathers_name, phone, fathers_phone, address, blood_group, college_type',
                    style: TextStyle(fontSize: 10, color: Colors.grey),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _filtered.isEmpty
                    ? const Center(
                        child: Text('No cadets found',
                            style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        itemCount: _filtered.length,
                        itemBuilder: (_, i) {
                          final c = _filtered[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFF1A5276),
                              child: Text(c['name'].toString()[0],
                                  style: const TextStyle(color: Colors.white)),
                            ),
                            title: Text(c['name'],
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500)),
                            subtitle: Text(
                                '${c['regimental_no']} • ${c['rank'] ?? ''} • ${c['blood_group'] ?? ''}'),
                            onTap: () => _editCadet(c),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red),
                              onPressed: () => _deleteCadet(c['id'], c['name']),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addCadet,
        backgroundColor: const Color(0xFF1A5276),
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
    );
  }
}

// ── Events Tab ────────────────────────────────────────────────

class _EventsTab extends StatefulWidget {
  final SupabaseClient supabase;
  const _EventsTab({required this.supabase});

  @override
  State<_EventsTab> createState() => _EventsTabState();
}

class _EventsTabState extends State<_EventsTab> {
  List<Map<String, dynamic>> _events = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final events = await widget.supabase
          .from('events')
          .select()
          .order('date', ascending: false);

      final List<Map<String, dynamic>> enriched = [];
      for (final e in events) {
        final participants = await widget.supabase
            .from('event_participants')
            .select('id')
            .eq('event_id', e['id']);
        enriched.add({
          ...e,
          'participant_count': participants.length,
        });
      }

      setState(() {
        _events = enriched;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _deleteEvent(String id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Event'),
        content: Text(
            'Delete "$name"? All participant records will also be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await widget.supabase.from('events').delete().eq('id', id);
      await _load();
    }
  }

  Color _eventColor(String type) {
    switch (type) {
      case 'Drill':
        return const Color(0xFF1A5276);
      case 'Camp':
        return const Color(0xFF117A65);
      case 'Volunteers':
        return const Color(0xFF7D3C98);
      case 'Lecture':
        return Colors.orange;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_events.isEmpty) {
      return const Center(
          child: Text('No events recorded yet',
              style: TextStyle(color: Colors.grey)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _events.length,
        itemBuilder: (_, i) {
          final e = _events[i];
          final color = _eventColor(e['event_type']);
          final date =
              DateFormat('dd MMM yyyy').format(DateTime.parse(e['date']));
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4)
              ],
            ),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.event, color: color, size: 24),
              ),
              title: Text(e['name'],
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${e['event_type']} • $date • ${e['participant_count']} participants'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => _deleteEvent(e['id'], e['name']),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      _EventDetailScreen(supabase: widget.supabase, event: e),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Event Detail ──────────────────────────────────────────────

class _EventDetailScreen extends StatefulWidget {
  final SupabaseClient supabase;
  final Map<String, dynamic> event;
  const _EventDetailScreen({required this.supabase, required this.event});

  @override
  State<_EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<_EventDetailScreen> {
  List<Map<String, dynamic>> _participants = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await widget.supabase
        .from('event_participants')
        .select('*, cadets(name, regimental_no, rank)')
        .eq('event_id', widget.event['id']);
    setState(() {
      _participants = List<Map<String, dynamic>>.from(data);
      _loading = false;
    });
  }

  Future<void> _exportCSV() async {
    if (_participants.isEmpty) return;
    final rows = [
      ['Name', 'Regimental No', 'Rank'],
      ..._participants.map((p) {
        final c = p['cadets'] as Map;
        return [c['name'], c['regimental_no'], c['rank'] ?? ''];
      }),
    ];
    final csv = const ListToCsvConverter().convert(rows);
    final dir = await getApplicationDocumentsDirectory();
    final file = File(
        '${dir.path}/event_${widget.event['name'].toString().replaceAll(' ', '_')}.csv');
    await file.writeAsString(csv);
    await Share.shareXFiles([XFile(file.path)],
        subject: 'Event: ${widget.event['name']}');
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final date = DateFormat('dd MMM yyyy').format(DateTime.parse(e['date']));
    return Scaffold(
      appBar: AppBar(
        title: Text(e['name']),
        actions: [
          IconButton(
            onPressed: _exportCSV,
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Export CSV',
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7D3C98).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(e['event_type'],
                          style: const TextStyle(
                              color: Color(0xFF7D3C98),
                              fontWeight: FontWeight.w600,
                              fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    Text(date,
                        style:
                            const TextStyle(color: Colors.grey, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 8),
                Text('${_participants.length} participants',
                    style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1A5276))),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _participants.isEmpty
                    ? const Center(
                        child: Text('No participants',
                            style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        itemCount: _participants.length,
                        itemBuilder: (_, i) {
                          final p = _participants[i];
                          final c = p['cadets'] as Map;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFF7D3C98),
                              child: Text(c['name'].toString()[0],
                                  style: const TextStyle(color: Colors.white)),
                            ),
                            title: Text(c['name'],
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500)),
                            subtitle: Text(
                                '${c['regimental_no']} • ${c['rank'] ?? ''}'),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

// ── Leave Reports Tab ─────────────────────────────────────────

class _LeaveTab extends StatefulWidget {
  final SupabaseClient supabase;
  final String adminName;
  const _LeaveTab(
      {required this.supabase, required this.adminName});

  @override
  State<_LeaveTab> createState() => _LeaveTabState();
}

class _LeaveTabState extends State<_LeaveTab> {
  List<Map<String, dynamic>> _reports = [];
  bool _loading = true;
  String _filter = 'pending';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await widget.supabase
          .from('leave_reports')
          .select('*, cadets(name, regimental_no, rank)')
          .eq('status', _filter)
          .order('created_at', ascending: false);
      setState(() {
        _reports = List<Map<String, dynamic>>.from(data);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _respond(String id, String status) async {
    await widget.supabase.from('leave_reports').update({
      'status': status,
      'reviewed_by': widget.adminName,
      'reviewed_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
    await _load();
  }

  void _viewProof(String url, String name) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: Color(0xFF7D3C98),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Text(
                'Proof — $name',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600),
              ),
            ),
            Image.network(url,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, prog) =>
                    prog == null
                        ? child
                        : const Padding(
                            padding: EdgeInsets.all(40),
                            child:
                                CircularProgressIndicator())),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return const Color(0xFF117A65);
      case 'rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Filter chips
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 10),
          child: Row(
            children: ['pending', 'approved', 'rejected']
                .map((f) {
              final selected = _filter == f;
              return GestureDetector(
                onTap: () {
                  setState(() => _filter = f);
                  _load();
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF7D3C98)
                        : const Color(0xFFF0F0F0),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    f[0].toUpperCase() + f.substring(1),
                    style: TextStyle(
                      color: selected
                          ? Colors.white
                          : Colors.black87,
                      fontSize: 13,
                      fontWeight: selected
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _reports.isEmpty
                  ? Center(
                      child: Text(
                          'No ${_filter} leave requests',
                          style: const TextStyle(
                              color: Colors.grey)))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _reports.length,
                        itemBuilder: (_, i) {
                          final r = _reports[i];
                          final cadet =
                              r['cadets'] as Map;
                          final status =
                              r['status'] as String;
                          final isPending =
                              status == 'pending';
                          final date = DateFormat(
                                  'dd MMM yyyy')
                              .format(
                                  DateTime.parse(r['date']));
                          final proofUrl =
                              r['proof_url'] as String?;

                          return Container(
                            margin: const EdgeInsets.only(
                                bottom: 14),
                            padding:
                                const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(12),
                              border: Border.all(
                                color: isPending
                                    ? Colors.orange
                                        .withOpacity(0.4)
                                    : Colors.transparent,
                              ),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.black
                                        .withOpacity(0.04),
                                    blurRadius: 4)
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        cadet['name'],
                                        style: const TextStyle(
                                            fontWeight:
                                                FontWeight
                                                    .w600,
                                            fontSize: 15),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets
                                          .symmetric(
                                          horizontal: 10,
                                          vertical: 4),
                                      decoration:
                                          BoxDecoration(
                                        color:
                                            _statusColor(
                                                    status)
                                                .withOpacity(
                                                    0.1),
                                        borderRadius:
                                            BorderRadius
                                                .circular(20),
                                      ),
                                      child: Text(
                                        status.toUpperCase(),
                                        style: TextStyle(
                                            color:
                                                _statusColor(
                                                    status),
                                            fontSize: 11,
                                            fontWeight:
                                                FontWeight
                                                    .w600),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${cadet['regimental_no']} • ${r['class_type']} • $date',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding:
                                      const EdgeInsets.all(
                                          10),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                        0xFFF4F6F8),
                                    borderRadius:
                                        BorderRadius.circular(
                                            8),
                                  ),
                                  child: Text(
                                    r['reason'],
                                    style: const TextStyle(
                                        fontSize: 13),
                                  ),
                                ),
                                if (proofUrl != null &&
                                    proofUrl.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: () =>
                                        _viewProof(proofUrl,
                                            cadet['name']),
                                    icon: const Icon(
                                        Icons
                                            .image_outlined,
                                        size: 16),
                                    label: const Text(
                                        'View Proof'),
                                    style:
                                        TextButton.styleFrom(
                                      foregroundColor:
                                          const Color(
                                              0xFF7D3C98),
                                      padding:
                                          EdgeInsets.zero,
                                    ),
                                  ),
                                ],
                                if (!isPending &&
                                    r['reviewed_by'] !=
                                        null)
                                  Text(
                                    'Reviewed by: ${r['reviewed_by']}',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey),
                                  ),
                                if (isPending) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () =>
                                              _respond(
                                                  r['id'],
                                                  'rejected'),
                                          style: OutlinedButton
                                              .styleFrom(
                                            foregroundColor:
                                                Colors.red,
                                            side:
                                                const BorderSide(
                                                    color: Colors
                                                        .red),
                                          ),
                                          child: const Text(
                                              'Reject'),
                                        ),
                                      ),
                                      const SizedBox(
                                          width: 10),
                                      Expanded(
                                        child: ElevatedButton(
                                          onPressed: () =>
                                              _respond(
                                                  r['id'],
                                                  'approved'),
                                          style: ElevatedButton
                                              .styleFrom(
                                            backgroundColor:
                                                const Color(
                                                    0xFF117A65),
                                          ),
                                          child: const Text(
                                              'Approve'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ],
    );
  }
}
// ── Approvals Tab ─────────────────────────────────────────────
class _ApprovalsTab extends StatefulWidget {
  final SupabaseClient supabase;
  final String adminName;
  const _ApprovalsTab(
      {required this.supabase, required this.adminName});

  @override
  State<_ApprovalsTab> createState() =>
      _ApprovalsTabState();
}

class _ApprovalsTabState extends State<_ApprovalsTab> {
  List<Map<String, dynamic>> _requests = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // Load unit panel requests
      final unitRequests = await widget.supabase
          .from('unit_panel_requests')
          .select()
          .order('created_at', ascending: false);

      // Tag each with type
      final tagged = unitRequests.map((r) => {
            ...r,
            'type': 'unit_panel',
          }).toList();

      setState(() {
        _requests =
            List<Map<String, dynamic>>.from(tagged);
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _respond(String id, String status) async {
    await widget.supabase
        .from('unit_panel_requests')
        .update({
      'status': status,
      'reviewed_at': DateTime.now().toIso8601String(),
      'reviewed_by': widget.adminName,
    }).eq('id', id);
    await _load();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return const Color(0xFF117A65);
      case 'rejected':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final pending =
        _requests.where((r) => r['status'] == 'pending').toList();
    final others =
        _requests.where((r) => r['status'] != 'pending').toList();
    final sorted = [...pending, ...others];

    if (sorted.isEmpty) {
      return const Center(
          child: Text('No approval requests',
              style: TextStyle(color: Colors.grey)));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: sorted.length,
        itemBuilder: (_, i) {
          final r = sorted[i];
          final status = r['status'] as String;
          final isPending = status == 'pending';
          final time =
              DateTime.parse(r['created_at']).toLocal();
          final date = r['request_date'] as String;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isPending
                    ? Colors.orange.withOpacity(0.4)
                    : Colors.transparent,
              ),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 4)
              ],
            ),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            r['device_name'] ??
                                'Unknown Device',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            padding:
                                const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A5276)
                                  .withOpacity(0.1),
                              borderRadius:
                                  BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Unit Panel Request',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF1A5276),
                                  fontWeight:
                                      FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _statusColor(status)
                            .withOpacity(0.1),
                        borderRadius:
                            BorderRadius.circular(20),
                      ),
                      child: Text(
                        status.toUpperCase(),
                        style: TextStyle(
                            color: _statusColor(status),
                            fontSize: 11,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'For date: $date',
                  style: const TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500),
                ),
                Text(
                  'Requested: ${DateFormat('dd MMM yyyy hh:mm a').format(time)}',
                  style: const TextStyle(
                      fontSize: 12, color: Colors.grey),
                ),
                if (!isPending &&
                    r['reviewed_by'] != null)
                  Text(
                    'Reviewed by: ${r['reviewed_by']}',
                    style: const TextStyle(
                        fontSize: 12, color: Colors.grey),
                  ),
                if (isPending) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              _respond(r['id'], 'rejected'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            side: const BorderSide(
                                color: Colors.red),
                          ),
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () =>
                              _respond(r['id'], 'approved'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  const Color(0xFF117A65)),
                          child: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}