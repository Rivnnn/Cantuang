import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/daos/budget_dao.dart';
import 'package:catat_uang/presentation/providers/goal_budget_provider.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';

class BudgetConfigSheet extends ConsumerStatefulWidget {
  final DateTime month;
  final BudgetPlanBundle bundle;

  const BudgetConfigSheet({
    super.key,
    required this.month,
    required this.bundle,
  });

  @override
  ConsumerState<BudgetConfigSheet> createState() => _BudgetConfigSheetState();
}

class _BudgetConfigSheetState extends ConsumerState<BudgetConfigSheet> {
  late TextEditingController _incomeController;
  late TextEditingController _kebutuhanController;
  late TextEditingController _keinginanController;
  late TextEditingController _tabunganController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _incomeController = TextEditingController(
      text: RupiahFormatter.formatNumberOnly(widget.bundle.plan.incomeReference),
    );
    _kebutuhanController = TextEditingController(
      text: widget.bundle.percentForGroup('kebutuhan').toString(),
    );
    _keinginanController = TextEditingController(
      text: widget.bundle.percentForGroup('keinginan').toString(),
    );
    _tabunganController = TextEditingController(
      text: widget.bundle.percentForGroup('tabungan').toString(),
    );
  }

  @override
  void dispose() {
    _incomeController.dispose();
    _kebutuhanController.dispose();
    _keinginanController.dispose();
    _tabunganController.dispose();
    super.dispose();
  }

  int get _kebPct => int.tryParse(_kebutuhanController.text) ?? 0;
  int get _keiPct => int.tryParse(_keinginanController.text) ?? 0;
  int get _tabPct => int.tryParse(_tabunganController.text) ?? 0;
  int get _totalPct => _kebPct + _keiPct + _tabPct;

  void _reset503020() {
    setState(() {
      _kebutuhanController.text = '50';
      _keinginanController.text = '30';
      _tabunganController.text = '20';
    });
  }

  Future<void> _submit() async {
    if (_totalPct != 100) {
      TopToast.showError(
        context,
        'Total persentase saat ini $_totalPct%. Harus tepat 100%.',
      );
      return;
    }

    final income = RupiahFormatter.parseDigitsOnly(_incomeController.text);
    setState(() => _isSaving = true);

    try {
      await ref.read(goalBudgetActionsProvider).updateBudgetPlan(
            month: widget.month,
            planId: widget.bundle.plan.id,
            incomeReference: income,
            kebutuhanPercent: _kebPct,
            keinginanPercent: _keiPct,
            tabunganPercent: _tabPct,
          );
      if (!mounted) return;
      TopToast.showSuccess(context, 'Rencana anggaran diperbarui');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      TopToast.showError(context, 'Gagal menyimpan anggaran: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final incomePreview =
        RupiahFormatter.parseDigitsOnly(_incomeController.text);
    final isTotalValid = _totalPct == 100;
    final colorScheme = Theme.of(context).colorScheme;

    int previewNominal(int pct) => ((incomePreview * pct) + 50) ~/ 100;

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
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Atur Anggaran Bulanan',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: _reset503020,
                  child: const Text('Template 50/30/20'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _incomeController,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Pemasukan Acuan Bulanan (Rp)',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (raw) {
                final val = RupiahFormatter.parseDigitsOnly(raw);
                final formatted = RupiahFormatter.formatNumberOnly(val);
                if (formatted != raw) {
                  _incomeController.value = TextEditingValue(
                    text: formatted,
                    selection:
                        TextSelection.collapsed(offset: formatted.length),
                  );
                }
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _kebutuhanController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Kebutuhan %',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _keinginanController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Keinginan %',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _tabunganController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Tabungan %',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Nominal Preview Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NominalPreview(
                    label: 'Kebutuhan',
                    value: previewNominal(_kebPct),
                  ),
                  _NominalPreview(
                    label: 'Keinginan',
                    value: previewNominal(_keiPct),
                  ),
                  _NominalPreview(
                    label: 'Tabungan',
                    value: previewNominal(_tabPct),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            Text(
              'Total Persentase: $_totalPct% ${isTotalValid ? "(Sesuai)" : "(Harus tepat 100%)"}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: isTotalValid ? colorScheme.primary : colorScheme.error,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: (_isSaving || !isTotalValid) ? null : _submit,
                icon: const Icon(Icons.check),
                label: Text(_isSaving ? 'Menyimpan...' : 'Simpan Rencana Anggaran'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NominalPreview extends StatelessWidget {
  final String label;
  final int value;

  const _NominalPreview({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            RupiahFormatter.format(value),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
