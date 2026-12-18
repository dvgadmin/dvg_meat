import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

class AppBackground extends StatefulWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground> {
  late final Future<String> _imageUrl;

  @override
  void initState() {
    super.initState();
    _imageUrl = FirebaseStorage.instance
        .refFromURL(
          'gs://dvgmeat.firebasestorage.app/Background/FreshAquaSplashGradient.png',
        )
        .getDownloadURL();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        FutureBuilder<String>(
          future: _imageUrl,
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              return Image.network(
                snapshot.data!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const ColoredBox(color: Color(0xFFF2F7F1)),
              );
            }
            return const ColoredBox(color: Color(0xFFF2F7F1));
          },
        ),
        widget.child,
      ],
    );
  }
}
