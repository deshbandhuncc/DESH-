import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:camera/camera.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';
import 'settings_screen.dart';

class ClassAttendanceScreen extends StatefulWidget {
  final String classType;
  const ClassAttendanceScreen({super.key, required this.classType});

  @override
  State<ClassAttendanceScreen> createState() =>
      _ClassAttendanceScreenState();
}

class _CadetRecord {
  bool isPresent;
  DateTime? markedAt;
  String? selfiePath;
  String? selfieUrl;

  _CadetRecord({
    this.isPresent = false,
    this.markedAt,
    this.selfiePath,
    this.selfieUrl,
  });
}

class _ClassAttendanceScreenState
    extends State<ClassAttendanceScreen> {
  final _supabase = Supabase.instance.client;
  final TextEditingController _searchController =
      TextEditingController();

  DateTime _selectedDate = DateTime.now();
  List<Map<String, dynamic>> _allCadets = [];
  List<Map<String, dynamic>> _filteredCadets = [];
  Map<String, _CadetRecord> _records = {};
  bool _loading = true;
  bool _saving = false;
  bool _selfieMode = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
    _searchController.addListener(_filterCadets);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      final selfieEnabled = await SettingsScreen.isSelfieEnabled();
      final dateStr =
          DateFormat('yyyy-MM-dd').format(_selectedDate);

      final cadets = await _supabase
          .from('cadets')
          .select()
          .order('name', ascending: true);

      final existing = await _supabase
          .from('attendance')
          .select()
          .eq('date', dateStr)
          .eq('class_type', widget.classType);

      final Map<String, _CadetRecord> records = {};
      for (final c in cadets) {
        records[c['id']] = _CadetRecord();
      }
      for (final row in existing) {
        final cid = row['cadet_id'] as String;
        records[cid] = _CadetRecord(
          isPresent: true,
          markedAt: DateTime.parse(row['marked_at']),
          selfieUrl: row['selfie_url'],
        );
      }

      setState(() {
        _allCadets = List<Map<String, dynamic>>.from(cadets);
        _filteredCadets = List<Map<String, dynamic>>.from(cadets);
        _records = records;
        _selfieMode = selfieEnabled;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _showMessage('Failed to load. Check connection.', error: true);
    }
  }

  void _filterCadets() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredCadets = _allCadets.where((c) {
        return c['name'].toString().toLowerCase().contains(query) ||
            c['regimental_no']
                .toString()
                .toLowerCase()
                .contains(query);
      }).toList();
    });
  }

  Future<void> _togglePresent(
      String cadetId, String cadetName) async {
    final record = _records[cadetId]!;
    if (record.isPresent) {
      setState(() {
        record.isPresent = false;
        record.markedAt = null;
        record.selfiePath = null;
        record.selfieUrl = null;
      });
      return;
    }

    String? selfiePath;
    if (_selfieMode) {
      selfiePath = await _openCamera(cadetName);
      if (selfiePath == null) return;
    }

    setState(() {
      record.isPresent = true;
      record.markedAt = DateTime.now();
      record.selfiePath = selfiePath;
    });
  }

  Future<String?> _openCamera(String cadetName) async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      _showMessage('No camera found.', error: true);
      return null;
    }
    final frontCams = cameras
        .where((c) => c.lensDirection == CameraLensDirection.front)
        .toList();
    final cam =
        frontCams.isNotEmpty ? frontCams.first : cameras.first;
    if (!mounted) return null;
    return await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            _SelfieScreen(camera: cam, cadetName: cadetName),
      ),
    );
  }

  Future<String?> _uploadSelfie(
      String localPath, String cadetId) async {
    try {
      final file = File(localPath);
      if (!await file.exists()) return null;
      final filename =
          'selfie_${cadetId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _supabase.storage.from('selfies').upload(
            filename,
            file,
            fileOptions: const FileOptions(
                contentType: 'image/jpeg', upsert: true),
          );
      return _supabase.storage
          .from('selfies')
          .getPublicUrl(filename);
    } catch (e) {
      return null;
    }
  }

  Future<void> _saveAttendance() async {
    setState(() => _saving = true);
    try {
      final dateStr =
          DateFormat('yyyy-MM-dd').format(_selectedDate);
      await _supabase
          .from('attendance')
          .delete()
          .eq('date', dateStr)
          .eq('class_type', widget.classType);

      final List<Map<String, dynamic>> toInsert = [];
      for (final cadet in _allCadets) {
        final cid = cadet['id'] as String;
        final record = _records[cid];
        if (record == null || !record.isPresent) continue;

        String? selfieUrl = record.selfieUrl;
        if (record.selfiePath != null && selfieUrl == null) {
          selfieUrl = await _uploadSelfie(record.selfiePath!, cid);
        }

        toInsert.add({
          'cadet_id': cid,
          'date': dateStr,
          'class_type': widget.classType,
          'marked_at':
              (record.markedAt ?? DateTime.now()).toIso8601String(),
          'selfie_url': selfieUrl,
        });
      }

      if (toInsert.isNotEmpty) {
        await _supabase.from('attendance').insert(toInsert);
      }

      final count =
          _records.values.where((r) => r.isPresent).length;
      _showMessage(
          'Saved — $count present out of ${_allCadets.length}');
    } catch (e) {
      _showMessage('Failed to save.', error: true);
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
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
      await _loadAll();
    }
  }

  int get _presentCount =>
      _records.values.where((r) => r.isPresent).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.classType),
        actions: [
          if (_selfieMode)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: Text('CAM ON',
                    style: TextStyle(
                        fontSize: 11, color: Colors.yellowAccent)),
              ),
            ),
          TextButton.icon(
            onPressed: _saving ? null : _saveAttendance,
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.calendar_today,
                              size: 18, color: Color(0xFF1A5276)),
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
                                color: const Color(0xFFEAF2FF),
                                borderRadius:
                                    BorderRadius.circular(8),
                              ),
                              child: Text(
                                DateFormat('dd MMM yyyy')
                                    .format(_selectedDate),
                                style: const TextStyle(
                                  color: Color(0xFF1A5276),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search by name or reg. no...',
                          prefixIcon: const Icon(Icons.search),
                          filled: true,
                          fillColor: const Color(0xFFF4F6F8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding:
                              const EdgeInsets.symmetric(
                                  vertical: 10),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  child: Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${_filteredCadets.length} cadets',
                          style:
                              const TextStyle(color: Colors.grey)),
                      Text('$_presentCount present',
                          style: const TextStyle(
                              color: Color(0xFF117A65),
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _filteredCadets.length,
                    itemBuilder: (context, index) {
                      final cadet = _filteredCadets[index];
                      final cid = cadet['id'] as String;
                      final record = _records[cid];
                      final isPresent = record?.isPresent ?? false;
                      final markedAt = record?.markedAt;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isPresent
                              ? const Color(0xFF117A65)
                              : const Color(0xFFEEEEEE),
                          child: Text(
                            cadet['name'].toString()[0],
                            style: TextStyle(
                              color: isPresent
                                  ? Colors.white
                                  : Colors.grey[600],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(cadet['name'],
                            style: const TextStyle(
                                fontWeight: FontWeight.w500)),
                        subtitle: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text('${cadet['regimental_no']} • ${cadet['rank'] ?? ''}'),
                            if (isPresent && markedAt != null)
                              Text(
                                'Marked at ${DateFormat('hh:mm:ss a').format(markedAt)}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xFF117A65)),
                              ),
                          ],
                        ),
                        trailing: GestureDetector(
                          onTap: () => _togglePresent(
                              cid, cadet['name']),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: isPresent
                                  ? const Color(0xFF117A65)
                                  : const Color(0xFFFFEEEE),
                              borderRadius:
                                  BorderRadius.circular(20),
                            ),
                            child: Text(
                              isPresent ? 'Present' : 'Absent',
                              style: TextStyle(
                                color: isPresent
                                    ? Colors.white
                                    : Colors.red[400],
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        onTap: () =>
                            _togglePresent(cid, cadet['name']),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _SelfieScreen extends StatefulWidget {
  final CameraDescription camera;
  final String cadetName;
  const _SelfieScreen(
      {required this.camera, required this.cadetName});

  @override
  State<_SelfieScreen> createState() => _SelfieScreenState();
}

class _SelfieScreenState extends State<_SelfieScreen> {
  late CameraController _controller;
  late Future<void> _initFuture;
  bool _taking = false;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(
        widget.camera, ResolutionPreset.medium,
        enableAudio: false);
    _initFuture = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _takeSelfie() async {
    if (_taking) return;
    setState(() => _taking = true);
    try {
      await _initFuture;
      final dir = await getApplicationDocumentsDirectory();
      final selfieDir = Directory(p.join(dir.path, 'selfies'));
      if (!await selfieDir.exists()) {
        await selfieDir.create(recursive: true);
      }
      final filename =
          'selfie_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final savePath = p.join(selfieDir.path, filename);
      final file = await _controller.takePicture();
      await file.saveTo(savePath);
      if (mounted) Navigator.pop(context, savePath);
    } catch (e) {
      setState(() => _taking = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Failed to take photo. Try again.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
                child: CircularProgressIndicator(
                    color: Colors.white));
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              CameraPreview(_controller),
              Positioned(
                top: 48,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    const Text('Cadet Selfie',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(widget.cadetName,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 14)),
                  ],
                ),
              ),
              Positioned(
                bottom: 48,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceEvenly,
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context, null),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius:
                              BorderRadius.circular(50),
                        ),
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 28),
                      ),
                    ),
                    GestureDetector(
                      onTap: _taking ? null : _takeSelfie,
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: _taking
                              ? Colors.grey
                              : Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.white38, width: 4),
                        ),
                        child: _taking
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child:
                                    CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.grey))
                            : const Icon(Icons.camera_alt,
                                color: Colors.black, size: 32),
                      ),
                    ),
                    const SizedBox(width: 56),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
