import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CadetDetailScreen extends StatefulWidget {
  final SupabaseClient supabase;
  final Map<String, dynamic>? cadet;

  const CadetDetailScreen(
      {super.key, required this.supabase, this.cadet});

  @override
  State<CadetDetailScreen> createState() =>
      _CadetDetailScreenState();
}

class _CadetDetailScreenState extends State<CadetDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String _collegeType = 'Open';

  late final TextEditingController _name;
  late final TextEditingController _regNo;
  late final TextEditingController _rank;
  late final TextEditingController _fathersName;
  late final TextEditingController _phone;
  late final TextEditingController _fathersPhone;
  late final TextEditingController _address;
  late final TextEditingController _bloodGroup;

  bool get _isEdit => widget.cadet != null;

  @override
  void initState() {
    super.initState();
    final c = widget.cadet;
    _name = TextEditingController(text: c?['name'] ?? '');
    _regNo =
        TextEditingController(text: c?['regimental_no'] ?? '');
    _rank = TextEditingController(text: c?['rank'] ?? '');
    _fathersName =
        TextEditingController(text: c?['fathers_name'] ?? '');
    _phone = TextEditingController(text: c?['phone'] ?? '');
    _fathersPhone =
        TextEditingController(text: c?['fathers_phone'] ?? '');
    _address = TextEditingController(text: c?['address'] ?? '');
    _bloodGroup =
        TextEditingController(text: c?['blood_group'] ?? '');
    _collegeType = c?['college_type'] ?? 'Open';
  }

  @override
  void dispose() {
    _name.dispose();
    _regNo.dispose();
    _rank.dispose();
    _fathersName.dispose();
    _phone.dispose();
    _fathersPhone.dispose();
    _address.dispose();
    _bloodGroup.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final data = {
      'name': _name.text.trim(),
      'regimental_no': _regNo.text.trim(),
      'rank': _rank.text.trim(),
      'fathers_name': _fathersName.text.trim(),
      'phone': _phone.text.trim(),
      'fathers_phone': _fathersPhone.text.trim(),
      'address': _address.text.trim(),
      'blood_group': _bloodGroup.text.trim(),
      'college_type': _collegeType,
    };

    try {
      if (_isEdit) {
        await widget.supabase
            .from('cadets')
            .update(data)
            .eq('id', widget.cadet!['id']);
      } else {
        await widget.supabase.from('cadets').insert(data);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Error: ${e.toString()}'),
        backgroundColor: Colors.red,
      ));
    } finally {
      setState(() => _saving = false);
    }
  }

  Widget _field(String label, TextEditingController ctrl,
      {TextInputType? keyboard,
      bool required = false,
      int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: ctrl,
        keyboardType: keyboard,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label + (required ? ' *' : ''),
          filled: true,
          fillColor: const Color(0xFFF4F6F8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
        validator: required
            ? (v) => v == null || v.trim().isEmpty
                ? 'Required'
                : null
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Cadet' : 'Add Cadet'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Text('Save',
                    style: TextStyle(
                        color: Colors.white, fontSize: 16)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Personal Info',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A5276))),
            const SizedBox(height: 10),
            _field('Full Name', _name, required: true),
            _field('Regimental Number', _regNo, required: true),
            _field('Rank', _rank),
            const Divider(height: 24),
            const Text('Family Info',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A5276))),
            const SizedBox(height: 10),
            _field("Father's Name", _fathersName),
            _field('Phone Number', _phone,
                keyboard: TextInputType.phone),
            _field("Father's Phone", _fathersPhone,
                keyboard: TextInputType.phone),
            _field('Address', _address, maxLines: 2),
            const Divider(height: 24),
            const Text('Medical & Academic',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1A5276))),
            const SizedBox(height: 10),
            _field('Blood Group', _bloodGroup),
            const SizedBox(height: 4),
            const Text('College Type',
                style: TextStyle(
                    fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 8),
            Row(
              children: ['Open', 'Regular'].map((type) {
                final selected = _collegeType == type;
                return Expanded(
                  child: GestureDetector(
                    onTap: () =>
                        setState(() => _collegeType = type),
                    child: Container(
                      margin: EdgeInsets.only(
                          right: type == 'Open' ? 8 : 0),
                      padding: const EdgeInsets.symmetric(
                          vertical: 12),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF1A5276)
                            : const Color(0xFFF0F0F0),
                        borderRadius:
                            BorderRadius.circular(10),
                      ),
                      child: Text(
                        type,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: selected
                              ? Colors.white
                              : Colors.black87,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}