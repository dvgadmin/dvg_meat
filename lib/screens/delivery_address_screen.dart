import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'registration_screen.dart';

class DeliveryAddressScreen extends StatefulWidget {
  final String mobileNumber;

  const DeliveryAddressScreen({super.key, required this.mobileNumber});

  @override
  State<DeliveryAddressScreen> createState() => _DeliveryAddressScreenState();
}

class _DeliveryAddressScreenState extends State<DeliveryAddressScreen> {
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _addresses = [];
  String? _selectedAddressId;
  bool _loading = true;
  String? _error;

  String get _customerId =>
      widget.mobileNumber.replaceFirst(RegExp(r'^\+91'), '');

  CollectionReference<Map<String, dynamic>> get _addressCollection =>
      FirebaseFirestore.instance
          .collection('CustomerDetails')
          .doc(_customerId)
          .collection('Address');

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses({String? preferredAddressId}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final snapshot = await _addressCollection.get();
      if (!mounted) return;
      setState(() {
        _addresses = snapshot.docs;
        if (preferredAddressId != null &&
            snapshot.docs.any((address) => address.id == preferredAddressId)) {
          _selectedAddressId = preferredAddressId;
        } else if (_selectedAddressId == null ||
            !snapshot.docs.any((address) => address.id == _selectedAddressId)) {
          _selectedAddressId = snapshot.docs.isEmpty
              ? null
              : snapshot.docs.first.id;
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to load saved addresses.';
      });
    }
  }

  Future<void> _addAddress() async {
    final newAddressId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => RegistrationScreen(
          mobileNumber: widget.mobileNumber,
          isAddingAddress: true,
        ),
      ),
    );
    if (newAddressId != null) {
      await _loadAddresses(preferredAddressId: newAddressId);
    }
  }

  Future<void> _editAddress(
    QueryDocumentSnapshot<Map<String, dynamic>> address,
  ) async {
    final editedAddressId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => RegistrationScreen(
          mobileNumber: widget.mobileNumber,
          isEditingAddress: true,
          addressDocumentId: address.id,
          initialAddress: address.data(),
        ),
      ),
    );
    if (editedAddressId != null) {
      await _loadAddresses(preferredAddressId: editedAddressId);
    }
  }

  Future<void> _deleteAddress(
    QueryDocumentSnapshot<Map<String, dynamic>> address,
  ) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete address?'),
        content: const Text('This saved delivery address will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true) return;

    try {
      await _addressCollection.doc(address.id).delete();
      await _loadAddresses();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to delete this address.')),
      );
    }
  }

  String _addressSummary(Map<String, dynamic> data) {
    final values = [
      data['DoorNo'],
      data['Street'],
      data['Village'],
      data['District'],
      data['Pincode'],
    ];
    return values
        .where((value) => value != null && value.toString().trim().isNotEmpty)
        .join(', ');
  }

  Widget _buildHouseImage(Object? imageUrl) {
    final url = imageUrl?.toString();
    final hasImage = url != null && url.isNotEmpty;

    return SizedBox(
      width: 96,
      height: 68,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: hasImage
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _houseImagePlaceholder(),
              )
            : _houseImagePlaceholder(),
      ),
    );
  }

  Widget _houseImagePlaceholder() => Container(
    color: Colors.grey.shade100,
    child: Stack(
      alignment: Alignment.center,
      children: [
        const Icon(Icons.home_outlined, size: 32, color: Colors.black26),
        Positioned.fill(
          child: Center(
            child: Transform.rotate(
              angle: -0.5,
              child: Container(
                width: 104,
                color: Colors.white.withValues(alpha: 0.8),
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: const Text(
                  'Image unavailable',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9, color: Colors.black54),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  void _confirmAddress() {
    final selected = _addresses
        .where((address) => address.id == _selectedAddressId)
        .firstOrNull;
    if (selected == null) {
      if (kDebugMode) {
        debugPrint(
          '[checkout] Address confirmation stopped: no address selected.',
        );
      }
      return;
    }
    if (kDebugMode) {
      debugPrint(
        '[checkout] Address confirmed; returning selection to basket.',
      );
    }
    Navigator.of(context).pop({...selected.data(), '_addressId': selected.id});
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF198754);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Delivery address'),
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF30363B),
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _addAddress,
            tooltip: 'Add new address',
            icon: const Icon(Icons.add_location_alt_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _loadAddresses,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          : _addresses.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.location_off_outlined, size: 48),
                    const SizedBox(height: 12),
                    const Text('No saved delivery addresses.'),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _addAddress,
                      icon: const Icon(Icons.add),
                      label: const Text('Add new address'),
                    ),
                  ],
                ),
              ),
            )
          : RadioGroup<String>(
              groupValue: _selectedAddressId,
              onChanged: (value) => setState(() => _selectedAddressId = value),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final address in _addresses)
                    Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 0,
                      color: address.id == _selectedAddressId
                          ? green.withValues(alpha: 0.08)
                          : Colors.white,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(
                          color: address.id == _selectedAddressId
                              ? green
                              : Colors.grey.shade300,
                          width: address.id == _selectedAddressId ? 1.5 : 1,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: InkWell(
                        onTap: () =>
                            setState(() => _selectedAddressId = address.id),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Radio<String>(
                                value: address.id,
                                activeColor: green,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      (address.data()['Name'] ??
                                              'Delivery address')
                                          .toString(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: address.id == _selectedAddressId
                                            ? green
                                            : Colors.black,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(_addressSummary(address.data())),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.phone_outlined,
                                          size: 15,
                                          color:
                                              address.id == _selectedAddressId
                                              ? green
                                              : Colors.black54,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            (address.data()['MobileNumber'] ??
                                                    widget.mobileNumber)
                                                .toString(),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              SizedBox(
                                width: 96,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildHouseImage(
                                      address.data()['HouseImageUrl'],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceEvenly,
                                      children: [
                                        IconButton(
                                          onPressed: () =>
                                              _editAddress(address),
                                          tooltip: 'Edit address',
                                          visualDensity: VisualDensity.compact,
                                          constraints:
                                              const BoxConstraints.tightFor(
                                                width: 40,
                                                height: 40,
                                              ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 20,
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () =>
                                              _deleteAddress(address),
                                          tooltip: 'Delete address',
                                          visualDensity: VisualDensity.compact,
                                          constraints:
                                              const BoxConstraints.tightFor(
                                                width: 40,
                                                height: 40,
                                              ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            size: 20,
                                            color: Colors.red,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _addAddress,
                    icon: const Icon(Icons.add),
                    label: const Text('Add new address'),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: !_loading && _error == null && _addresses.isNotEmpty
          ? SafeArea(
              minimum: const EdgeInsets.all(16),
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _selectedAddressId == null
                      ? null
                      : () {
                          if (kDebugMode) {
                            debugPrint(
                              '[checkout] Deliver to this address tapped.',
                            );
                          }
                          _confirmAddress();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: green,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Deliver to this address'),
                ),
              ),
            )
          : null,
    );
  }
}
