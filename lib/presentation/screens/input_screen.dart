import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/category_icon_mapper.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';
import 'package:catat_uang/presentation/providers/transaction_input_provider.dart';
import 'package:catat_uang/presentation/widgets/numeric_keypad_widget.dart';

class InputScreen extends ConsumerStatefulWidget {
  const InputScreen({super.key});

  @override
  ConsumerState<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends ConsumerState<InputScreen> {
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _adminFeeController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    _adminFeeController.dispose();
    super.dispose();
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(date.year, date.month, date.day);

    if (target == today) return 'Hari ini';
    if (target == yesterday) return 'Kemarin';
    return DateFormat('dd MMM yyyy').format(target);
  }

  Future<void> _pickDate(BuildContext context, DateTime initialDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      ref.read(transactionInputProvider.notifier).setDate(picked);
    }
  }

  void _showSourcePicker({
    required BuildContext context,
    required List<FundingSource> sources,
    required int? selectedId,
    required ValueChanged<int> onSelected,
    String title = 'Pilih Sumber Dana',
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _showQuickCreateSourceDialog(context);
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah Baru'),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sources.length,
                  itemBuilder: (_, index) {
                    final source = sources[index];
                    final isSelected = source.id == selectedId;
                    return ListTile(
                      leading: Icon(
                        _sourceTypeIcon(source.type),
                        color: isSelected
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                      title: Text(source.name),
                      subtitle: Text(
                        '${source.type.toUpperCase()} • Mode ${source.mode}',
                      ),
                      trailing: isSelected
                          ? Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary,
                      )
                          : null,
                      onTap: () {
                        onSelected(source.id);
                        Navigator.pop(sheetContext);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showQuickCreateSourceDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _QuickCreateSourceDialog(),
    );
  }

  IconData _sourceTypeIcon(String type) {
    switch (type) {
      case 'bank':
        return Icons.account_balance;
      case 'ewallet':
        return Icons.account_balance_wallet;
      case 'tunai':
        return Icons.payments_outlined;
      default:
        return Icons.savings_outlined;
    }
  }

  Future<void> _handleSave() async {
    final success =
    await ref.read(transactionInputProvider.notifier).saveTransaction();
    if (!mounted) return;

    if (success) {
      _noteController.clear();
      _adminFeeController.clear();
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Transaksi tersimpan'),
            duration: Duration(seconds: 2),
          ),
        );
    } else {
      final err = ref.read(transactionInputProvider).errorMessage;
      if (err != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(err)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inputState = ref.watch(transactionInputProvider);
    final notifier = ref.read(transactionInputProvider.notifier);
    final sourcesAsync = ref.watch(activeFundingSourcesProvider);
    final lastSourceAsync = ref.watch(lastUsedSourceIdProvider);

    final categoriesAsync = inputState.kind == TransactionKind.income
        ? ref.watch(incomeCategoriesProvider)
        : ref.watch(expenseCategoriesProvider);

    // Sinkronkan sumber dana default (terakhir dipakai) saat data tersedia
    sourcesAsync.whenData((sources) {
      if (sources.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            notifier.ensureDefaultSource(sources, lastSourceAsync.valueOrNull);
          }
        });
      }
    });

    // Sinkronkan kategori default (usage_count terbanyak)
    categoriesAsync.whenData((categories) {
      if (categories.isNotEmpty &&
          inputState.kind != TransactionKind.transfer) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            notifier.ensureDefaultCategory(categories);
          }
        });
      }
    });

    final colorScheme = Theme.of(context).colorScheme;
    final amountColor = switch (inputState.kind) {
      TransactionKind.expense => colorScheme.error,
      TransactionKind.income => colorScheme.primary,
      TransactionKind.transfer => colorScheme.tertiary,
      TransactionKind.adjustment => colorScheme.secondary,
    };

    return Column(
      children: [
        // 1. Pemilih Jenis Transaksi (Pengeluaran, Pemasukan, Transfer)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<TransactionKind>(
              segments: const [
                ButtonSegment(
                  value: TransactionKind.expense,
                  label: Text('Pengeluaran'),
                  icon: Icon(Icons.arrow_upward, size: 16),
                ),
                ButtonSegment(
                  value: TransactionKind.income,
                  label: Text('Pemasukan'),
                  icon: Icon(Icons.arrow_downward, size: 16),
                ),
                ButtonSegment(
                  value: TransactionKind.transfer,
                  label: Text('Transfer'),
                  icon: Icon(Icons.swap_horiz, size: 16),
                ),
              ],
              selected: {inputState.kind},
              onSelectionChanged: (selection) {
                notifier.setKind(selection.first);
              },
            ),
          ),
        ),

        // 2. Tampilan Nominal Terformat Rupiah (Rp1.250.000)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    switch (inputState.kind) {
                      TransactionKind.expense => 'Nominal Pengeluaran',
                      TransactionKind.income => 'Nominal Pemasukan',
                      TransactionKind.transfer => 'Nominal Transfer',
                      TransactionKind.adjustment => 'Nominal Penyesuaian',
                    },
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (inputState.amount > 0)
                    GestureDetector(
                      onTap: notifier.clearAmount,
                      child: Text(
                        'Hapus',
                        style:
                        Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  RupiahFormatter.format(inputState.amount),
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: inputState.amount == 0
                        ? colorScheme.onSurfaceVariant
                        : amountColor,
                  ),
                ),
              ),
            ],
          ),
        ),

        // 3. Area Pilihan Sumber Dana, Tanggal, Kategori Chip, dan Catatan Opsional
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Baris Sumber Dana & Tanggal
                sourcesAsync.when(
                  data: (sources) {
                    if (sources.isEmpty) {
                      return Card(
                        color: colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: colorScheme.onErrorContainer,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Belum ada sumber dana aktif.',
                                  style: TextStyle(
                                    color: colorScheme.onErrorContainer,
                                  ),
                                ),
                              ),
                              FilledButton.tonal(
                                onPressed: () =>
                                    _showQuickCreateSourceDialog(context),
                                child: const Text('Tambah'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final selectedSource = sources.firstWhere(
                          (s) => s.id == inputState.selectedSourceId,
                      orElse: () => sources.first,
                    );

                    FundingSource? targetSource;
                    if (inputState.kind == TransactionKind.transfer &&
                        sources.length >= 2) {
                      targetSource = sources.firstWhere(
                            (s) => s.id == inputState.selectedTargetSourceId,
                        orElse: () => sources.firstWhere(
                              (s) => s.id != selectedSource.id,
                        ),
                      );
                    }

                    return Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ActionChip(
                          avatar: Icon(
                            _sourceTypeIcon(selectedSource.type),
                            size: 18,
                          ),
                          label: Text(
                            inputState.kind == TransactionKind.transfer
                                ? 'Dari: ${selectedSource.name}'
                                : selectedSource.name,
                          ),
                          onPressed: () => _showSourcePicker(
                            context: context,
                            sources: sources,
                            selectedId: selectedSource.id,
                            title: inputState.kind == TransactionKind.transfer
                                ? 'Pilih Sumber Dana Asal'
                                : 'Pilih Sumber Dana',
                            onSelected: notifier.setSourceId,
                          ),
                        ),
                        if (inputState.kind == TransactionKind.transfer) ...[
                          const Icon(Icons.arrow_forward, size: 18),
                          if (sources.length < 2)
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 18),
                              label: const Text('Tambah Tujuan'),
                              onPressed: () =>
                                  _showQuickCreateSourceDialog(context),
                            )
                          else
                            ActionChip(
                              avatar: Icon(
                                _sourceTypeIcon(targetSource!.type),
                                size: 18,
                              ),
                              label: Text('Ke: ${targetSource.name}'),
                              onPressed: () => _showSourcePicker(
                                context: context,
                                sources: sources
                                    .where((s) => s.id != selectedSource.id)
                                    .toList(),
                                selectedId: targetSource!.id,
                                title: 'Pilih Sumber Dana Tujuan',
                                onSelected: notifier.setTargetSourceId,
                              ),
                            ),
                        ],
                        ActionChip(
                          avatar: const Icon(Icons.calendar_today, size: 16),
                          label:
                          Text(_formatDateLabel(inputState.selectedDate)),
                          onPressed: () =>
                              _pickDate(context, inputState.selectedDate),
                        ),
                      ],
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Gagal memuat sumber dana: $e'),
                ),

                const SizedBox(height: 8),

                // Kategori Chip (untuk Pengeluaran / Pemasukan) atau Biaya Admin (untuk Transfer)
                if (inputState.kind != TransactionKind.transfer)
                  categoriesAsync.when(
                    data: (categories) {
                      return Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: categories.map((category) {
                          final isSelected =
                              category.id == inputState.selectedCategoryId;
                          return ChoiceChip(
                            avatar: Icon(
                              CategoryIconMapper.fromName(category.icon),
                              size: 16,
                            ),
                            label: Text(category.name),
                            selected: isSelected,
                            onSelected: (_) =>
                                notifier.setCategoryId(category.id),
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (e, _) => Text('Gagal memuat kategori: $e'),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TextField(
                      controller: _adminFeeController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Biaya Admin Transfer (opsional)',
                        hintText: '0',
                        prefixText: 'Rp',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (val) {
                        notifier.setAdminFee(
                          RupiahFormatter.parseDigitsOnly(val),
                        );
                      },
                    ),
                  ),

                const SizedBox(height: 8),

                // Catatan Opsional
                TextField(
                  controller: _noteController,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: 'Catatan (opsional)...',
                    prefixIcon: Icon(Icons.edit_note, size: 20),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: notifier.setNote,
                ),
              ],
            ),
          ),
        ),

        // 4. Keypad Angka Langsung Aktif (Tertanam di Bagian Bawah)
        NumericKeypadWidget(
          onDigitPressed: notifier.appendDigit,
          onBackspacePressed: notifier.backspaceDigit,
          onClearLongPressed: notifier.clearAmount,
        ),

        // 5. Tombol Simpan
        Container(
          color: colorScheme.surfaceContainerLow,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed:
              inputState.isValid && !inputState.isSaving ? _handleSave : null,
              icon: inputState.isSaving
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Icon(Icons.check),
              label: const Text(
                'Simpan Transaksi',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dialog "Tambah Sumber Dana Cepat".
/// Controller dimiliki dan dibuang oleh State dialog ini sendiri, sehingga
/// dispose() baru terjadi setelah dialog benar-benar hilang dari layar.
class _QuickCreateSourceDialog extends ConsumerStatefulWidget {
  const _QuickCreateSourceDialog();

  @override
  ConsumerState<_QuickCreateSourceDialog> createState() =>
      _QuickCreateSourceDialogState();
}

class _QuickCreateSourceDialogState
    extends ConsumerState<_QuickCreateSourceDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _initialBalanceController =
  TextEditingController(text: '0');
  String _selectedType = 'tunai';

  @override
  void dispose() {
    _nameController.dispose();
    _initialBalanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final initialBalance =
    RupiahFormatter.parseDigitsOnly(_initialBalanceController.text);
    final db = ref.read(appDatabaseProvider);
    final notifier = ref.read(transactionInputProvider.notifier);

    final newId = await db.fundingSourceDao.insertSource(
      FundingSourcesCompanion.insert(
        name: name,
        type: _selectedType,
        mode: 'detail',
        initialBalance: Value(initialBalance),
      ),
    );
    notifier.setSourceId(newId);

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Sumber Dana Cepat'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nama Sumber Dana',
              hintText: 'Contoh: Tunai Dompet, BCA, GoPay',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedType,
            decoration: const InputDecoration(
              labelText: 'Jenis',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'tunai', child: Text('Tunai')),
              DropdownMenuItem(value: 'bank', child: Text('Bank')),
              DropdownMenuItem(value: 'ewallet', child: Text('E-Wallet')),
              DropdownMenuItem(value: 'lainnya', child: Text('Lainnya')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _selectedType = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _initialBalanceController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Saldo Awal (Rp)',
              prefixText: 'Rp',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}