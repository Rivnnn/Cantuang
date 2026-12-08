import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/domain/entities/goal_entity.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';
import 'package:catat_uang/presentation/providers/goal_budget_provider.dart';

class GoalAllocateDialog extends ConsumerStatefulWidget {
  final GoalEntity goal;
  final int suggestedMonthly;

  const GoalAllocateDialog({
    super.key,
    required this.goal,
    required this.suggestedMonthly,
  });

  @override
  ConsumerState<GoalAllocateDialog> createState() => _GoalAllocateDialogState();
}

class _GoalAllocateDialogState extends ConsumerState<GoalAllocateDialog> {
  late TextEditingController _amountController;
  int? _selectedSourceId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final initialAmount = widget.suggestedMonthly > 0
        ? widget.suggestedMonthly
        : widget.goal.remainingAmount;
    _amountController = TextEditingController(
      text: initialAmount > 0
          ? RupiahFormatter.formatNumberOnly(initialAmount)
          : '',
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit(WalletSummary summary) async {
    if (_selectedSourceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih sumber dana terlebih dahulu.')),
      );
      return;
    }

    final amount = RupiahFormatter.parseDigitsOnly(_amountController.text);
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal alokasi harus lebih dari Rp0.')),
      );
      return;
    }

    final availableBalance = summary.balanceOf(_selectedSourceId!);
    if (amount > availableBalance) {
      final sourceName = summary.activeSources
          .firstWhere((s) => s.id == _selectedSourceId)
          .name;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saldo $sourceName (${RupiahFormatter.format(availableBalance)}) tidak mencukupi.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(goalBudgetActionsProvider).allocateToGoal(
        goalId: widget.goal.id,
        amount: amount,
        sourceId: _selectedSourceId,
        goalName: widget.goal.name,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mencatat alokasi: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final walletAsync = ref.watch(walletSummaryProvider);

    return walletAsync.when(
      loading: () => const AlertDialog(
        content: SizedBox(
          height: 96,
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
      error: (err, _) => AlertDialog(
        title: const Text('Gagal Memuat Sumber Dana'),
        content: Text('$err'),
      ),
      data: (summary) {
        final activeSources = summary.activeSources;
        if (_selectedSourceId == null && activeSources.isNotEmpty) {
          _selectedSourceId = activeSources.first.id;
        }

        return AlertDialog(
          title: Text('Tabung ke ${widget.goal.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dana diambil dari sumber dana yang dipilih dan otomatis tercatat ke Riwayat Transaksi.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                if (activeSources.isEmpty)
                  Text(
                    'Belum ada sumber dana aktif. Tambahkan sumber dana terlebih dahulu.',
                    style: TextStyle(color: colorScheme.error, fontSize: 13),
                  )
                else ...[
                  DropdownButtonFormField<int>(
                    initialValue: activeSources.any((s) => s.id == _selectedSourceId)
                        ? _selectedSourceId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Ambil dari Sumber Dana',
                    ),
                    items: activeSources.map((src) {
                      final bal = summary.balanceOf(src.id);
                      return DropdownMenuItem<int>(
                        value: src.id,
                        child: Text(
                          '${src.name} (${RupiahFormatter.format(bal)})',
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedSourceId = val),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amountController,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Nominal Alokasi (Rp)',
                      prefixText: 'Rp',
                    ),
                    onChanged: (raw) {
                      final val = RupiahFormatter.parseDigitsOnly(raw);
                      final formatted = RupiahFormatter.formatNumberOnly(val);
                      if (formatted != raw) {
                        _amountController.value = TextEditingValue(
                          text: formatted,
                          selection:
                          TextSelection.collapsed(offset: formatted.length),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed:
              _isSaving ? null : () => Navigator.of(context).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: (_isSaving || activeSources.isEmpty)
                  ? null
                  : () => _submit(summary),
              child: const Text('Simpan Alokasi'),
            ),
          ],
        );
      },
    );
  }
}