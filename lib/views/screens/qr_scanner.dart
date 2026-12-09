import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';

/// To Scan Public Key from QR Code
///
/// Pops the page when the scanned data
class QRScannerPage extends StatefulWidget {
  const QRScannerPage({super.key});

  @override
  State<QRScannerPage> createState() => _QRScannerPageState();
}

class _QRScannerPageState extends State<QRScannerPage> {
  /// QRView Key
  final GlobalKey _key = GlobalKey();

  /// Controller for QRView
  QRViewController? _controller;

  /// Whether the Flash is ON or OFF
  bool _flashOn = false;

  @override
  void dispose() {
    _controller?.dispose();

    super.dispose();
  }

  /// Sets the QRViewController when QRView is created
  ///
  /// Listens for the first data scanned then pops the page with the value
  void _onQRViewCreated(QRViewController controller) {
    setState(() => _controller = controller);

    _controller?.scannedDataStream.first.then((data) {
      if (!mounted) return;
      context.navigator.pop(data.code);
    });
  }

  /// Turns on the flash if it is off
  void _turnOnFlash() {
    if (!_flashOn) {
      _controller?.toggleFlash().then((_) {
        setState(() => _flashOn = true);
      });
    }
  }

  /// Turns off the flash if it is on
  void _turnOffFlash() {
    if (_flashOn) {
      _controller?.toggleFlash().then((_) {
        setState(() => _flashOn = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        alignment: Alignment.center,
        children: [
          QRView(
            key: _key,
            onQRViewCreated: _onQRViewCreated,
            formatsAllowed: const [BarcodeFormat.qrcode],
            overlay: QrScannerOverlayShape(
              borderColor: context.colorScheme.primary,
              borderLength: 36,
              borderRadius: MemoirTokens.cardRadius,
              borderWidth: 4,
              cutOutSize: 280,
              overlayColor: context.colorScheme.surface.withValues(alpha: 0.78),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 96),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RetroSquareIconButton(
                    tooltip: "Cancel",
                    size: 48,
                    onPressed: context.navigator.pop,
                    icon: const FaIcon(FontAwesomeIcons.xmark, size: 18),
                  ),
                  const Gap(24),
                  GestureDetector(
                    onTapDown: (_) => _turnOnFlash(),
                    onTapUp: (_) => _turnOffFlash(),
                    onTapCancel: _turnOffFlash,
                    child: RetroSquareIconButton(
                      tooltip: "Hold for Flash",
                      size: 48,
                      borderColor:
                          _flashOn ? context.colorScheme.primary : null,
                      backgroundColor:
                          _flashOn
                              ? context.colorScheme.primary.withValues(
                                alpha: 0.16,
                              )
                              : null,
                      icon: FaIcon(
                        FontAwesomeIcons.boltLightning,
                        size: 18,
                        color:
                            _flashOn
                                ? context.colorScheme.primary
                                : context.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
