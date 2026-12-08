import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/category_icon_mapper.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';
import 'package:catat_uang/presentation/providers/history_provider.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';

class EditTransactionSheet extends ConsumerStatefulWidget {
  final Transaction transaction;

  const EditTransactionSheet({
    super.key,
    required this.transaction,
  });

  @override
  ConsumerState<EditTransactionSheet> createState() =>
      _EditTransactionSheetState();
}

class _EditTransactionSheetState extends ConsumerState<EditTransactionSheet> {
  late TransactionKind _kind;
  late TextEditingController _amountController;
  late TextEditingController _noteController;
  late int _sourceId;
  int? _targetSourceId;
  int? _categoryId;
  late DateTime _selectedDate;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final tx = widget.transaction;
    _kind = TransactionKind.fromString(tx.kind);
    _amountController = TextEditingController(
      text: RupiahFormatter.formatNumberOnly(tx.amount),
    );
    _noteController = TextEditingController(text: tx.note ?? '');
    _sourceId = tx.sourceId;
    _targetSourceId = tx.targetSourceId;
    _categoryId = tx.categoryId;
    _selectedDate = DateTime(tx.date.year, tx.date.month, tx.date.day);
  }

  @override
  void dispose() {
    _amountController.dispose();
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
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _saveChanges() async {
    final parsedAmount = RupiahFormatter.parseDigitsOnly(_amountController.text);
    if (parsedAmount <= 0) {
      TopToast.showError(context, 'Nominal harus lebih dari Rp0.');
      return;
    }

    if (_kind == TransactionKind.transfer &&
        (_targetSourceId == null || _targetSourceId == _sourceId)) {
      TopToast.showError(
        context,
        'Sumber dana tujuan harus berbeda dari sumber dana asal.',
      );
      return;
    }

    if ((_kind == TransactionKind.expense || _kind == TransactionKind.income) &&
        _categoryId == null) {
      TopToast.showError(context, 'Pilih kategori terlebih dahulu.');
      return;
    }

    setState(() => _isSaving = true);

    final trimmedNote = _noteController.text.trim();
    final updatedRow = Transaction(
      id: widget.transaction.id,
      date: _selectedDate,
      amount: parsedAmount,
      kind: _kind.toDbString(),
      sourceId: _sourceId,
      targetSourceId: _kind == TransactionKind.transfer ? _targetSourceId : null,
      categoryId: _kind == TransactionKind.transfer ? null : _categoryId,
      note: trimmedNote.isEmpty ? null : trimmedNote,
      createdAt: widget.transaction.createdAt,
      deletedAt: null,
    );

    final success = await ref
        .read(historyProvider.notifier)
        .updateTransaction(updatedRow);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sourcesAsync = ref.watch(allFundingSourcesProvider);
    final categoriesAsync = ref.watch(allCategoriesProvider);
    final isAdjustment = _kind == TransactionKind.adjustment;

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
              'Edit Transaksi',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 12),
            if (!isAdjustment)
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<TransactionKind>(
                  showSelectedIcon: false,
                  style: const ButtonStyle(
                    visualDensity: VisualDensity.compact,
                    padding: WidgetStatePropertyAll(
                      EdgeInsets.symmetric(horizontal: 2, vertical: 10),
                    ),
                    textStyle: WidgetStatePropertyAll(
                      TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: TransactionKind.expense,
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Pengeluaran', maxLines: 1, softWrap: false),
                      ),
                    ),
                    ButtonSegment(
                      value: TransactionKind.income,
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Pemasukan', maxLines: 1, softWrap: false),
                      ),
                    ),
                    ButtonSegment(
                      value: TransactionKind.transfer,
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Transfer', maxLines: 1, softWrap: false),
                      ),
                    ),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (sel) {
                    setState(() {
                      _kind = sel.first;
                      if (_kind == TransactionKind.transfer) {
                        _categoryId = null;
                      } else {
                        _targetSourceId = null;
                        _categoryId = null;
                      }
                    });
                  },
                ),
              ),
            if (!isAdjustment) const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Nominal (Rp)',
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
            sourcesAsync.when(
              data: (sources) {
                if (sources.isEmpty) return const SizedBox.shrink();
                return Column(
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: sources.any((s) => s.id == _sourceId)
                          ? _sourceId
                          : sources.first.id,
                      decoration: InputDecoration(
                        labelText: _kind == TransactionKind.transfer
                            ? 'Sumber Dana Asal'
                            : 'Sumber Dana',
                        border: const OutlineInputBorder(),
                      ),
                      items: sources
                          .map(
                            (s) => DropdownMenuItem<int>(
                              value: s.id,
                              child: Text(s.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _sourceId = val;
                            if (_targetSourceId == val) {
                              _targetSourceId = null;
                            }
                          });
                        }
                      },
                    ),
                    if (_kind == TransactionKind.transfer) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: sources.any((s) =>
                                s.id == _targetSourceId && s.id != _sourceId)
                            ? _targetSourceId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Sumber Dana Tujuan',
                          border: OutlineInputBorder(),
                        ),
                        items: sources
                            .where((s) => s.id != _sourceId)
                            .map(
                              (s) => DropdownMenuItem<int>(
                                value: s.id,
                                child: Text(s.name),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          setState(() => _targetSourceId = val);
                        },
                      ),
                    ],
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error: $e'),
            ),
            if (_kind == TransactionKind.expense ||
                _kind == TransactionKind.income) ...[
              const SizedBox(height: 12),
              categoriesAsync.when(
                data: (allCats) {
                  final filteredCats = allCats
                      .where((c) => c.kind == _kind.toDbString())
                      .toList();
                  if (filteredCats.isNotEmpty &&
                      (_categoryId == null ||
                          !filteredCats.any((c) => c.id == _categoryId))) {
                    _categoryId = filteredCats.first.id;
                  }
                  return DropdownButtonFormField<int>(
                    initialValue: filteredCats.any((c) => c.id == _categoryId)
                        ? _categoryId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Kategori',
                      border: OutlineInputBorder(),
                    ),
                    items: filteredCats
                        .map(
                          (c) => DropdownMenuItem<int>(
                            value: c.id,
                            child: Row(
                              children: [
                                Icon(
                                  CategoryIconMapper.fromName(c.icon),
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(c.name),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) => setState(() => _categoryId = val),
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (e, _) => Text('Error: $e'),
              ),
            ],
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(8),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.calendar_today, size: 18),
                ),
                child: Text(DateFormat('dd MMMM yyyy').format(_selectedDate)),
              ),
            ),
            const SizedBox(height: 12),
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
                onPressed: _isSaving ? null : _saveChanges,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Simpan Perubahan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
