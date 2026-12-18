import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/serviceable_location_service.dart';
import 'home_page.dart';

class RegistrationScreen extends StatefulWidget {
  final String mobileNumber;
  final bool isAddingAddress;
  final bool isEditingAddress;
  final String? addressDocumentId;
  final Map<String, dynamic>? initialAddress;

  const RegistrationScreen({
    super.key,
    required this.mobileNumber,
    this.isAddingAddress = false,
    this.isEditingAddress = false,
    this.addressDocumentId,
    this.initialAddress,
  }) : assert(!isEditingAddress || addressDocumentId != null),
       assert(!isEditingAddress || initialAddress != null);

  bool get isAddressOnly => isAddingAddress || isEditingAddress;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _doorNumberController = TextEditingController();
  final _streetController = TextEditingController();
  final _addressMobileController = TextEditingController();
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
    if (widget.isEditingAddress) {
      final address = widget.initialAddress ?? const <String, dynamic>{};
      _nameController.text = (address['Name'] ?? '').toString();
      _doorNumberController.text = (address['DoorNo'] ?? '').toString();
      _streetController.text = (address['Street'] ?? '').toString();
      _selectedPinCode = address['Pincode']?.toString();
      _selectedVillage = address['Village']?.toString();
      final contactNumber = (address['MobileNumber'] ?? widget.mobileNumber)
          .toString();
      _addressMobileController.text = contactNumber.replaceFirst(
        RegExp(r'^\+91'),
        '',
      );
    }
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
      if (widget.isEditingAddress && _selectedPinCode != null) {
        await _loadAreas(_selectedPinCode!, preferredVillage: _selectedVillage);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingLocations = false;
        _locationError = 'Unable to load delivery locations. Please try again.';
      });
    }
  }

  Future<void> _loadAreas(String pinCode, {String? preferredVillage}) async {
    setState(() {
      _areas = [];
      _selectedVillage = preferredVillage;
      _loadingAreas = true;
      _areaError = null;
    });

    try {
      final areas = await ServiceableLocationService.getAreas(pinCode);
      if (!mounted || _selectedPinCode != pinCode) return;
      setState(() {
        _areas = areas;
        _selectedVillage =
            preferredVillage != null && areas.contains(preferredVillage)
            ? preferredVillage
            : null;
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
    _doorNumberController.dispose();
    _streetController.dispose();
    _addressMobileController.dispose();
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
      final customerId = widget.mobileNumber.replaceFirst(RegExp(r'^\+91'), '');
      final firestore = FirebaseFirestore.instance;
      final customerRef = firestore
          .collection('CustomerDetails')
          .doc(customerId);
      final addressCollection = customerRef.collection('Address');
      final addressRef = widget.isEditingAddress
          ? addressCollection.doc(widget.addressDocumentId!)
          : widget.isAddingAddress
          ? addressCollection.doc()
          : addressCollection.doc('address1');
      final addressData = {
        'District': 'Karur',
        'DoorNo': _doorNumberController.text.trim(),
        'Name': _nameController.text.trim(),
        'Pincode': int.parse(_selectedPinCode!),
        'Street': _streetController.text.trim(),
        'Village': _selectedVillage,
        'MobileNumber': widget.isAddressOnly
            ? '+91${_addressMobileController.text.trim()}'
            : widget.mobileNumber,
      };

      if (widget.isAddressOnly) {
        await addressRef.set(addressData);
        if (!mounted) return;
        Navigator.of(context).pop(addressRef.id);
        return;
      }

      final batch = firestore.batch();
      batch.set(customerRef, {
        'Name': _nameController.text.trim(),
        'Email': _emailController.text.trim(),
        'Dob': Timestamp.fromDate(_dateOfBirth!),
        'Gender': _selectedGender,
        'uid': user?.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(addressRef, addressData);
      await batch.commit();

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => HomePage(mobileNumber: widget.mobileNumber),
        ),
        (_) => false,
      );
    } catch (error) {
      debugPrint('Customer registration failed: $error');
      if (mounted) {
        setState(() {
          _error = 'Registration failed: ${error.toString()}';
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF198754);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          widget.isEditingAddress
              ? 'Edit address'
              : widget.isAddingAddress
              ? 'Add new address'
              : 'Create your account',
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF30363B),
        elevation: 0,
      ),
      body: Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: const InputDecorationTheme(
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
        ),
        child: SafeArea(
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
                      if (!widget.isAddressOnly) ...[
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
                      ],
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: widget.isAddressOnly
                              ? 'Name'
                              : 'First name',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? widget.isAddressOnly
                                  ? 'Enter a name for this address.'
                                  : 'Enter your first name.'
                            : null,
                      ),
                      if (!widget.isAddressOnly) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.email_outlined),
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            if (email.isEmpty) return null;
                            if (!RegExp(
                              r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                            ).hasMatch(email)) {
                              return 'Enter a valid email address.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        FormField<DateTime>(
                          validator: (_) {
                            if (_dateOfBirth == null) {
                              return 'Select your date of birth.';
                            }
                            final selectedDate = DateTime(
                              _dateOfBirth!.year,
                              _dateOfBirth!.month,
                              _dateOfBirth!.day,
                            );
                            final today = DateTime.now();
                            final todayDate = DateTime(
                              today.year,
                              today.month,
                              today.day,
                            );
                            return selectedDate.isAfter(todayDate)
                                ? 'Date of birth cannot be in the future.'
                                : null;
                          },
                          builder: (field) => InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Date of birth',
                              prefixIcon: const Icon(
                                Icons.calendar_today_outlined,
                              ),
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
                                  lastDate: DateTime(
                                    today.year,
                                    today.month,
                                    today.day,
                                  ),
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
                            DropdownMenuItem(
                              value: 'Male',
                              child: Text('Male'),
                            ),
                            DropdownMenuItem(
                              value: 'Female',
                              child: Text('Female'),
                            ),
                            DropdownMenuItem(
                              value: 'Other',
                              child: Text('Other'),
                            ),
                          ],
                          onChanged: (gender) =>
                              setState(() => _selectedGender = gender),
                          validator: (value) =>
                              value == null ? 'Select your gender.' : null,
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _doorNumberController,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[A-Za-z0-9/-]'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Door number',
                          prefixIcon: Icon(Icons.location_on_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter your door number.'
                            : RegExp(r'^[A-Za-z0-9/-]+$').hasMatch(value)
                            ? null
                            : 'Use only letters, numbers, / or -.',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _streetController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Street',
                          prefixIcon: Icon(Icons.signpost_outlined),
                          border: OutlineInputBorder(),
                        ),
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
                        initialValue: _areas.contains(_selectedVillage)
                            ? _selectedVillage
                            : null,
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
                        validator: (value) => value == null
                            ? 'Select your village or area.'
                            : null,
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
                      const InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'District',
                          prefixIcon: Icon(Icons.map_outlined),
                          border: OutlineInputBorder(),
                        ),
                        child: Text('Karur'),
                      ),
                      const SizedBox(height: 16),
                      if (widget.isAddressOnly)
                        TextFormField(
                          controller: _addressMobileController,
                          keyboardType: TextInputType.phone,
                          maxLength: 10,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Contact mobile number',
                            prefixText: '+91 ',
                            prefixIcon: Icon(Icons.phone_outlined),
                            border: OutlineInputBorder(),
                            counterText: '',
                          ),
                          validator: (value) {
                            final mobile = value?.trim() ?? '';
                            if (!RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
                              return 'Enter a valid 10-digit mobile number.';
                            }
                            return null;
                          },
                        )
                      else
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
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                        ),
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
                              : Text(
                                  widget.isEditingAddress
                                      ? 'Update address'
                                      : widget.isAddingAddress
                                      ? 'Save address'
                                      : 'Create account',
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
