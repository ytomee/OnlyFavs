import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:fluentui_system_icons/fluentui_system_icons.dart';
import 'package:flutter/material.dart';

import '../models/user_profile.dart';

class ReservedPostContent extends StatelessWidget {
  const ReservedPostContent({
    super.key,
    this.profile,
    this.fallbackAvatar,
    this.purchaseButton,
  });

  final UserProfile? profile;
  final Uint8List? fallbackAvatar;
  final Widget? purchaseButton;

  @override
  Widget build(BuildContext context) {
    final banner = profile?.banner;
    final avatar = profile?.avatar ?? fallbackAvatar;
    const empty = SizedBox.expand();
    final avatarImage = avatar == null
        ? empty
        : Image.memory(
            avatar,
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => empty,
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const AspectRatio(aspectRatio: 3 / 2),
          const Positioned.fill(child: ColoredBox(color: Colors.black)),
          if (banner != null || avatar != null) ...[
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 24,
                  sigmaY: 24,
                  tileMode: TileMode.clamp,
                ),
                child: banner == null
                    ? avatarImage
                    : Image.memory(
                        banner,
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => avatarImage,
                      ),
              ),
            ),
            const Positioned.fill(child: ColoredBox(color: Color(0x99000000))),
          ],
          Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 250),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    FluentIcons.lock_closed_24_regular,
                    color: Colors.white,
                    size: 32,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Conteúdo reservado',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (purchaseButton case final button?) ...[
                    const SizedBox(height: 10),
                    button,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
