import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:memoir/controllers/encryptor.dart';
import 'package:memoir/extensions.dart';
import 'package:memoir/views/sheets/widgets/sheet.dart';
import 'package:memoir/views/widgets/retro_chrome.dart';

/// Prompts for a backup passphrase during `.bin` export or restore.
///
/// On export (`isExport: true`), lets the user choose between verifying their
/// **Master Password** or entering a **custom passphrase** (with confirmation).
/// On restore (`isExport: false`), prompts for the passphrase used at export.
class BackupPassphraseSheet extends StatefulWidget {
  /// Whether this sheet is encrypting a new backup (`true`) or decrypting (`false`)
  final bool isExport;

  const BackupPassphraseSheet({super.key, required this.isExport});

  @override
  State<BackupPassphraseSheet> createState() => _BackupPassphraseSheetState();
}

class _BackupPassphraseSheetState extends State<BackupPassphraseSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey();
  final TextEditingController _passphraseCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  bool _useMasterPassword = true;
  bool _obscurePassphrase = true;
  bool _obscureConfirm = true;
  bool _verifying = false;
  String? _authError;

  @override
  void dispose() {
    _passphraseCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  String? _validatePassphrase(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    if (widget.isExport && !_useMasterPassword && value.trim().length < 6) {
      return 'Use at least 6 characters';
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value == null || value.isEmpty) return 'Required';
    if (value != _passphraseCtrl.text) return 'Passphrases do not match';
    return null;
  }

  Future<void> _submit() async {
    if (_verifying) return;
    setState(() => _authError = null);

    if (!_formKey.currentState!.validate()) return;

    final String entered = _passphraseCtrl.text.trim();
    if (widget.isExport && _useMasterPassword) {
      setState(() => _verifying = true);
      final bool valid = await Encryptor.verifyMasterPassword(entered);
      if (!mounted) return;
      setState(() => _verifying = false);

      if (!valid) {
        setState(() => _authError = 'Incorrect Master Password');
        return;
      }
    }

    context.navigator.pop(entered);
  }

  @override
  Widget build(BuildContext context) {
    return Sheet(
      children: [
        Row(
          children: [
            RetroSquareIconButton(
              tooltip: 'Cancel',
              onPressed: _verifying ? null : () => context.navigator.pop(),
              icon: const FaIcon(FontAwesomeIcons.xmark, size: 16),
            ),
            Expanded(
              child: Text(
                widget.isExport ? 'Protect Backup' : 'Unlock Backup',
                textAlign: TextAlign.center,
                style: context.textTheme.titleSmall,
              ),
            ),
            RetroSquareIconButton(
              tooltip: widget.isExport ? 'Export' : 'Restore',
              backgroundColor: context.colorScheme.primary,
              borderColor: context.colorScheme.primary,
              onPressed: _verifying ? null : _submit,
              icon: FaIcon(
                FontAwesomeIcons.check,
                size: 16,
                color: context.colorScheme.onPrimary,
              ),
            ),
          ],
        ),
        const Gap(14),
        if (widget.isExport) ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment<bool>(
                value: true,
                label: Text('Master Password'),
                icon: FaIcon(FontAwesomeIcons.key, size: 14),
              ),
              ButtonSegment<bool>(
                value: false,
                label: Text('Custom'),
                icon: FaIcon(FontAwesomeIcons.lock, size: 14),
              ),
            ],
            selected: {_useMasterPassword},
            onSelectionChanged:
                _verifying
                    ? null
                    : (selection) {
                      setState(() {
                        _useMasterPassword = selection.first;
                        _authError = null;
                        _passphraseCtrl.clear();
                        _confirmCtrl.clear();
                      });
                    },
          ),
          const Gap(12),
        ],
        Text(
          widget.isExport
              ? (_useMasterPassword
                  ? 'Confirm your Master Password to encrypt this backup with Argon2id + AES-256-GCM.'
                  : 'Choose a custom passphrase for this backup. Do not forget it — backups cannot be recovered without it.')
              : 'Enter the Master Password or custom passphrase used when this backup was created.',
          style: context.textTheme.bodySmall?.copyWith(
            color: context.colorScheme.onSurfaceVariant,
          ),
        ),
        const Gap(14),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _passphraseCtrl,
                autofocus: true,
                obscureText: _obscurePassphrase,
                validator: _validatePassphrase,
                onChanged: (_) {
                  if (_authError != null) setState(() => _authError = null);
                },
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText:
                      widget.isExport
                          ? (_useMasterPassword
                              ? 'Master Password'
                              : 'Backup Passphrase')
                          : 'Backup Passphrase',
                  errorText: _authError,
                  suffixIcon: IconButton(
                    tooltip: _obscurePassphrase ? 'Show' : 'Hide',
                    onPressed:
                        () => setState(
                          () => _obscurePassphrase = !_obscurePassphrase,
                        ),
                    icon: FaIcon(
                      _obscurePassphrase
                          ? FontAwesomeIcons.solidEyeSlash
                          : FontAwesomeIcons.solidEye,
                      size: 16,
                    ),
                  ),
                ),
              ),
              if (widget.isExport && !_useMasterPassword) ...[
                const Gap(12),
                TextFormField(
                  controller: _confirmCtrl,
                  obscureText: _obscureConfirm,
                  validator: _validateConfirm,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'Confirm Passphrase',
                    suffixIcon: IconButton(
                      tooltip: _obscureConfirm ? 'Show' : 'Hide',
                      onPressed:
                          () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                      icon: FaIcon(
                        _obscureConfirm
                            ? FontAwesomeIcons.solidEyeSlash
                            : FontAwesomeIcons.solidEye,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const Gap(18),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _verifying ? null : _submit,
            child: Text(
              _verifying
                  ? 'Verifying...'
                  : (widget.isExport ? 'Create Backup' : 'Decrypt & Restore'),
            ),
          ),
        ),
        const Gap(8),
      ],
    );
  }
}
