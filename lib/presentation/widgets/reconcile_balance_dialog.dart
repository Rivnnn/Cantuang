import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/presentation/providers/reconciliation_and_report_provider.dart';

class ReconcileBalanceDialog extends ConsumerStatefulWidget {
  final FundingSource source;
  final int recordedBalance;

  const ReconcileBalanceDialog({
    super.key,
    required this.source,
    required this.recordedBalance,
  });

  @override
  ConsumerState<ReconcileBalanceDialog> createState() =>
      _ReconcileBalanceDialogState();
}

class _ReconcileBalanceDialogState
    extends ConsumerState<ReconcileBalanceDialog> {
  late TextEditingController _actualController;
  final TextEditingController _noteController = TextEditingController();
  late int _actualBalance;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _actualBalance =
    widget.recordedBalance < 0 ? 0 : widget.recordedBalance;
    _actualController = TextEditingController(
      text: RupiahFormatter.formatNumberOnly(_actualBalance),
    );
  }

  @override
  void dispose() {
    _actualController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _isSaving = true);
    try {
      final diff = await ref
          .read(reconciliationActionsProvider)
          .reconcileSourceBalance(
        source: widget.source,
        recordedBalance: widget.recordedBalance,
        actualBalance: _actualBalance,
        customNote: _noteController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(diff);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memproses rekonsiliasi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final diff = _actualBalance - widget.recordedBalance;
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text('Rekonsiliasi: ${widget.source.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saldo tercatat di aplikasi:\n${RupiahFormatter.format(widget.recordedBalance)}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _actualController,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Saldo Nyata Saat Ini (Rp)',
                prefixText: 'Rp',
                border: OutlineInputBorder(),
              ),
              onChanged: (raw) {
                final val = RupiahFormatter.parseDigitsOnly(raw);
                final formatted = RupiahFormatter.formatNumberOnly(val);
                setState(() => _actualBalance = val);
                if (formatted != raw) {
                  _actualController.value = TextEditingValue(
                    text: formatted,
                    selection:
                    TextSelection.collapsed(offset: formatted.length),
                  );
                }
              },
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    diff == 0
                        ? 'Selisih: Rp0 (Saldo sudah sesuai)'
                        : diff > 0
                        ? 'Selisih: +${RupiahFormatter.format(diff)}'
                        : 'Selisih: -${RupiahFormatter.format(diff.abs())}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: diff == 0
                          ? colorScheme.onSurfaceVariant
                          : diff > 0
                          ? colorScheme.primary
                          : colorScheme.error,
                    ),
                  ),
                  if (diff != 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Akan dibuat 1 transaksi penyesuaian berkategori "Tidak tercatat" agar saldo aplikasi sama dengan saldo nyata.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (diff != 0) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  labelText: 'Catatan Penyesuaian (opsional)',
                  hintText: 'Contoh: Selisih uang kembalian tunai',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(null),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: Text(diff == 0 ? 'Tutup' : 'Sesuaikan Saldo'),
        ),
      ],
    );
  }
}