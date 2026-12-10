import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:catat_uang/core/utils/category_icon_mapper.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/domain/entities/transaction_entity.dart';
import 'package:catat_uang/presentation/providers/database_provider.dart';
import 'package:catat_uang/presentation/providers/transaction_input_provider.dart';
import 'package:catat_uang/presentation/widgets/numeric_keypad_widget.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';

/// Fungsi penolong untuk membuka modal popup pencatatan transaksi yang bersih (*clean*)
Future<void> showInputTransactionSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        initialChildSize: 0.88,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) {
          return InputTransactionSheet(scrollController: scrollController);
        },
      );
    },
  );
}

class InputTransactionSheet extends ConsumerStatefulWidget {
  final ScrollController? scrollController;

  const InputTransactionSheet({
    super.key,
    this.scrollController,
  });

  @override
  ConsumerState<InputTransactionSheet> createState() =>
      _InputTransactionSheetState();
}

class _InputTransactionSheetState
    extends ConsumerState<InputTransactionSheet> {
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
      HapticFeedback.selectionClick();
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
                        HapticFeedback.selectionClick();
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
    HapticFeedback.mediumImpact();
    final success =
        await ref.read(transactionInputProvider.notifier).saveTransaction();
    if (!mounted) return;

    if (success) {
      _noteController.clear();
      _adminFeeController.clear();
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop();
      TopToast.showSuccess(context, 'Transaksi berhasil dicatat');
    } else {
      final err = ref.read(transactionInputProvider).errorMessage;
      if (err != null) {
        TopToast.showError(context, err);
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

    sourcesAsync.whenData((sources) {
      if (sources.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            notifier.ensureDefaultSource(sources, lastSourceAsync.valueOrNull);
          }
        });
      }
    });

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

    return SafeArea(
      child: Column(
        children: [
          // Header Modal Popup dengan Tombol Scan Struk Kamera
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Catat Transaksi',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final picker = ImagePicker();
                        final picked = await picker.pickImage(
                          source: ImageSource.camera,
                          imageQuality: 80,
                        );
                        if (picked != null) {
                          notifier.setReceiptImagePath(picked.path);
                          notifier.setNote('Scan Struk Kamera');
                          if (_noteController.text.isEmpty) {
                            _noteController.text = 'Scan Struk Kamera';
                          }
                          TopToast.showSuccess(
                            context,
                            'Struk berhasil difoto & dilampirkan',
                          );
                        }
                      },
                      icon: const Icon(Icons.camera_alt_outlined, size: 16),
                      label: const Text('Scan Struk'),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 1. Pemilih Jenis Transaksi (Pengeluaran, Pemasukan, Transfer)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SizedBox(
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
                selected: {inputState.kind},
                onSelectionChanged: (selection) {
                  HapticFeedback.selectionClick();
                  notifier.setKind(selection.first);
                },
              ),
            ),
          ),

          // 2. Tampilan Nominal Terformat Rupiah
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
                        onTap: () {
                          HapticFeedback.selectionClick();
                          notifier.clearAmount();
                        },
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

          // 3. Area Scrollable Opsi & Kategori
          Expanded(
            child: SingleChildScrollView(
              controller: widget.scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Baris Sumber Dana & Tanggal
                  sourcesAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('Gagal memuat sumber dana: $e'),
                    data: (sources) {
                      final selectedSource = sources.cast<FundingSource?>().firstWhere(
                            (s) => s?.id == inputState.selectedSourceId,
                            orElse: () => null,
                          );
                      final targetSource = sources.cast<FundingSource?>().firstWhere(
                            (s) => s?.id == inputState.selectedTargetSourceId,
                            orElse: () => null,
                          );

                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _showSourcePicker(
                                    context: context,
                                    sources: sources,
                                    selectedId: inputState.selectedSourceId,
                                    onSelected: notifier.setSourceId,
                                    title: inputState.kind == TransactionKind.transfer
                                        ? 'Dari Sumber Dana'
                                        : 'Sumber Dana',
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: colorScheme.outlineVariant),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          _sourceTypeIcon(
                                              selectedSource?.type ?? 'tunai'),
                                          size: 20,
                                          color: colorScheme.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            selectedSource?.name ??
                                                'Pilih Sumber Dana',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const Icon(Icons.arrow_drop_down,
                                            size: 20),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () =>
                                    _pickDate(context, inputState.selectedDate),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 10),
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                        color: colorScheme.outlineVariant),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.calendar_today,
                                          size: 18, color: colorScheme.primary),
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatDateLabel(inputState.selectedDate),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (inputState.kind == TransactionKind.transfer) ...[
                            const SizedBox(height: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _showSourcePicker(
                                context: context,
                                sources: sources
                                    .where((s) => s.id != inputState.selectedSourceId)
                                    .toList(),
                                selectedId: inputState.selectedTargetSourceId,
                                onSelected: notifier.setTargetSourceId,
                                title: 'Ke Sumber Dana Tujuan',
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: colorScheme.outlineVariant),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _sourceTypeIcon(
                                          targetSource?.type ?? 'bank'),
                                      size: 20,
                                      color: colorScheme.tertiary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        targetSource != null
                                            ? 'Tujuan: ${targetSource.name}'
                                            : 'Pilih Sumber Dana Tujuan',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const Icon(Icons.arrow_drop_down, size: 20),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 10),

                  // Chip Pemilih Kategori
                  if (inputState.kind != TransactionKind.transfer) ...[
                    Text(
                      'Kategori',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 4),
                    categoriesAsync.when(
                      loading: () => const SizedBox.shrink(),
                      error: (e, _) => Text('Gagal memuat kategori: $e'),
                      data: (categories) {
                        return Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: categories.map((cat) {
                            final isSelected = cat.id == inputState.selectedCategoryId;
                            final iconData = CategoryIconMapper.fromName(cat.icon);

                            return ChoiceChip(
                              showCheckmark: false,
                              avatar: Icon(
                                iconData,
                                size: 16,
                                color: isSelected
                                    ? colorScheme.onPrimaryContainer
                                    : colorScheme.primary,
                              ),
                              label: Text(cat.name),
                              selected: isSelected,
                              onSelected: (selected) {
                                if (selected) {
                                  HapticFeedback.selectionClick();
                                  notifier.setCategoryId(cat.id);
                                }
                              },
                            );
                          }).toList(),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Field Catatan Opsional
                  TextField(
                    controller: _noteController,
                    onChanged: notifier.setNote,
                    decoration: const InputDecoration(
                      hintText: 'Tambah catatan (opsional)...',
                      isDense: true,
                      prefixIcon: Icon(Icons.edit_note, size: 20),
                    ),
                  ),

                  if (inputState.kind == TransactionKind.transfer) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _adminFeeController,
                      keyboardType: TextInputType.number,
                      onChanged: (val) {
                        final fee = int.tryParse(val) ?? 0;
                        notifier.setAdminFee(fee);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Biaya admin transfer (contoh: 2500)',
                        isDense: true,
                        prefixIcon: Icon(Icons.receipt_outlined, size: 20),
                      ),
                    ),
                  ],

                  if (inputState.receiptImagePath != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle, color: Colors.green, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Foto Struk Kamera Terlampir',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => notifier.setReceiptImagePath(null),
                            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 4. Custom Numeric Keypad & Tombol Simpan
          NumericKeypadWidget(
            onDigitPressed: (digit) {
              notifier.appendDigit(digit);
            },
            onBackspacePressed: () {
              notifier.backspaceDigit();
            },
            onClearLongPressed: () {
              notifier.clearAmount();
            },
          ),

          // Tombol Simpan Transaksi
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: inputState.isValid ? _handleSave : null,
                icon: const Icon(Icons.check),
                label: Text(
                  inputState.isSaving
                      ? 'Menyimpan...'
                      : 'Simpan Transaksi',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickCreateSourceDialog extends ConsumerStatefulWidget {
  const _QuickCreateSourceDialog();

  @override
  ConsumerState<_QuickCreateSourceDialog> createState() =>
      __QuickCreateSourceDialogState();
}

class __QuickCreateSourceDialogState
    extends ConsumerState<_QuickCreateSourceDialog> {
  final _nameController = TextEditingController();
  String _selectedType = 'bank';

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Sumber Dana Baru'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Nama Sumber Dana',
              hintText: 'Contoh: BCA Utama, Gopay, Kas Tunai',
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedType,
            decoration: const InputDecoration(labelText: 'Tipe Sumber Dana'),
            items: const [
              DropdownMenuItem(value: 'bank', child: Text('Bank')),
              DropdownMenuItem(value: 'ewallet', child: Text('E-Wallet')),
              DropdownMenuItem(value: 'tunai', child: Text('Kas Tunai')),
              DropdownMenuItem(value: 'investasi', child: Text('Investasi')),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _selectedType = val);
            },
          ),
        ],
      ),
      actions: [
        TestButton(
          onPressed: () => Navigator.pop(context),
          title: 'Batal',
        ),
        FilledButton(
          onPressed: () async {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;

            final db = ref.read(appDatabaseProvider);
            final id = await db.into(db.fundingSources).insert(
                  FundingSourcesCompanion.insert(
                    name: name,
                    type: _selectedType,
                    mode: 'manual',
                  ),
                );

            if (!context.mounted) return;
            ref.read(transactionInputProvider.notifier).setSourceId(id);
            Navigator.pop(context);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class TestButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String title;

  const TestButton({required this.onPressed, required this.title});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      child: Text(title),
    );
  }
}
