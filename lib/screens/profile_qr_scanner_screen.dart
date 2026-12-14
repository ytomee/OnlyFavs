import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../services/profile_service.dart';

class ProfileQrScannerScreen extends StatefulWidget {
  const ProfileQrScannerScreen({super.key});

  @override
  State<ProfileQrScannerScreen> createState() => _ProfileQrScannerScreenState();
}

class _ProfileQrScannerScreenState extends State<ProfileQrScannerScreen> {
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  late final AppLifecycleListener _lifecycle;
  bool _hasResult = false;
  bool _invalidCode = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (_camera.value.hasCameraPermission && !_hasResult) {
          unawaited(_camera.start());
        }
      },
      onInactive: () {
        if (_camera.value.hasCameraPermission) unawaited(_camera.stop());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_camera.dispose());
    super.dispose();
  }

  void _read(BarcodeCapture capture) {
    if (!mounted || _hasResult || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    for (final barcode in capture.barcodes) {
      if (barcode.format != BarcodeFormat.qrCode) continue;
      final id = ProfileService.sharedProfileId(barcode.rawValue ?? '');
      if (id == null) continue;
      _hasResult = true;
      unawaited(_camera.stop());
      Navigator.pop(context, id);
      return;
    }
    if (!_invalidCode) setState(() => _invalidCode = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ler QR Code')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: MobileScanner(
                controller: _camera,
                onDetect: _read,
                errorBuilder: (context, error) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      error.errorCode == MobileScannerErrorCode.permissionDenied
                          ? 'Permite o acesso à câmara nas definições do dispositivo.'
                          : 'A câmara está indisponível neste dispositivo.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                overlayBuilder: (context, constraints) {
                  final size = constraints.biggest.shortestSide * 0.62;
                  return Center(
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Semantics(
                liveRegion: _invalidCode,
                child: Text(
                  _invalidCode
                      ? 'Usa um código QR de partilha de perfil do OnlyFavs.'
                      : 'Aponta a câmara para o código QR de um perfil do OnlyFavs.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
