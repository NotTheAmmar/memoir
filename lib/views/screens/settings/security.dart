import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/app/theme.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/models/assets.dart';
import 'package:memoir/services/local_authenticator.dart';
import 'package:memoir/services/user_preferences.dart';
import 'package:memoir/views/screens/settings/widgets/expansion_list_tile.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Security Settings
class SecuritySettings extends StatefulWidget {
  const SecuritySettings({super.key});

  @override
  State<SecuritySettings> createState() => _SecuritySettingsState();
}

class _SecuritySettingsState extends State<SecuritySettings> {
  /// To Control App Lock Tile Expansion
  final ExpansibleController _ctrl = ExpansibleController();

  /// Updates App Lock preference through [Switch] and expands or collapses the tile based on new value
  ///
  /// It authenticates first before enabling app lock
  void _toggleAppLock(bool value) async {
    if (value) {
      final bool result = await LocalAuthenticator.authenticate();

      if (!result || !mounted) return;
    }

    if (!mounted) return;
    setState(() => UserPreferences.appLock = value);

    if (_ctrl.isExpanded) {
      _ctrl.collapse();
    } else {
      _ctrl.expand();
    }
  }

  /// Updates fingerprint only authentication preference
  void _toggleFingerprintOnly(bool value) {
    setState(() => UserPreferences.fingerprintOnly = value);
  }

  /// Copies Public Key to CLipboard
  void _copyPublicKey() {
    final Future<void> result = Clipboard.setData(
      ClipboardData(text: UserPreferences.publicKey),
    );

    result.then((_) {
      if (!mounted) return;
      context.messenger.showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          showCloseIcon: true,
          content: Text("Copied to Clipboard"),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Security")),
      body: RetroBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            const RetroSectionHeader("Device Authentication"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Theme(
                data: context.theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  controller: _ctrl,
                  enableFeedback: true,
                  enabled: false,
                  initiallyExpanded: UserPreferences.appLock,
                  title: const Text("App Lock"),
                  subtitle: Text(
                    "Locks the app with device biometrics",
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: Switch(
                    value: UserPreferences.appLock,
                    // disables the switch when user can't authenticate
                    onChanged:
                        LocalAuthenticator.canAuthenticate
                            ? _toggleAppLock
                            : null,
                  ),
                  children: [
                    const Divider(),
                    SwitchListTile(
                      value: UserPreferences.fingerprintOnly,
                      // disables the switch when user does not have fingerprint
                      onChanged:
                          LocalAuthenticator.hasFingerprint
                              ? _toggleFingerprintOnly
                              : null,
                      title: const Text("Fingerprint Only"),
                      subtitle: const Text(
                        "Only use fingerprint to unlock the app",
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Gap(20),
            const RetroSectionHeader("Legacy RSA Identity"),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionListTile(
                title: "Public Key",
                subtitle:
                    "Legacy backups encrypted with this key can only be imported by this device",
                children: [
                  const Gap(8),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(
                          MemoirTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: context.colorScheme.outlineVariant,
                          width: 1,
                        ),
                      ),
                      child: QrImageView(
                        data: UserPreferences.publicKey,
                        backgroundColor: Colors.white,
                        dataModuleStyle: const QrDataModuleStyle(
                          color: MemoirTokens.lightInk,
                          dataModuleShape: QrDataModuleShape.square,
                        ),
                        eyeStyle: const QrEyeStyle(
                          color: MemoirTokens.lightInk,
                          eyeShape: QrEyeShape.square,
                        ),
                        embeddedImage: const AssetImage(Assets.logo),
                        embeddedImageStyle: const QrEmbeddedImageStyle(
                          size: Size.fromRadius(28),
                        ),
                        gapless: false,
                        size: 220,
                      ),
                    ),
                  ),
                  const Gap(14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _copyPublicKey,
                      label: const Text("Copy Public Key"),
                      icon: const FaIcon(FontAwesomeIcons.solidCopy, size: 16),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
