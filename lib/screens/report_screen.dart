import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _supabase = Supabase.instance.client;
  final _regNoCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  Map<String, dynamic>? _cadet;
  DateTime? _selectedDate;
  String _selectedClass = 'Parade';
  File? _proofImage;
  bool _searching = false;
  bool _submitting = false;
  String? _searchError;
  bool _submitted = false;

  final List<String> _classTypes = [
    'Parade',
    'Practice',
    'PT',
    'Camp',
    'Lecture',
  ];

  Future<void> _searchCadet() async {
    final regNo = _regNoCtrl.text.trim();
    if (regNo.isEmpty) {
      setState(
          () => _searchError = 'Enter your regimental number.');
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
      _cadet = null;
    });

    try {
      final result = await _supabase
          .from('cadets')
          .select()
          .eq('regimental_no', regNo)
          .maybeSingle();

      if (result == null) {
        setState(() {
          _searchError =
              'Regimental number not found. Contact your admin.';
          _searching = false;
        });
      } else {
        setState(() {
          _cadet = result;
          _searching = false;
        });
      }
    } catch (e) {
      setState(() {
        _searchError = 'Error. Check internet connection.';
        _searching = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
      helpText: 'Select absence date',
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () async {
                Navigator.pop(context);
                final img = await picker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 70,
                );
                if (img != null) {
                  setState(
                      () => _proofImage = File(img.path));
                }
              },
            ),
            ListTile(
              leading:
                  const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () async {
                Navigator.pop(context);
                final img = await picker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 70,
                );
                if (img != null) {
                  setState(
                      () => _proofImage = File(img.path));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_cadet == null) {
      _showMessage('Search your regimental number first.',
          error: true);
      return;
    }
    if (_selectedDate == null) {
      _showMessage('Select the date of absence.',
          error: true);
      return;
    }
    if (_reasonCtrl.text.trim().isEmpty) {
      _showMessage('Write your reason for absence.',
          error: true);
      return;
    }
    if (_proofImage == null) {
      _showMessage('Upload a proof photo.', error: true);
      return;
    }

    setState(() => _submitting = true);

    try {
      // Step 1 — Upload proof image
      String? proofUrl;
      try {
        final filename =
            'proof_${_cadet!['regimental_no']}_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await _supabase.storage.from('proofs').upload(
              filename,
              _proofImage!,
              fileOptions: const FileOptions(
                  contentType: 'image/jpeg', upsert: true),
            );
        proofUrl = _supabase.storage
            .from('proofs')
            .getPublicUrl(filename);
      } catch (e) {
        _showMessage('Photo upload failed: ${e.toString()}',
            error: true);
        setState(() => _submitting = false);
        return;
      }

      // Step 2 — Insert leave report
      try {
        await _supabase.from('leave_reports').insert({
          'cadet_id': _cadet!['id'],
          'date': DateFormat('yyyy-MM-dd')
              .format(_selectedDate!),
          'class_type': _selectedClass,
          'reason': _reasonCtrl.text.trim(),
          'proof_url': proofUrl,
          'status': 'pending',
        });
      } catch (e) {
        _showMessage('Save failed: ${e.toString()}',
            error: true);
        setState(() => _submitting = false);
        return;
      }

      setState(() {
        _submitted = true;
        _submitting = false;
      });
    } catch (e) {
      _showMessage('Unexpected error: ${e.toString()}',
          error: true);
      setState(() => _submitting = false);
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

  void _reset() {
    setState(() {
      _cadet = null;
      _selectedDate = null;
      _proofImage = null;
      _reasonCtrl.clear();
      _regNoCtrl.clear();
      _submitted = false;
      _searchError = null;
    });
  }

  @override
  void dispose() {
    _regNoCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(title: const Text('Report Absence')),
      body: _submitted
          ? _buildSuccess()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  // Step 1 — Identify
                  _StepCard(
                    step: '1',
                    title: 'Identify Yourself',
                    child: Column(
                      children: [
                        TextField(
                          controller: _regNoCtrl,
                          textCapitalization:
                              TextCapitalization.characters,
                          decoration: InputDecoration(
                            labelText: 'Regimental Number',
                            hintText: '',
                            filled: true,
                            fillColor:
                                const Color(0xFFF4F6F8),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: IconButton(
                              icon: _searching
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child:
                                          CircularProgressIndicator(
                                              strokeWidth: 2))
                                  : const Icon(
                                      Icons.search),
                              onPressed: _searching
                                  ? null
                                  : _searchCadet,
                            ),
                          ),
                          onSubmitted: (_) => _searchCadet(),
                        ),
                        if (_searchError != null) ...[
                          const SizedBox(height: 8),
                          Text(_searchError!,
                              style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 13)),
                        ],
                        if (_cadet != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E9),
                              borderRadius:
                                  BorderRadius.circular(10),
                              border: Border.all(
                                  color: const Color(
                                      0xFF117A65)
                                      .withOpacity(0.4)),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                    Icons.check_circle,
                                    color: Color(0xFF117A65),
                                    size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text(
                                        _cadet!['name'],
                                        style: const TextStyle(
                                            fontWeight:
                                                FontWeight
                                                    .w600),
                                      ),
                                      Text(
                                        '${_cadet!['regimental_no']} • ${_cadet!['rank'] ?? ''}',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color:
                                                Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (_cadet != null) ...[
                    const SizedBox(height: 16),

                    // Step 2 — Select date and class
                    _StepCard(
                      step: '2',
                      title: 'Absence Details',
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          // Date picker
                          GestureDetector(
                            onTap: _pickDate,
                            child: Container(
                              width: double.infinity,
                              padding:
                                  const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 14),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFFF4F6F8),
                                borderRadius:
                                    BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                      Icons.calendar_today,
                                      size: 18,
                                      color:
                                          Color(0xFF7D3C98)),
                                  const SizedBox(width: 10),
                                  Text(
                                    _selectedDate == null
                                        ? 'Select date of absence'
                                        : DateFormat(
                                                'dd MMM yyyy')
                                            .format(
                                                _selectedDate!),
                                    style: TextStyle(
                                      color: _selectedDate ==
                                              null
                                          ? Colors.grey
                                          : const Color(
                                              0xFF7D3C98),
                                      fontWeight:
                                          _selectedDate == null
                                              ? FontWeight
                                                  .normal
                                              : FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Class type selector
                          const Text('Class type',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _classTypes.map((ct) {
                              final selected =
                                  ct == _selectedClass;
                              return GestureDetector(
                                onTap: () => setState(
                                    () => _selectedClass = ct),
                                child: Container(
                                  padding: const EdgeInsets
                                      .symmetric(
                                      horizontal: 14,
                                      vertical: 8),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(
                                            0xFF7D3C98)
                                        : const Color(
                                            0xFFF0F0F0),
                                    borderRadius:
                                        BorderRadius.circular(
                                            20),
                                  ),
                                  child: Text(
                                    ct,
                                    style: TextStyle(
                                      color: selected
                                          ? Colors.white
                                          : Colors.black87,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Step 3 — Reason
                    _StepCard(
                      step: '3',
                      title: 'Reason for Absence',
                      child: TextField(
                        controller: _reasonCtrl,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText:
                              'Describe your reason clearly',
                          filled: true,
                          fillColor: const Color(0xFFF4F6F8),
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Step 4 — Proof
                    _StepCard(
                      step: '4',
                      title: 'Upload Proof',
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Upload a photo of your valid reason for absence.',
                            style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey),
                          ),
                          const SizedBox(height: 12),
                          if (_proofImage != null) ...[
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(10),
                              child: Image.file(
                                _proofImage!,
                                height: 180,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: _pickImage,
                              icon: const Icon(
                                  Icons.refresh, size: 16),
                              label: const Text(
                                  'Change photo'),
                              style: TextButton.styleFrom(
                                  foregroundColor:
                                      const Color(
                                          0xFF7D3C98)),
                            ),
                          ] else
                            GestureDetector(
                              onTap: _pickImage,
                              child: Container(
                                width: double.infinity,
                                height: 120,
                                decoration: BoxDecoration(
                                  color: const Color(
                                      0xFFF4F6F8),
                                  borderRadius:
                                      BorderRadius.circular(
                                          10),
                                  border: Border.all(
                                    color: const Color(
                                            0xFF7D3C98)
                                        .withOpacity(0.4),
                                    style:
                                        BorderStyle.solid,
                                  ),
                                ),
                                child: const Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .center,
                                  children: [
                                    Icon(
                                        Icons
                                            .upload_file_outlined,
                                        size: 36,
                                        color: Color(
                                            0xFF7D3C98)),
                                    SizedBox(height: 8),
                                    Text(
                                      'Tap to upload proof photo',
                                      style: TextStyle(
                                          color: Color(
                                              0xFF7D3C98),
                                          fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Submit button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed:
                            _submitting ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(0xFF7D3C98),
                          padding: const EdgeInsets.symmetric(
                              vertical: 14),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white))
                            : const Text(
                                'Submit Leave Request',
                                style:
                                    TextStyle(fontSize: 16)),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildSuccess() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF7D3C98)
                    .withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_outline,
                  size: 64, color: Color(0xFF7D3C98)),
            ),
            const SizedBox(height: 24),
            const Text(
              'Request Submitted!',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(
              'Your leave request for ${DateFormat('dd MMM yyyy').format(_selectedDate!)} has been submitted. An admin will review it shortly.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.grey, fontSize: 14),
            ),
            const SizedBox(height: 32),
            OutlinedButton(
              onPressed: _reset,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF7D3C98),
                side: const BorderSide(
                    color: Color(0xFF7D3C98)),
              ),
              child: const Text('Submit another request'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  final String step;
  final String title;
  final Widget child;

  const _StepCard({
    required this.step,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: Color(0xFF7D3C98),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(step,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ),
              ),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}