import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/routes.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Gives user two ways to give a Public Key via
/// 1. QR Code
/// 2. Clipboard
///
/// Pops the received key from the chosen method
class PublicKeyScannerSheet extends StatelessWidget {
  const PublicKeyScannerSheet({super.key});

  /// Pushes [QRScannerPage] onto screen and Pops the received key
  void _scanFromQRCode(BuildContext context) {
    context.navigator.pushNamed(Routes.qrScanner).then((value) {
      if (!context.mounted) return;
      context.navigator.pop(value);
    });
  }

  /// Pops the data from clipboard
  Future<void> _pasteFromClipboard(BuildContext context) async {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);

    if (!context.mounted) return;
    context.messenger.showSnackBar(
      const SnackBar(
        duration: Duration(milliseconds: 300),
        showCloseIcon: true,
        content: Text("Pasted"),
      ),
    );

    context.navigator.pop(data?.text);
  }

  @override
  Widget build(BuildContext context) {
    return Sheet(
      children: [
        Row(
          children: [
            const SizedBox(width: 40),
            Expanded(
              child: Text(
                "Public Key",
                textAlign: TextAlign.center,
                style: context.textTheme.titleSmall,
              ),
            ),
            RetroSquareIconButton(
              tooltip: "Close",
              onPressed: context.navigator.pop,
              icon: const FaIcon(FontAwesomeIcons.xmark, size: 16),
            ),
          ],
        ),
        const Gap(18),
        Row(
          children: [
            Expanded(
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  borderRadius: BorderRadius.circular(MemoirTokens.cardRadius),
                  onTap: () => _scanFromQRCode(context),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                    child: Column(
                      children: [
                        FaIcon(FontAwesomeIcons.qrcode, size: 22),
                        Gap(12),
                        Text("Scan from\nQR code", textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Gap(12),
            Expanded(
              child: FutureBuilder<bool>(
                future: Clipboard.hasStrings(),
                initialData: false,
                builder: (context, snapshot) {
                  final bool hasStrings = snapshot.data ?? false;

                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(
                        MemoirTokens.cardRadius,
                      ),
                      onTap:
                          hasStrings
                              ? () => _pasteFromClipboard(context)
                              : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 12,
                        ),
                        child: Column(
                          children: [
                            FaIcon(
                              hasStrings
                                  ? FontAwesomeIcons.solidPaste
                                  : FontAwesomeIcons.paste,
                              size: 22,
                              color:
                                  hasStrings
                                      ? context.colorScheme.onSurface
                                      : context.colorScheme.onSurfaceVariant,
                            ),
                            const Gap(12),
                            Text(
                              "Paste from\nClipboard",
                              textAlign: TextAlign.center,
                              style: context.textTheme.bodyMedium?.copyWith(
                                color:
                                    hasStrings
                                        ? context.colorScheme.onSurface
                                        : context.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}
