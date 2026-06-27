import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:csv/csv.dart';
import 'dart:io';

class EventScreen extends StatefulWidget {
  final String eventType;
  const EventScreen({super.key, required this.eventType});

  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  final _supabase = Supabase.instance.client;
  final _nameCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _participants = [];
  List<Map<String, dynamic>> _filtered = [];
  List<Map<String, dynamic>> _allCadets = [];
  bool _saving = false;
  String _eventName = '';

  @override
  void initState() {
    super.initState();
    _loadAllCadets();
    _searchCtrl.addListener(_filter);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllCadets() async {
    final cadets = await _supabase
        .from('cadets')
        .select()
        .order('name', ascending: true);
    setState(() {
      _allCadets = List<Map<String, dynamic>>.from(cadets);
    });
  }

  void _filter() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = _participants
          .where((c) =>
              c['name'].toString().toLowerCase().contains(q) ||
              c['regimental_no']
                  .toString()
                  .toLowerCase()
                  .contains(q))
          .toList();
    });
  }

  void _syncFiltered() {
    final q = _searchCtrl.text.toLowerCase();
    if (q.isEmpty) {
      _filtered = List.from(_participants);
    } else {
      _filtered = _participants
          .where((c) =>
              c['name'].toString().toLowerCase().contains(q) ||
              c['regimental_no']
                  .toString()
                  .toLowerCase()
                  .contains(q))
          .toList();
    }
  }

  // Pick cadets manually from full list
  Future<void> _pickCadets() async {
    final alreadyIds =
        _participants.map((p) => p['id'] as String).toSet();

    final selected = await showModalBottomSheet<List<Map<String, dynamic>>>(
  context: context,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
  ),
  builder: (_) => _CadetPickerSheet(
    allCadets: _allCadets,
    alreadySelected: alreadyIds,
  ),
);
    if (selected != null && selected.isNotEmpty) {
      setState(() {
        for (final c in selected) {
          if (!alreadyIds.contains(c['id'])) {
            _participants.add(c);
          }
        }
        _syncFiltered();
      });
      _showMessage('${selected.length} cadet(s) added.');
    }
  }

  Future<void> _importCSV() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (result == null || result.files.isEmpty) return;

      final file = File(result.files.single.path!);
      final contents = await file.readAsString();
      final rows = const CsvToListConverter().convert(contents);
      if (rows.length < 2) {
        _showMessage('CSV is empty.', error: true);
        return;
      }

      int found = 0;
      int notFound = 0;
      final alreadyIds =
          _participants.map((p) => p['id'] as String).toSet();

      for (int i = 1; i < rows.length; i++) {
        final row = rows[i];
        if (row.isEmpty) continue;
        final regNo = row[0].toString().trim();
        if (regNo.isEmpty) continue;

        final cadet = await _supabase
            .from('cadets')
            .select()
            .eq('regimental_no', regNo)
            .maybeSingle();

        if (cadet != null &&
            !alreadyIds.contains(cadet['id'] as String)) {
          _participants.add(cadet);
          alreadyIds.add(cadet['id'] as String);
          found++;
        } else if (cadet == null) {
          notFound++;
        }
      }

      setState(() => _syncFiltered());
      _showMessage(
          '$found cadets loaded from CSV${notFound > 0 ? ', $notFound regimental numbers not found' : ''}.');
    } catch (e) {
      _showMessage('Failed to read CSV.', error: true);
    }
  }

  void _removeParticipant(String id) {
    setState(() {
      _participants.removeWhere((p) => p['id'] == id);
      _syncFiltered();
    });
  }

  Future<void> _saveEvent() async {
    if (_eventName.isEmpty) {
      _showMessage('Please enter an event name.', error: true);
      return;
    }
    if (_participants.isEmpty) {
      _showMessage('No participants added.', error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final dateStr =
          DateFormat('yyyy-MM-dd').format(_selectedDate);

      final event = await _supabase
          .from('events')
          .insert({
            'name': _eventName,
            'event_type': widget.eventType,
            'date': dateStr,
          })
          .select()
          .single();

      final eventId = event['id'] as String;

      final participants = _participants
          .map((c) => {
                'event_id': eventId,
                'cadet_id': c['id'],
              })
          .toList();

      await _supabase
          .from('event_participants')
          .insert(participants);

      _showMessage(
          'Event saved — ${_participants.length} participants.');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _showMessage('Failed to save event.', error: true);
    } finally {
      setState(() => _saving = false);
    }
  }

  void _showMessage(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor:
          error ? Colors.red[700] : const Color(0xFF117A65),
    ));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate:
          DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.eventType),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _saveEvent,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save, color: Colors.white),
            label: Text(_saving ? 'Saving...' : 'Save',
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _nameCtrl,
                  onChanged: (v) =>
                      setState(() => _eventName = v),
                  decoration: InputDecoration(
                    labelText: 'Event name',
                    filled: true,
                    fillColor: const Color(0xFFF4F6F8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.calendar_today,
                        size: 18, color: Color(0xFF7D3C98)),
                    const SizedBox(width: 8),
                    const Text('Date:',
                        style: TextStyle(
                            fontWeight: FontWeight.w500)),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _pickDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7D3C98)
                              .withOpacity(0.1),
                          borderRadius:
                              BorderRadius.circular(8),
                        ),
                        child: Text(
                          DateFormat('dd MMM yyyy')
                              .format(_selectedDate),
                          style: const TextStyle(
                            color: Color(0xFF7D3C98),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickCadets,
                        icon: const Icon(
                            Icons.person_search_outlined,
                            size: 18),
                        label: const Text('Add from List'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              const Color(0xFF7D3C98),
                          side: const BorderSide(
                              color: Color(0xFF7D3C98)),
                          padding: const EdgeInsets.symmetric(
                              vertical: 10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _importCSV,
                        icon: const Icon(
                            Icons.upload_file_outlined,
                            size: 18),
                        label: const Text('Import CSV'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              const Color(0xFF1A5276),
                          side: const BorderSide(
                              color: Color(0xFF1A5276)),
                          padding: const EdgeInsets.symmetric(
                              vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'CSV format: regimental_no (one per row, first row = header)',
                  style: TextStyle(
                      fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),

          // Participant count + search
          if (_participants.isNotEmpty)
            Container(
              color: const Color(0xFFF4F6F8),
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF7D3C98)
                          .withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_participants.length} participants',
                      style: const TextStyle(
                          color: Color(0xFF7D3C98),
                          fontWeight: FontWeight.w600,
                          fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search...',
                        prefixIcon: const Icon(Icons.search,
                            size: 18),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(
                                vertical: 8),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Participant list
          Expanded(
            child: _participants.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.group_add_outlined,
                            size: 56,
                            color: Colors.grey[300]),
                        const SizedBox(height: 12),
                        const Text(
                          'No participants yet',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 15),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tap "Add from List" to pick cadets\nor import a CSV file',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 12),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: _filtered.length,
                    itemBuilder: (_, i) {
                      final c = _filtered[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              const Color(0xFF7D3C98),
                          child: Text(
                            c['name'].toString()[0],
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(c['name'],
                            style: const TextStyle(
                                fontWeight: FontWeight.w500)),
                        subtitle: Text(
                            '${c['regimental_no']} • ${c['rank'] ?? ''}'
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                              Icons.remove_circle_outline,
                              color: Colors.red),
                          onPressed: () =>
                              _removeParticipant(c['id']),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Cadet Picker Bottom Sheet ─────────────────────────────────

class _CadetPickerSheet extends StatefulWidget {
  final List<Map<String, dynamic>> allCadets;
  final Set<String> alreadySelected;

  const _CadetPickerSheet({
    required this.allCadets,
    required this.alreadySelected,
  });

  @override
  State<_CadetPickerSheet> createState() =>
      _CadetPickerSheetState();
}

class _CadetPickerSheetState extends State<_CadetPickerSheet> {
  final _searchCtrl = TextEditingController();
  late List<Map<String, dynamic>> _filtered;
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _filtered = widget.allCadets
        .where((c) =>
            !widget.alreadySelected.contains(c['id'] as String))
        .toList();
    _searchCtrl.addListener(_filter);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _filter() {
    final q = _searchCtrl.text.toLowerCase();
    setState(() {
      _filtered = widget.allCadets
          .where((c) =>
              !widget.alreadySelected
                  .contains(c['id'] as String) &&
              (c['name']
                      .toString()
                      .toLowerCase()
                      .contains(q) ||
                  c['regimental_no']
                      .toString()
                      .toLowerCase()
                      .contains(q) ||
                  c['rank']
                      .toString()
                      .toLowerCase()
                      .contains(q)))
          .toList();
    });
  }

  void _toggle(String id) {
    setState(() {
      if (_selected.contains(id)) {
        _selected.remove(id);
      } else {
        _selected.add(id);
      }
    });
  }

  void _selectAll() {
    setState(() {
      for (final c in _filtered) {
        _selected.add(c['id'] as String);
      }
    });
  }

  void _clearAll() {
    setState(() => _selected.clear());
  }

  void _confirm() {
    final picked = widget.allCadets
        .where((c) => _selected.contains(c['id'] as String))
        .toList();
    Navigator.pop(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, scrollCtrl) {
        return Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Header
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select Cadets',
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${_selected.length} selected',
                    style: const TextStyle(
                        color: Color(0xFF7D3C98),
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Search
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText:
                      'Search by name, reg. no or rank...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: const Color(0xFFF4F6F8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Select all / clear
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  TextButton(
                    onPressed: _selectAll,
                    child: const Text('Select all'),
                  ),
                  TextButton(
                    onPressed: _clearAll,
                    child: const Text('Clear',
                        style: TextStyle(color: Colors.grey)),
                  ),
                  const Spacer(),
                  Text('${_filtered.length} cadets',
                      style: const TextStyle(
                          color: Colors.grey, fontSize: 12)),
                ],
              ),
            ),

            const Divider(height: 1),

            // List
            Expanded(
              child: _filtered.isEmpty
                  ? const Center(
                      child: Text('No cadets found',
                          style:
                              TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      controller: scrollCtrl,
                      itemCount: _filtered.length,
                      itemBuilder: (_, i) {
                        final c = _filtered[i];
                        final id = c['id'] as String;
                        final isSelected =
                            _selected.contains(id);
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isSelected
                                ? const Color(0xFF7D3C98)
                                : const Color(0xFFEEEEEE),
                            child: Text(
                              c['name'].toString()[0],
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.grey[600],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(c['name'],
                              style: const TextStyle(
                                  fontWeight:
                                      FontWeight.w500)),
                          subtitle: Text(
                              '${c['regimental_no']} • ${c['rank'] ?? ''}'
                          ),
                          trailing: Checkbox(
                            value: isSelected,
                            activeColor:
                                const Color(0xFF7D3C98),
                            onChanged: (_) => _toggle(id),
                          ),
                          onTap: () => _toggle(id),
                        );
                      },
                    ),
            ),

            // Confirm button
            Padding(
              padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  12 +
                      MediaQuery.of(context)
                          .viewInsets
                          .bottom),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed:
                      _selected.isEmpty ? null : _confirm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(0xFF7D3C98),
                    padding: const EdgeInsets.symmetric(
                        vertical: 14),
                  ),
                  child: Text(
                    _selected.isEmpty
                        ? 'Select cadets to add'
                        : 'Add ${_selected.length} cadet(s)',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}