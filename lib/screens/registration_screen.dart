import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/serviceable_location_service.dart';
import 'home_page.dart';

class RegistrationScreen extends StatefulWidget {
  final String mobileNumber;

  const RegistrationScreen({super.key, required this.mobileNumber});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  DateTime? _dateOfBirth;
  String? _selectedGender;
  String? _selectedPinCode;
  String? _selectedVillage;
  List<String> _pinCodes = [];
  List<String> _areas = [];
  bool _loadingLocations = true;
  bool _loadingAreas = false;
  String? _locationError;
  String? _areaError;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    setState(() {
      _loadingLocations = true;
      _locationError = null;
    });
    try {
      final pinCodes = await ServiceableLocationService.getPinCodes();
      if (!mounted) return;
      setState(() {
        _pinCodes = pinCodes;
        _loadingLocations = false;
        if (_selectedPinCode != null && !pinCodes.contains(_selectedPinCode)) {
          _selectedPinCode = null;
          _selectedVillage = null;
          _areas = [];
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingLocations = false;
        _locationError = 'Unable to load delivery locations. Please try again.';
      });
    }
  }

  Future<void> _loadAreas(String pinCode) async {
    setState(() {
      _areas = [];
      _selectedVillage = null;
      _loadingAreas = true;
      _areaError = null;
    });

    try {
      final areas = await ServiceableLocationService.getAreas(pinCode);
      if (!mounted || _selectedPinCode != pinCode) return;
      setState(() {
        _areas = areas;
        _loadingAreas = false;
      });
    } catch (_) {
      if (!mounted || _selectedPinCode != pinCode) return;
      setState(() {
        _loadingAreas = false;
        _areaError = 'Unable to load areas for this PIN code.';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance
          .collection('Customers')
          .doc(widget.mobileNumber)
          .set({
            'name': _nameController.text.trim(),
            'email': _emailController.text.trim(),
            'dateOfBirth': Timestamp.fromDate(_dateOfBirth!),
            'gender': _selectedGender,
            'address': _addressController.text.trim(),
            'pinCode': _selectedPinCode,
            'village': _selectedVillage,
            'mobileNumber': widget.mobileNumber,
            'uid': user?.uid,
            'createdAt': FieldValue.serverTimestamp(),
          });

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => HomePage(mobileNumber: widget.mobileNumber),
        ),
        (_) => false,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Registration failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF198754);
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F5),
      appBar: AppBar(
        title: const Text('Create your account'),
        backgroundColor: const Color(0xFFF7F8F5),
        foregroundColor: const Color(0xFF30363B),
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Welcome to DVG Meat',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Add your details to finish setting up your account.',
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter your name.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email (optional)',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (email.isNotEmpty &&
                            !RegExp(
                              r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                            ).hasMatch(email))
                          return 'Enter a valid email address.';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    FormField<DateTime>(
                      validator: (_) => _dateOfBirth == null
                          ? 'Select your date of birth.'
                          : null,
                      builder: (field) => InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Date of birth',
                          prefixIcon: const Icon(Icons.calendar_today_outlined),
                          border: const OutlineInputBorder(),
                          errorText: field.errorText,
                        ),
                        child: InkWell(
                          onTap: () async {
                            final today = DateTime.now();
                            final date = await showDatePicker(
                              context: context,
                              initialDate:
                                  _dateOfBirth ??
                                  DateTime(
                                    today.year - 18,
                                    today.month,
                                    today.day,
                                  ),
                              firstDate: DateTime(1900),
                              lastDate: today,
                            );
                            if (date != null) {
                              setState(() => _dateOfBirth = date);
                              field.didChange(date);
                            }
                          },
                          child: Text(
                            _dateOfBirth == null
                                ? 'Select date'
                                : MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(_dateOfBirth!),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedGender,
                      decoration: const InputDecoration(
                        labelText: 'Gender',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Male', child: Text('Male')),
                        DropdownMenuItem(
                          value: 'Female',
                          child: Text('Female'),
                        ),
                        DropdownMenuItem(value: 'Other', child: Text('Other')),
                      ],
                      onChanged: (gender) =>
                          setState(() => _selectedGender = gender),
                      validator: (value) =>
                          value == null ? 'Select your gender.' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _addressController,
                      textCapitalization: TextCapitalization.words,
                      minLines: 3,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Delivery address',
                        hintText: 'House / flat, street, landmark',
                        alignLabelWithHint: true,
                        prefixIcon: Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? 'Enter your delivery address.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedPinCode,
                      decoration: const InputDecoration(
                        labelText: 'PIN code',
                        prefixIcon: Icon(Icons.local_post_office_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: _pinCodes
                          .map(
                            (pinCode) => DropdownMenuItem(
                              value: pinCode,
                              child: Text(pinCode),
                            ),
                          )
                          .toList(),
                      onChanged: _loadingLocations || _locationError != null
                          ? null
                          : (pinCode) {
                              setState(() {
                                _selectedPinCode = pinCode;
                                _selectedVillage = null;
                                _areas = [];
                              });
                              if (pinCode != null) _loadAreas(pinCode);
                            },
                      validator: (value) => value == null
                          ? 'Select a serviceable PIN code.'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    if (_locationError != null) ...[
                      Text(
                        _locationError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                      TextButton(
                        onPressed: _loadLocations,
                        child: const Text('Retry loading locations'),
                      ),
                    ],
                    DropdownButtonFormField<String>(
                      key: ValueKey(_selectedPinCode),
                      initialValue: _selectedVillage,
                      decoration: const InputDecoration(
                        labelText: 'Village / area',
                        prefixIcon: Icon(Icons.location_on_outlined),
                        border: OutlineInputBorder(),
                      ),
                      hint: Text(
                        _loadingAreas
                            ? 'Loading areas...'
                            : 'Select your village or area',
                      ),
                      items: _areas
                          .map(
                            (village) => DropdownMenuItem(
                              value: village,
                              child: Text(village),
                            ),
                          )
                          .toList(),
                      onChanged:
                          _loadingLocations ||
                              _locationError != null ||
                              _selectedPinCode == null ||
                              _loadingAreas ||
                              _areaError != null
                          ? null
                          : (village) =>
                                setState(() => _selectedVillage = village),
                      validator: (value) =>
                          value == null ? 'Select your village or area.' : null,
                    ),
                    if (_areaError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _areaError!,
                        style: const TextStyle(color: Colors.red),
                      ),
                      TextButton(
                        onPressed: _selectedPinCode == null
                            ? null
                            : () => _loadAreas(_selectedPinCode!),
                        child: const Text('Retry loading areas'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Verified mobile number',
                        prefixIcon: Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(),
                      ),
                      child: Text(widget.mobileNumber),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _register,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: green,
                          foregroundColor: Colors.white,
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Create account'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
