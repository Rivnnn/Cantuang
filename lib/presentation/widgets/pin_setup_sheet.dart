import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/domain/services/pin_security_service.dart';
import 'package:catat_uang/presentation/providers/security_provider.dart';

enum PinSheetMode {
  create,
  change,
  disable,
}

class PinSetupSheet extends ConsumerStatefulWidget {
  final PinSheetMode mode;

  const PinSetupSheet({
    super.key,
    required this.mode,
  });

  @override
  ConsumerState<PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends ConsumerState<PinSetupSheet> {
  final TextEditingController _oldPinController = TextEditingController();
  final TextEditingController _newPinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();
  final PinSecurityService _securityService = const PinSecurityService();
  bool _isSaving = false;

  @override
  void dispose() {
    _oldPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  String get _title {
    switch (widget.mode) {
      case PinSheetMode.create:
        return 'Aktifkan Kunci PIN (4–6 Digit)';
      case PinSheetMode.change:
        return 'Ubah Kunci PIN';
      case PinSheetMode.disable:
        return 'Nonaktifkan Kunci PIN';
    }
  }

  Future<void> _submit() async {
    final notifier = ref.read(appSecurityProvider.notifier);

    if (widget.mode == PinSheetMode.disable) {
      final currentPin = _oldPinController.text.trim();
      setState(() => _isSaving = true);
      final ok = await notifier.disablePinWithVerification(currentPin);
      if (!mounted) return;
      setState(() => _isSaving = false);

      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PIN saat ini tidak cocok.')),
        );
        return;
      }
      Navigator.of(context).pop('Kunci PIN dinonaktifkan');
      return;
    }

    final newPin = _newPinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    final validation = _securityService.validatePinFormat(newPin);
    if (!validation.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(validation.errorMessage!)),
      );
      return;
    }

    if (newPin != confirmPin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konfirmasi PIN baru tidak sama.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    if (widget.mode == PinSheetMode.create) {
      await notifier.enableNewPin(newPin);
      if (!mounted) return;
      setState(() => _isSaving = false);
      Navigator.of(context).pop('Kunci PIN ${newPin.length} digit diaktifkan');
      return;
    }

    // Mode change
    final oldPin = _oldPinController.text.trim();
    final changed = await notifier.changePin(oldPin: oldPin, newPin: newPin);
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!changed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN lama yang dimasukkan salah.')),
      );
      return;
    }

    Navigator.of(context).pop('Kunci PIN berhasil diperbarui');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.mode == PinSheetMode.disable
                  ? 'Masukkan PIN Anda saat ini untuk menonaktifkan layar kunci.'
                  : 'Gunakan 4 sampai 6 digit angka. PIN disimpan dalam bentuk hash aman PBKDF2.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            if (widget.mode == PinSheetMode.change ||
                widget.mode == PinSheetMode.disable) ...[
              TextField(
                controller: _oldPinController,
                autofocus: true,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'PIN Saat Ini',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (widget.mode != PinSheetMode.disable) ...[
              TextField(
                controller: _newPinController,
                autofocus: widget.mode == PinSheetMode.create,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'PIN Baru (4–6 digit)',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPinController,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Ulangi PIN Baru',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: Icon(
                  widget.mode == PinSheetMode.disable
                      ? Icons.lock_open
                      : Icons.lock_outline,
                ),
                label: Text(
                  widget.mode == PinSheetMode.disable
                      ? 'Nonaktifkan PIN'
                      : 'Simpan PIN',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}