import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class OrderHistoryScreen extends StatefulWidget {
  final bool showAppBar;

  const OrderHistoryScreen({super.key, this.showAppBar = true});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  static const _downloadChannel = MethodChannel(
    'com.example.dvg_meat/downloads',
  );

  late Future<List<Map<String, dynamic>>> _ordersFuture;
  final Set<String> _downloadingOrderIds = {};

  @override
  void initState() {
    super.initState();
    _ordersFuture = _loadOrders();
  }

  Future<List<Map<String, dynamic>>> _loadOrders() async {
    final result = await FirebaseFunctions.instance
        .httpsCallable('getMyOrders')
        .call();
    return (result.data as List<dynamic>)
        .map((order) => Map<String, dynamic>.from(order as Map))
        .toList();
  }

  void _retry() {
    setState(() => _ordersFuture = _loadOrders());
  }

  String _formatDate(dynamic value) {
    if (value is! num) return 'Date unavailable';
    final date = DateTime.fromMillisecondsSinceEpoch(value.toInt()).toLocal();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '${date.day}/${date.month}/${date.year}  $hour:$minute $period';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return const Color(0xFF198754);
      case 'payment_pending':
      case 'verification_pending':
        return const Color(0xFFB36B00);
      case 'failed':
      case 'cancelled':
        return const Color(0xFFB42318);
      default:
        return const Color(0xFF58636E);
    }
  }

  String _statusLabel(String status) {
    return status
        .replaceAll('_', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  Future<void> _saveAndOpenInvoice(
    Map<String, dynamic> order,
    List<Map<String, dynamic>> items,
  ) async {
    final orderId = (order['id'] ?? 'order').toString();
    if (_downloadingOrderIds.contains(orderId)) return;

    setState(() => _downloadingOrderIds.add(orderId));
    try {
      final amountPaise = order['amount'] is num
          ? (order['amount'] as num).toDouble()
          : 0.0;
      final address = order['address'] is Map
          ? Map<String, dynamic>.from(order['address'] as Map)
          : <String, dynamic>{};
      final addressLines =
          [
                address['DoorNo'],
                address['Street'],
                address['Village'],
                address['Pincode'],
              ]
              .where(
                (part) => part != null && part.toString().trim().isNotEmpty,
              )
              .map((part) => part.toString().trim())
              .toList();
      final document = pw.Document(
        title: 'DVG Meat Order $orderId',
        subject: 'Order receipt',
      );

      document.addPage(
        pw.MultiPage(
          build: (context) => [
            pw.Text(
              'DVG Meat',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text('ORDER RECEIPT'),
            pw.Divider(),
            pw.Text('Order: $orderId'),
            pw.Text('Date: ${_formatDate(order['createdAtMillis'])}'),
            pw.Text(
              'Status: ${_statusLabel((order['status'] ?? 'unknown').toString())}',
            ),
            if (order['razorpayPaymentId'] is String)
              pw.Text('Payment ID: ${order['razorpayPaymentId']}'),
            if (address.isNotEmpty) ...[
              pw.SizedBox(height: 12),
              pw.Text(
                'Delivery Address',
                style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              ),
              if (address['Name'] != null) pw.Text(address['Name'].toString()),
              for (final line in addressLines) pw.Text(line),
              if (address['MobileNumber'] != null)
                pw.Text('Phone: ${address['MobileNumber']}'),
            ],
            pw.SizedBox(height: 20),
            pw.Text(
              'Items',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.Divider(),
            for (final item in items) ...[
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      '${item['name'] ?? item['productId'] ?? 'Item'}  x ${item['quantity'] ?? 1}  ${item['selectedWeight'] ?? ''}${(item['unit'] ?? '').toString().toLowerCase() == 'kg' ? 'g' : ''}',
                    ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Text(
                    'INR ${((item['totalPrice'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                  ),
                ],
              ),
              pw.SizedBox(height: 8),
            ],
            pw.Divider(),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Text(
                'Total: INR ${(amountPaise / 100).toStringAsFixed(2)}',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );

      final safeOrderId = orderId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final fileName = 'DVG_Meat_Order_$safeOrderId';
      final pdfBytes = await document.save();
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _downloadChannel.invokeMethod<String>('savePdf', {
          'fileName': '$fileName.pdf',
          'bytes': pdfBytes,
        });
      } else {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
      }
      if (mounted) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                title: const Text('Invoice'),
                backgroundColor: Colors.transparent,
                foregroundColor: const Color(0xFF30363B),
                elevation: 0,
              ),
              body: PdfPreview(
                build: (_) async => pdfBytes,
                pdfFileName: '$fileName.pdf',
                canChangePageFormat: false,
                canChangeOrientation: false,
                canDebug: false,
              ),
            ),
          ),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Order PDF download failed: $error\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not download the order PDF: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingOrderIds.remove(orderId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: widget.showAppBar
          ? AppBar(
              title: const Text('Order History'),
              backgroundColor: Colors.transparent,
              foregroundColor: const Color(0xFF30363B),
              elevation: 0,
              actions: [
                IconButton(
                  onPressed: _retry,
                  tooltip: 'Refresh orders',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            )
          : null,
      body: Column(
        children: [
          if (!widget.showAppBar)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Order History',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _retry,
                    tooltip: 'Refresh orders',
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _ordersFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 42),
                          const SizedBox(height: 12),
                          const Text('Could not load your orders.'),
                          const SizedBox(height: 8),
                          Text(
                            snapshot.error is FirebaseFunctionsException
                                ? (snapshot.error as FirebaseFunctionsException)
                                          .message ??
                                      'Please try again.'
                                : 'Please try again.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final orders = snapshot.data ?? const [];
                if (orders.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.receipt_long_outlined, size: 48),
                        SizedBox(height: 12),
                        Text('No orders yet.'),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: orders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final order = orders[index];
                    final status = (order['status'] ?? 'unknown').toString();
                    final amountPaise = order['amount'] is num
                        ? (order['amount'] as num).toDouble()
                        : 0.0;
                    final items = (order['items'] as List<dynamic>? ?? const [])
                        .whereType<Map>()
                        .map((item) => Map<String, dynamic>.from(item))
                        .toList();

                    return Card(
                      margin: EdgeInsets.zero,
                      color: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Order ${order['id'] ?? ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        _formatDate(order['createdAtMillis']),
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '₹${(amountPaise / 100).toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Icon(
                                  Icons.circle,
                                  size: 9,
                                  color: _statusColor(status),
                                ),
                                Text(
                                  _statusLabel(status),
                                  style: TextStyle(
                                    color: _statusColor(status),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed:
                                      _downloadingOrderIds.contains(
                                        (order['id'] ?? 'order').toString(),
                                      )
                                      ? null
                                      : () => _saveAndOpenInvoice(order, items),
                                  icon: const Icon(Icons.receipt_long_outlined),
                                  label: const Text('Invoice'),
                                ),
                              ],
                            ),
                            if (items.isNotEmpty) ...[
                              const Divider(height: 24),
                              for (final item in items)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${item['name'] ?? item['productId'] ?? 'Item'}  ·  ${item['quantity'] ?? 1} × ${item['selectedWeight'] ?? ''}${(item['unit'] ?? '').toString().toLowerCase() == 'kg' ? 'g' : ''}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        '₹${((item['totalPrice'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            if (order['razorpayPaymentId'] is String) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Payment ID: ${order['razorpayPaymentId']}',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
