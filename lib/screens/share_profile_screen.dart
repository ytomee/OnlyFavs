import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../models/user_profile.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_nav_bar.dart';
import '../widgets/primary_button.dart';
import '../widgets/profile_avatar.dart';

class ShareProfileScreen extends StatefulWidget {
  final UserProfile profile;
  final ValueChanged<int> onTabSelected;

  const ShareProfileScreen({
    super.key,
    required this.profile,
    required this.onTabSelected,
  });

  @override
  State<ShareProfileScreen> createState() => _ShareProfileScreenState();
}

class _ShareProfileScreenState extends State<ShareProfileScreen> {
  final _qrKey = GlobalKey();
  bool _isSharing = false;

  String get _link => ProfileService.shareLink(widget.profile.id).toString();

  Future<void> _shareQr(BuildContext buttonContext) async {
    if (_isSharing) return;
    final button = buttonContext.findRenderObject() as RenderBox;
    final origin = button.localToGlobal(Offset.zero) & button.size;
    final qr =
        _qrKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    setState(() => _isSharing = true);
    try {
      final image = await qr.toImage(pixelRatio: 4);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (!mounted) return;
      if (bytes == null) {
        throw StateError('Não foi possível criar o código QR.');
      }
      await SharePlus.instance.share(
        ShareParams(
          text: _link,
          files: [
            XFile.fromData(
              bytes.buffer.asUint8List(
                bytes.offsetInBytes,
                bytes.lengthInBytes,
              ),
              mimeType: 'image/png',
            ),
          ],
          fileNameOverrides: ['onlyfavs-perfil.png'],
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) _showMessage('Não foi possível partilhar o código QR.');
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (mounted) _showMessage('Ligação copiada.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Partilhar perfil'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.black,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.fieldBackground,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      children: [
                        ProfileAvatar(image: profile.avatar, size: 64),
                        const SizedBox(height: 16),
                        Text(
                          profile.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          profile.handle,
                          style: const TextStyle(color: AppTheme.grey),
                        ),
                        const SizedBox(height: 16),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 240),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: RepaintBoundary(
                              key: _qrKey,
                              child: QrImageView(
                                data: _link,
                                padding: const EdgeInsets.all(26),
                                backgroundColor: Colors.white,
                                semanticsLabel:
                                    'Código QR do perfil de ${profile.name}',
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Lê o código QR para abrir o perfil.',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Builder(
                    builder: (buttonContext) => PrimaryButton(
                      text: 'Partilhar código QR',
                      onPressed: _isSharing
                          ? null
                          : () => _shareQr(buttonContext),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.lightRed,
                      foregroundColor: AppTheme.primaryRed,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _copyLink,
                    child: const Text('Copiar ligação do perfil'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: AppNavBar(
        currentIndex: AppNavBar.profileIndex,
        onTap: (index) {
          Navigator.pop(context);
          widget.onTabSelected(index);
        },
      ),
    );
  }
}
