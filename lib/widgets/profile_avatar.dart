import 'dart:typed_data';

import 'package:flutter/material.dart';

class ProfileAvatar extends StatelessWidget {
  final Uint8List? image;
  final double size;

  const ProfileAvatar({super.key, required this.image, required this.size});

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset('assets/images/user.png', fit: BoxFit.cover);
    final bytes = image;
    return SizedBox.square(
      dimension: size,
      child: ClipOval(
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
