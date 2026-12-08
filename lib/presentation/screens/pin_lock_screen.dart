  import 'dart:async';
  import 'package:flutter/material.dart';
  import 'package:flutter_riverpod/flutter_riverpod.dart';
  import 'package:catat_uang/presentation/providers/security_provider.dart';

  class PinLockScreen extends ConsumerStatefulWidget {
    const PinLockScreen({super.key});

    @override
    ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
  }

  class _PinLockScreenState extends ConsumerState<PinLockScreen> {
    String _enteredPin = '';
    bool _isVerifying = false;
    Timer? _cooldownTimer;

    @override
    void initState() {
      super.initState();
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }

    @override
    void dispose() {
      _cooldownTimer?.cancel();
      super.dispose();
    }

    Future<void> _onDigitTap(String digit) async {
      if (_isVerifying) return;
      final securityState = ref.read(appSecurityProvider);
      if (securityState.isLockedOutAt(DateTime.now())) return;
      if (_enteredPin.length >= 6) return;

      final nextPin = '$_enteredPin$digit';
      setState(() => _enteredPin = nextPin);

      // Otomatis verifikasi saat mencapai panjang PIN tersimpan
      if (nextPin.length == securityState.pinLength) {
        await _verifyPin(nextPin);
      }
    }

    void _onBackspace() {
      if (_isVerifying || _enteredPin.isEmpty) return;
      setState(() {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      });
    }

    Future<void> _verifyPin(String candidate) async {
      if (candidate.length < 4) return;
      setState(() => _isVerifying = true);

      final ok =
      await ref.read(appSecurityProvider.notifier).unlockWithPin(candidate);

      if (!mounted) return;
      setState(() {
        _isVerifying = false;
        if (!ok) {
          _enteredPin = '';
        }
      });
    }

    @override
    Widget build(BuildContext context) {
      final securityState = ref.watch(appSecurityProvider);
      final colorScheme = Theme.of(context).colorScheme;
      final now = DateTime.now();
      final isLockedOut = securityState.isLockedOutAt(now);
      final lockoutSeconds = securityState.remainingLockoutSeconds(now);
      final targetLength = securityState.pinLength.clamp(4, 6);

      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(height: 12),

                // Header & Indikator PIN
                Column(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: colorScheme.primaryContainer,
                      child: Icon(
                        Icons.lock_outline,
                        size: 32,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'cantuang Terkunci',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Masukkan PIN $targetLength digit untuk membuka catatan keuangan Anda.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Indikator titik PIN
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List<Widget>.generate(targetLength, (idx) {
                        final filled = idx < _enteredPin.length;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: filled
                                ? colorScheme.primary
                                : Colors.transparent,
                            border: Border.all(
                              color: filled
                                  ? colorScheme.primary
                                  : colorScheme.outline,
                              width: 2,
                            ),
                          ),
                        );
                      }),
                    ),

                    const SizedBox(height: 16),

                    if (isLockedOut)
                      Text(
                        'Tunggu $lockoutSeconds detik sebelum mencoba kembali.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (securityState.errorMessage != null)
                      Text(
                        securityState.errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else
                      const SizedBox(height: 20),
                  ],
                ),

                // Keypad Numerik 0-9
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Column(
                    children: [
                      for (final row in const [
                        ['1', '2', '3'],
                        ['4', '5', '6'],
                        ['7', '8', '9'],
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: row
                                .map(
                                  (d) => _KeypadButton(
                                label: d,
                                onPressed: isLockedOut
                                    ? null
                                    : () => _onDigitTap(d),
                              ),
                            )
                                .toList(),
                          ),
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _KeypadIconButton(
                            tooltip: 'Hapus',
                            icon: Icons.backspace_outlined,
                            onPressed:
                            (_enteredPin.isEmpty || isLockedOut)
                                ? null
                                : _onBackspace,
                          ),
                          _KeypadButton(
                            label: '0',
                            onPressed:
                            isLockedOut ? null : () => _onDigitTap('0'),
                          ),
                          _KeypadIconButton(
                            tooltip: 'Buka',
                            icon: Icons.check_circle_outline,
                            onPressed:
                            (_enteredPin.length < 4 || isLockedOut)
                                ? null
                                : () => _verifyPin(_enteredPin),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      );
    }
  }

  class _KeypadButton extends StatelessWidget {
    final String label;
    final VoidCallback? onPressed;

    const _KeypadButton({
      required this.label,
      required this.onPressed,
    });

    @override
    Widget build(BuildContext context) {
      final colorScheme = Theme.of(context).colorScheme;
      return SizedBox(
        width: 72,
        height: 72,
        child: FilledButton.tonal(
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            backgroundColor: colorScheme.surfaceContainerHighest,
          ),
          onPressed: onPressed,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
    }
  }

  class _KeypadIconButton extends StatelessWidget {
    final String tooltip;
    final IconData icon;
    final VoidCallback? onPressed;

    const _KeypadIconButton({
      required this.tooltip,
      required this.icon,
      required this.onPressed,
    });

    @override
    Widget build(BuildContext context) {
      return SizedBox(
        width: 72,
        height: 72,
        child: IconButton(
          tooltip: tooltip,
          iconSize: 28,
          onPressed: onPressed,
          icon: Icon(icon),
        ),
      );
    }
  }