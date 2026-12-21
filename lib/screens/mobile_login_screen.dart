import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phone_hint_android/phone_hint_android.dart';

class MobileLoginScreen extends StatefulWidget {
  /// Called after Firebase successfully verifies the OTP.
  /// Use this callback to check the customer profile and navigate accordingly.
  final Future<void> Function(
    String mobileNumber,
    String customerName,
    bool isNewCustomer,
  )
  onVerified;
  final bool resumeAuthenticatedSession;

  const MobileLoginScreen({
    super.key,
    required this.onVerified,
    this.resumeAuthenticatedSession = false,
  });

  @override
  State<MobileLoginScreen> createState() => _MobileLoginScreenState();
}

class _MobileLoginScreenState extends State<MobileLoginScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  String? _verificationId;
  int? _resendToken;

  bool _otpSent = false;
  bool _needsName = false;
  bool _isLoading = false;
  bool _isFetchingPhoneNumber = false;
  bool _phoneHintAttempted = false;
  bool _isVerifying = false;
  bool _isResending = false;
  bool _completionInProgress = false;
  bool _phoneVerified = false;

  int _resendSeconds = 30;
  Timer? _timer;

  String _errorMessage = '';

  static const Color primaryColor = Color(0xFF198754);
  static const Color backgroundColor = Color(0xFFF7F8F5);

  @override
  void initState() {
    super.initState();
    if (widget.resumeAuthenticatedSession) {
      _otpSent = true;
      _phoneVerified = true;
      _mobileController.text = (_auth.currentUser?.phoneNumber ?? '')
          .replaceFirst(RegExp(r'^\+91'), '');
      WidgetsBinding.instance.addPostFrameCallback((_) => _completeSignIn());
    }
  }

  Future<void> _fetchPhoneNumber() async {
    if (_isFetchingPhoneNumber) return;

    _phoneHintAttempted = true;
    setState(() {
      _isFetchingPhoneNumber = true;
      _errorMessage = '';
    });

    try {
      final phoneNumber = await PhoneHintAndroid().getPhoneNumber();
      if (!mounted || phoneNumber == null) return;

      var digits = phoneNumber.replaceAll(RegExp(r'\D'), '');
      if (digits.length == 12 && digits.startsWith('91')) {
        digits = digits.substring(2);
      } else if (digits.length == 11 && digits.startsWith('0')) {
        digits = digits.substring(1);
      }

      if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
        _showError(
          'Could not read a valid Indian mobile number. Enter it manually.',
        );
        return;
      }

      setState(() {
        _mobileController.value = TextEditingValue(
          text: digits,
          selection: TextSelection.collapsed(offset: digits.length),
        );
      });
    } on PlatformException catch (error) {
      if (error.code != 'PHONE_HINT_FAILURE') {
        _showError('Could not fetch a number. Please enter it manually.');
      }
    } catch (error) {
      _showError('Could not fetch a number. Please enter it manually.');
    } finally {
      if (mounted) {
        setState(() {
          _isFetchingPhoneNumber = false;
        });
      }
    }
  }

  String get _fullMobileNumber {
    final mobile = _mobileController.text.trim();
    return '+91$mobile';
  }

  String _customerIdFor(String mobileNumber) =>
      mobileNumber.replaceFirst(RegExp(r'^\+91'), '');

  @override
  void dispose() {
    _timer?.cancel();
    _nameController.dispose();
    _mobileController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;

    setState(() {
      _errorMessage = message;
    });
  }

  void _startResendTimer() {
    _timer?.cancel();

    setState(() {
      _resendSeconds = 30;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() {
          _resendSeconds = 0;
        });
      } else {
        setState(() {
          _resendSeconds--;
        });
      }
    });
  }

  Future<(String?, bool)> _resolveCustomerProfile(String mobileNumber) async {
    final customerRef = FirebaseFirestore.instance
        .collection('CustomerDetails')
        .doc(_customerIdFor(mobileNumber));
    final enteredName = _nameController.text.trim();
    final user = _auth.currentUser;

    return FirebaseFirestore.instance.runTransaction((transaction) async {
      final snapshot = await transaction.get(customerRef);
      if (snapshot.exists) {
        final savedName = snapshot.data()?['Name']?.toString().trim() ?? '';
        return (savedName.isEmpty ? 'Customer' : savedName, false);
      }
      if (enteredName.isEmpty) {
        return (null, true);
      }

      transaction.set(customerRef, {
        'Name': enteredName,
        'MobileNumber': mobileNumber,
        'uid': user?.uid,
        'profileCompleted': true,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return (enteredName, true);
    });
  }

  Future<void> _completeSignIn() async {
    if (_completionInProgress) return;
    _completionInProgress = true;
    try {
      final (customerName, isNewCustomer) = await _resolveCustomerProfile(
        _fullMobileNumber,
      );
      if (!mounted) return;
      if (customerName == null) {
        setState(() => _needsName = true);
        _completionInProgress = false;
        return;
      }
      await widget.onVerified(_fullMobileNumber, customerName, isNewCustomer);
    } catch (error) {
      _completionInProgress = false;
      _phoneVerified = true;
      _showError(
        error is StateError
            ? error.message
            : 'Unable to load your profile. Please try again.',
      );
    }
  }

  Future<void> _sendOtp({bool resend = false}) async {
    final mobile = _mobileController.text.trim();

    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
      _showError('Please enter a valid 10-digit Indian mobile number.');
      return;
    }

    setState(() {
      _errorMessage = '';
      _isLoading = !resend;
      _isResending = resend;
    });

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: _fullMobileNumber,
        forceResendingToken: resend ? _resendToken : null,
        timeout: const Duration(seconds: 60),

        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            final result = await _auth.signInWithCredential(credential);
            if (result.user != null && mounted) {
              setState(() => _phoneVerified = true);
              await _completeSignIn();
            }
          } on FirebaseAuthException catch (e) {
            _showError(e.message ?? 'Automatic verification failed.');
          } catch (e) {
            _showError('Unable to complete login. Please try again.');
          }
        },

        verificationFailed: (FirebaseAuthException e) {
          _showError(e.message ?? 'Unable to send OTP. Please try again.');
        },

        codeSent: (String verificationId, int? resendToken) {
          if (!mounted) return;

          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _otpSent = true;
            _errorMessage = '';
          });

          _startResendTimer();
        },

        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } catch (e) {
      _showError('Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isResending = false;
        });
      }
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _otpController.text.trim();

    if (_verificationId == null) {
      _showError('Please request an OTP first.');
      return;
    }

    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      _showError('Please enter the complete 6-digit OTP.');
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = '';
    });

    try {
      debugPrint('Verifying OTP for $_fullMobileNumber');
      final credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );

      final result = await _auth.signInWithCredential(credential);

      if (result.user == null) {
        _showError('Verification failed. Please try again.');
        return;
      }

      debugPrint('OTP verification succeeded: ${result.user!.uid}');
      if (!mounted) return;

      setState(() => _phoneVerified = true);
      await _completeSignIn();
    } on FirebaseAuthException catch (e) {
      debugPrint('OTP FirebaseAuthException: ${e.code} ${e.message}');
      if (e.code == 'invalid-verification-code') {
        _showError('Incorrect OTP. Please check and try again.');
      } else if (e.code == 'session-expired') {
        _showError('OTP expired. Please request a new OTP.');
      } else {
        _showError(e.message ?? 'OTP verification failed.');
      }
    } catch (e) {
      debugPrint('OTP callback failed: $e');
      _showError('Unable to complete login: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  void _changeMobileNumber() {
    _timer?.cancel();

    setState(() {
      _otpSent = false;
      _needsName = false;
      _phoneVerified = false;
      _verificationId = null;
      _resendToken = null;
      _otpController.clear();
      _errorMessage = '';
      _resendSeconds = 30;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Colors.white.withValues(alpha: 0.29)),
          SafeArea(
            child: Column(
              children: [
                const Expanded(flex: 4, child: SizedBox()),
                Expanded(
                  flex: 7,
                  child: Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxWidth: 520),
                    decoration: const BoxDecoration(
                      color: Color(0xF7FFFFFF),
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_needsName) ...[
                            const Text(
                              'Complete your profile',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3F454B),
                              ),
                            ),
                          ] else if (_phoneVerified) ...[
                            const Text(
                              'Your account',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3F454B),
                              ),
                            ),
                          ] else if (_otpSent) ...[
                            const Text(
                              'Verify your number',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF3F454B),
                              ),
                            ),
                          ] else ...[
                            const Text(
                              'Welcome to',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF454B52),
                              ),
                            ),
                            const Text(
                              'DVG Meat',
                              style: TextStyle(
                                fontSize: 27,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                                color: primaryColor,
                              ),
                            ),
                          ],
                          const SizedBox(height: 7),
                          Text(
                            _needsName
                                ? 'Add your name to finish setting up your account.'
                                : _phoneVerified
                                ? 'Your number is verified. Loading your profile...'
                                : _otpSent
                                ? 'Enter the 6-digit OTP sent to $_fullMobileNumber'
                                : 'Fresh Meat. Clean & Safe. Delivered to Your Doorstep.',
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: Color(0xFF7C858D),
                            ),
                          ),
                          const SizedBox(height: 20),

                          if (!_otpSent) ...[
                            TextField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              enabled: !_isLoading,
                              decoration: InputDecoration(
                                labelText: 'Name (new customers)',
                                hintText: 'Enter your name',
                                prefixIcon: const Icon(
                                  Icons.person_outline,
                                  color: primaryColor,
                                ),
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(11),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFD9DEE3),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(11),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFD9DEE3),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(11),
                                  borderSide: const BorderSide(
                                    color: primaryColor,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              onChanged: (_) {
                                if (_errorMessage.isNotEmpty) {
                                  setState(() => _errorMessage = '');
                                }
                              },
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Container(
                                  height: 50,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    border: Border.all(
                                      color: const Color(0xFFD9DEE3),
                                    ),
                                    borderRadius: const BorderRadius.horizontal(
                                      left: Radius.circular(11),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '+91',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(width: 5),
                                      Icon(Icons.keyboard_arrow_down, size: 18),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: TextField(
                                    controller: _mobileController,
                                    keyboardType: TextInputType.phone,
                                    maxLength: 10,
                                    enabled: !_isLoading,
                                    onTap: () {
                                      if (defaultTargetPlatform ==
                                              TargetPlatform.android &&
                                          _mobileController.text.isEmpty &&
                                          !_phoneHintAttempted) {
                                        unawaited(_fetchPhoneNumber());
                                      }
                                    },
                                    onChanged: (_) {
                                      if (_errorMessage.isNotEmpty) {
                                        setState(() => _errorMessage = '');
                                      }
                                    },
                                    decoration: InputDecoration(
                                      hintText: 'Enter mobile number',
                                      counterText: '',
                                      filled: true,
                                      fillColor: Colors.white,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 14,
                                          ),
                                      border: OutlineInputBorder(
                                        borderRadius:
                                            const BorderRadius.horizontal(
                                              right: Radius.circular(11),
                                            ),
                                        borderSide: const BorderSide(
                                          color: Color(0xFFD9DEE3),
                                        ),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius:
                                            const BorderRadius.horizontal(
                                              right: Radius.circular(11),
                                            ),
                                        borderSide: const BorderSide(
                                          color: Color(0xFFD9DEE3),
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius:
                                            const BorderRadius.horizontal(
                                              right: Radius.circular(11),
                                            ),
                                        borderSide: const BorderSide(
                                          color: primaryColor,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : () => _sendOtp(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryColor,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: primaryColor
                                      .withValues(alpha: 0.5),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        height: 22,
                                        width: 22,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Send OTP',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          SizedBox(width: 8),
                                          Icon(Icons.arrow_forward, size: 18),
                                        ],
                                      ),
                              ),
                            ),
                            const SizedBox(height: 13),
                            const Row(
                              children: [
                                Expanded(
                                  child: Divider(
                                    height: 1,
                                    color: Color(0xFFD9DEE3),
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 12),
                                  child: Text(
                                    'OR',
                                    style: TextStyle(
                                      color: Colors.black54,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Divider(
                                    height: 1,
                                    color: Color(0xFFD9DEE3),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.call, color: primaryColor, size: 18),
                                SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'We will send a 6-digit OTP to verify your mobile number',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.4,
                                      color: Color(0xFF8A9299),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            if (_phoneVerified && !_needsName) ...[
                              if (_completionInProgress)
                                const Center(
                                  child: CircularProgressIndicator(
                                    color: primaryColor,
                                  ),
                                )
                              else
                                SizedBox(
                                  height: 54,
                                  child: ElevatedButton(
                                    onPressed: _completeSignIn,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: primaryColor,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text('Retry profile loading'),
                                  ),
                                ),
                            ],
                            if (_needsName) ...[
                              TextField(
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                enabled: !_isVerifying,
                                decoration: InputDecoration(
                                  labelText: 'Name *',
                                  hintText: 'Enter your name',
                                  prefixIcon: const Icon(
                                    Icons.person_outline,
                                    color: primaryColor,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(11),
                                    borderSide: const BorderSide(
                                      color: primaryColor,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                                onChanged: (_) {
                                  if (_errorMessage.isNotEmpty) {
                                    setState(() => _errorMessage = '');
                                  }
                                },
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                height: 54,
                                child: ElevatedButton(
                                  onPressed: _isVerifying
                                      ? null
                                      : () {
                                          if (_nameController.text
                                              .trim()
                                              .isEmpty) {
                                            _showError(
                                              'Please enter your name.',
                                            );
                                          } else {
                                            _completeSignIn();
                                          }
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Continue',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            if (!_needsName && !_phoneVerified) ...[
                              const Text(
                                '6-digit OTP',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 9),

                              TextField(
                                controller: _otpController,
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                autofocus: true,
                                decoration: InputDecoration(
                                  hintText: 'Enter OTP',
                                  counterText: '',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                    color: primaryColor,
                                  ),
                                  filled: true,
                                  fillColor: backgroundColor,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 17,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: primaryColor,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              SizedBox(
                                height: 54,
                                child: ElevatedButton(
                                  onPressed: _isVerifying ? null : _verifyOtp,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: _isVerifying
                                      ? const SizedBox(
                                          height: 22,
                                          width: 22,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text(
                                          'Verify OTP',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),

                              const SizedBox(height: 20),

                              Center(
                                child: _resendSeconds > 0
                                    ? Text(
                                        'Resend OTP in $_resendSeconds seconds',
                                        style: const TextStyle(
                                          color: Colors.black54,
                                          fontSize: 13,
                                        ),
                                      )
                                    : TextButton(
                                        onPressed: _isResending
                                            ? null
                                            : () => _sendOtp(resend: true),
                                        child: _isResending
                                            ? const Text('Sending...')
                                            : const Text(
                                                'Resend OTP',
                                                style: TextStyle(
                                                  color: primaryColor,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                      ),
                              ),

                              Center(
                                child: TextButton(
                                  onPressed: _isVerifying
                                      ? null
                                      : _changeMobileNumber,
                                  child: const Text(
                                    'Change mobile number',
                                    style: TextStyle(color: Colors.black54),
                                  ),
                                ),
                              ),
                            ],
                          ],

                          if (_errorMessage.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.07),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _errorMessage,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
