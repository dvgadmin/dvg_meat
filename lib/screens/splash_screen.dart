import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'home_page.dart';
import 'mobile_login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const double _sceneWidth = 1672;
  static const double _sceneHeight = 942;
  static const String _logoAsset =
      'assets/images/dvg-nexora-logo-transparent.png';
  final bool _keepSplashVisibleForTesting = false;

  late final AnimationController _controller;
  late final Animation<double> _basketOpacity;
  late final Animation<double> _basketScale;
  late final Animation<double> _basketOffset;
  late final Animation<double> _dvgOpacity;
  late final Animation<double> _dvgOffset;
  late final Animation<double> _leafOpacity;
  late final Animation<double> _leafOffset;
  late final Animation<double> _leafRotation;
  late final Animation<double> _bikeOffset;
  late final Animation<double> _nexoraOpacity;
  late final Animation<double> _nexoraOffset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3900),
    );
    _basketOpacity = _opacity(0.04, 0.21);
    _basketScale = _tween(0.88, 1, 0.04, 0.21, Curves.easeOutBack);
    _basketOffset = _tween(28, 0, 0.04, 0.21, Curves.easeOutCubic);
    _dvgOpacity = _opacity(0.21, 0.40);
    _dvgOffset = _tween(-18, 0, 0.21, 0.40, Curves.easeOutCubic);
    _leafOpacity = _opacity(0.42, 0.61);
    _leafOffset = _tween(135, 0, 0.42, 0.61, Curves.easeOutCubic);
    _leafRotation = _tween(0.21, 0, 0.42, 0.61, Curves.easeOutCubic);
    _bikeOffset = _tween(-1600, 120, 0.40, 0.85, Curves.easeOutCubic);
    _nexoraOpacity = _opacity(0.81, 1);
    _nexoraOffset = _tween(12, 0, 0.81, 1, Curves.easeOutCubic);
    _controller.forward();
    if (!_keepSplashVisibleForTesting) {
      unawaited(_openNextScreen());
    }
  }

  Animation<double> _opacity(double start, double end) => CurvedAnimation(
    parent: _controller,
    curve: Interval(start, end, curve: Curves.easeOut),
  );

  Animation<double> _tween(
    double begin,
    double end,
    double start,
    double finish,
    Curve curve,
  ) => Tween<double>(begin: begin, end: end).animate(
    CurvedAnimation(
      parent: _controller,
      curve: Interval(start, finish, curve: curve),
    ),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openNextScreen() async {
    final user = FirebaseAuth.instance.currentUser;
    final phoneNumber = user?.phoneNumber;
    if (phoneNumber == null) {
      await Future<void>.delayed(const Duration(milliseconds: 6000));
    }
    if (!mounted) return;

    final navigator = Navigator.of(context);
    Future<void> onVerified(
      String mobileNumber,
      String customerName,
      bool isNewCustomer,
    ) async {
      navigator.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => HomePage(
            mobileNumber: mobileNumber,
            initialCustomerName: customerName,
            isNewCustomer: isNewCustomer,
          ),
        ),
        (_) => false,
      );
    }

    Widget nextScreen;
    if (phoneNumber == null) {
      nextScreen = MobileLoginScreen(onVerified: onVerified);
    } else {
      final customerId = phoneNumber.replaceFirst(RegExp(r'^\+91'), '');
      try {
        final customer = await FirebaseFirestore.instance
            .collection('CustomerDetails')
            .doc(customerId)
            .get();
        if (!mounted) return;
        if (customer.exists) {
          nextScreen = HomePage(
            mobileNumber: phoneNumber,
            initialCustomerName: customer.data()?['Name']?.toString(),
          );
        } else {
          nextScreen = MobileLoginScreen(
            onVerified: onVerified,
            resumeAuthenticatedSession: true,
          );
        }
      } catch (_) {
        nextScreen = MobileLoginScreen(
          onVerified: onVerified,
          resumeAuthenticatedSession: true,
        );
      }
    }

    if (!mounted) return;
    navigator.pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
        transitionDuration: const Duration(milliseconds: 450),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  Widget _logoLayer({
    required CustomClipper<Path> clipper,
    required Animation<double> opacity,
    required Alignment transformAlignment,
    Animation<double>? horizontalOffset,
    Animation<double>? verticalOffset,
    Animation<double>? scale,
    Animation<double>? rotation,
  }) {
    return Positioned.fill(
      child: ClipPath(
        clipper: clipper,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) => Opacity(
            opacity: opacity.value,
            child: Transform.translate(
              offset: Offset(
                horizontalOffset?.value ?? 0,
                verticalOffset?.value ?? 0,
              ),
              child: Transform.rotate(
                angle: rotation?.value ?? 0,
                alignment: transformAlignment,
                child: Transform.scale(
                  scale: scale?.value ?? 1,
                  alignment: transformAlignment,
                  child: child,
                ),
              ),
            ),
          ),
          child: Image.asset(
            _logoAsset,
            width: _sceneWidth,
            height: _sceneHeight,
            fit: BoxFit.fill,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF063B24),
      body: Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: _sceneWidth,
            height: _sceneHeight,
            child: Stack(
              children: [
                _logoLayer(
                  clipper: _BasketClipper(),
                  opacity: _basketOpacity,
                  transformAlignment: const Alignment(-0.53, -0.09),
                  verticalOffset: _basketOffset,
                  scale: _basketScale,
                ),
                _logoLayer(
                  clipper: _DvgClipper(),
                  opacity: _dvgOpacity,
                  transformAlignment: const Alignment(-0.02, -0.09),
                  horizontalOffset: _dvgOffset,
                ),
                _logoLayer(
                  clipper: _LeafClipper(),
                  opacity: _leafOpacity,
                  transformAlignment: const Alignment(0.21, -0.27),
                  horizontalOffset: _leafOffset,
                  rotation: _leafRotation,
                ),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(_bikeOffset.value, 0),
                      child: child,
                    ),
                    child: CustomPaint(painter: _DeliveryBikePainter()),
                  ),
                ),
                _logoLayer(
                  clipper: _NexoraClipper(),
                  opacity: _nexoraOpacity,
                  transformAlignment: const Alignment(0, 0.32),
                  verticalOffset: _nexoraOffset,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BasketClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()..addRect(Rect.fromLTWH(250, 285, 285, 290));

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _DvgClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()..fillType = PathFillType.evenOdd;
    path.addRect(const Rect.fromLTRB(535, 285, 1340, 575));
    path.addPath(_leafPath(), Offset.zero);
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _LeafClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _leafPath();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _NexoraClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()..addRect(Rect.fromLTWH(245, 582, 1190, 78));

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

Path _leafPath() => Path()
  ..moveTo(920, 420)
  ..cubicTo(932, 363, 970, 293, 1025, 272)
  ..cubicTo(1048, 263, 1075, 260, 1102, 264)
  ..cubicTo(1090, 326, 1058, 375, 1013, 402)
  ..cubicTo(985, 418, 951, 424, 920, 420)
  ..close();

class _DeliveryBikePainter extends CustomPainter {
  static const Color _lime = Color(0xFFC6EE2D);
  static const Color _cream = Color(0xFFF6F0DC);
  static const Color _green = Color(0xFF073B25);
  static const Color _coral = Color(0xFFF06D59);

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    fill.color = _lime;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1400, 411, 78, 58),
        const Radius.circular(8),
      ),
      fill,
    );
    stroke
      ..color = _green
      ..strokeWidth = 5;
    canvas.drawLine(const Offset(1412, 425), const Offset(1466, 425), stroke);
    canvas.drawLine(const Offset(1412, 435), const Offset(1454, 435), stroke);
    stroke
      ..color = _cream
      ..strokeWidth = 7;
    canvas.drawLine(const Offset(1395, 470), const Offset(1485, 470), stroke);

    fill.color = _green;
    for (final center in [const Offset(1398, 522), const Offset(1512, 522)]) {
      stroke
        ..color = _cream
        ..strokeWidth = 7;
      canvas.drawCircle(center, 25, fill);
      canvas.drawCircle(center, 25, stroke);
      fill.color = _lime;
      canvas.drawCircle(center, 7, fill);
      fill.color = _green;
    }

    final frame = Path()
      ..moveTo(1398, 511)
      ..lineTo(1423, 482)
      ..lineTo(1472, 482)
      ..lineTo(1496, 511)
      ..lineTo(1450, 511)
      ..lineTo(1421, 498)
      ..lineTo(1404, 511)
      ..moveTo(1467, 482)
      ..lineTo(1492, 453)
      ..lineTo(1512, 454)
      ..moveTo(1482, 452)
      ..lineTo(1515, 452)
      ..moveTo(1482, 457)
      ..lineTo(1462, 483)
      ..moveTo(1490, 457)
      ..lineTo(1510, 489);
    stroke
      ..color = _lime
      ..strokeWidth = 10;
    canvas.drawPath(frame, stroke);

    fill.color = _cream;
    canvas.drawPath(
      Path()
        ..moveTo(1424, 480)
        ..lineTo(1462, 480)
        ..lineTo(1477, 493)
        ..lineTo(1439, 493)
        ..close(),
      fill,
    );
    fill.color = _coral;
    canvas.drawCircle(const Offset(1495, 440), 14, fill);
    stroke
      ..color = _coral
      ..strokeWidth = 6;
    canvas.drawLine(const Offset(1347, 466), const Offset(1375, 466), stroke);
    canvas.drawLine(const Offset(1335, 482), const Offset(1360, 482), stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
