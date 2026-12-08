import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';

class TransferDialogSheet extends ConsumerStatefulWidget {
  final List<FundingSource> activeSources;
  final Map<int, int> balances;
  final int? initialSourceId;

  const TransferDialogSheet({
    super.key,
    required this.activeSources,
    required this.balances,
    this.initialSourceId,
  });

  @override
  ConsumerState<TransferDialogSheet> createState() =>
      _TransferDialogSheetState();
}

class _TransferDialogSheetState extends ConsumerState<TransferDialogSheet> {
  late int _sourceId;
  late int _targetSourceId;
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _adminFeeController =
  TextEditingController(text: '0');
  final TextEditingController _noteController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _sourceId = widget.initialSourceId != null &&
        widget.activeSources.any((s) => s.id == widget.initialSourceId)
        ? widget.initialSourceId!
        : widget.activeSources.first.id;

    _targetSourceId = widget.activeSources
        .firstWhere((s) => s.id != _sourceId)
        .id;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _adminFeeController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submitTransfer() async {
    final amount = RupiahFormatter.parseDigitsOnly(_amountController.text);
    final adminFee = RupiahFormatter.parseDigitsOnly(_adminFeeController.text);

    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal transfer harus lebih dari Rp0.')),
      );
      return;
    }

    if (_sourceId == _targetSourceId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sumber dana asal dan tujuan tidak boleh sama.'),
        ),
      );
      return;
    }

    final source =
    widget.activeSources.firstWhere((s) => s.id == _sourceId);
    final target =
    widget.activeSources.firstWhere((s) => s.id == _targetSourceId);

    setState(() => _isSaving = true);
    try {
      await ref.read(fundingSourceActionsProvider).executeTransfer(
        source: source,
        target: target,
        amount: amount,
        adminFee: adminFee,
        date: _selectedDate,
        note: _noteController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memproses transfer: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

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
              'Transfer Antar Sumber Dana',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Transfer tidak dihitung sebagai pemasukan maupun pengeluaran.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),

            // Sumber Dana Asal
            DropdownButtonFormField<int>(
              initialValue: _sourceId,
              decoration: const InputDecoration(
                labelText: 'Dari Sumber Dana',
                border: OutlineInputBorder(),
              ),
              items: widget.activeSources.map((s) {
                final bal = widget.balances[s.id] ?? 0;
                return DropdownMenuItem<int>(
                  value: s.id,
                  child: Text('${s.name} (${RupiahFormatter.format(bal)})'),
                );
              }).toList(),
              onChanged: (val) {
                if (val == null) return;
                setState(() {
                  _sourceId = val;
                  if (_targetSourceId == _sourceId) {
                    _targetSourceId = widget.activeSources
                        .firstWhere((s) => s.id != _sourceId)
                        .id;
                  }
                });
              },
            ),
            const SizedBox(height: 12),

            // Sumber Dana Tujuan
            DropdownButtonFormField<int>(
              initialValue: _targetSourceId,
              decoration: const InputDecoration(
                labelText: 'Ke Sumber Dana Tujuan',
                border: OutlineInputBorder(),
              ),
              items: widget.activeSources
                  .where((s) => s.id != _sourceId)
                  .map((s) {
                final bal = widget.balances[s.id] ?? 0;
                return DropdownMenuItem<int>(
                  value: s.id,
                  child: Text('${s.name} (${RupiahFormatter.format(bal)})'),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _targetSourceId = val);
                }
              },
            ),
            const SizedBox(height: 12),

            // Nominal Transfer
            TextField(
              controller: _amountController,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Nominal Transfer (Rp)',
                prefixText: 'Rp',
                border: OutlineInputBorder(),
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
            const SizedBox(height: 12),

            // Biaya Admin Opsional
            TextField(
              controller: _adminFeeController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Biaya Admin Opsional (Rp)',
                helperText:
                'Jika > Rp0, dicatat sebagai pengeluaran terpisah berkategori Biaya Admin.',
                prefixText: 'Rp',
                border: OutlineInputBorder(),
              ),
              onChanged: (raw) {
                final val = RupiahFormatter.parseDigitsOnly(raw);
                final formatted = RupiahFormatter.formatNumberOnly(val);
                if (formatted != raw) {
                  _adminFeeController.value = TextEditingValue(
                    text: formatted,
                    selection:
                    TextSelection.collapsed(offset: formatted.length),
                  );
                }
              },
            ),
            const SizedBox(height: 12),

            // Tanggal
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(8),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal Transfer',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.calendar_today, size: 18),
                ),
                child: Text(DateFormat('dd MMMM yyyy').format(_selectedDate)),
              ),
            ),
            const SizedBox(height: 12),

            // Catatan Opsional
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Catatan (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _submitTransfer,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Proses Transfer'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}