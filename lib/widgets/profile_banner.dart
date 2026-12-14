import 'dart:typed_data';

import 'package:flutter/material.dart';

class ProfileBanner extends StatelessWidget {
  const ProfileBanner({super.key, required this.image});

  final Uint8List? image;

  @override
  Widget build(BuildContext context) {
    final bytes = image;
    final fallback = Image.asset(
      'assets/images/banner.jpg',
      width: double.infinity,
      fit: BoxFit.cover,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 3,
        child: bytes == null
            ? fallback
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
