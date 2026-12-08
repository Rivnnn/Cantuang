import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';

class UpdateBalanceSnapshotDialog extends ConsumerStatefulWidget {
  final FundingSource source;
  final int currentBalance;

  const UpdateBalanceSnapshotDialog({
    super.key,
    required this.source,
    required this.currentBalance,
  });

  @override
  ConsumerState<UpdateBalanceSnapshotDialog> createState() =>
      _UpdateBalanceSnapshotDialogState();
}

class _UpdateBalanceSnapshotDialogState
    extends ConsumerState<UpdateBalanceSnapshotDialog> {
  late TextEditingController _balanceController;
  late int _enteredBalance;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _enteredBalance = widget.currentBalance;
    _balanceController = TextEditingController(
      text: RupiahFormatter.formatNumberOnly(widget.currentBalance),
    );
  }

  @override
  void dispose() {
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _saveSnapshot() async {
    setState(() => _isSaving = true);
    try {
      await ref.read(fundingSourceActionsProvider).recordBalanceSnapshot(
        sourceId: widget.source.id,
        newBalance: _enteredBalance,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memperbarui saldo: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final diff = _enteredBalance - widget.currentBalance;
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text('Perbarui Saldo: ${widget.source.name}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Saldo tercatat sebelumnya: ${RupiahFormatter.format(widget.currentBalance)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _balanceController,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Saldo Terbaru (Rp)',
              prefixText: 'Rp',
              border: OutlineInputBorder(),
            ),
            onChanged: (raw) {
              final val = RupiahFormatter.parseDigitsOnly(raw);
              final formatted = RupiahFormatter.formatNumberOnly(val);
              setState(() => _enteredBalance = val);
              if (formatted != raw) {
                _balanceController.value = TextEditingValue(
                  text: formatted,
                  selection: TextSelection.collapsed(offset: formatted.length),
                );
              }
            },
          ),
          const SizedBox(height: 10),
          Text(
            diff == 0
                ? 'Tidak ada perubahan saldo.'
                : diff > 0
                ? 'Perubahan: +${RupiahFormatter.format(diff)}'
                : 'Perubahan: -${RupiahFormatter.format(diff.abs())}',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: diff == 0
                  ? colorScheme.onSurfaceVariant
                  : diff > 0
                  ? colorScheme.primary
                  : colorScheme.error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _saveSnapshot,
          child: const Text('Simpan Snapshot'),
        ),
      ],
    );
  }
}