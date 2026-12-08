import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:catat_uang/core/utils/rupiah_formatter.dart';
import 'package:catat_uang/data/database/app_database.dart';
import 'package:catat_uang/presentation/providers/funding_source_provider.dart';

class FundingSourceFormSheet extends ConsumerStatefulWidget {
  final FundingSource? existingSource;

  const FundingSourceFormSheet({
    super.key,
    this.existingSource,
  });

  @override
  ConsumerState<FundingSourceFormSheet> createState() =>
      _FundingSourceFormSheetState();
}

class _FundingSourceFormSheetState
    extends ConsumerState<FundingSourceFormSheet> {
  late TextEditingController _nameController;
  late TextEditingController _initialBalanceController;
  late String _selectedType;
  late String _selectedMode;
  late bool _isActive;
  bool _isSaving = false;

  bool get _isEditing => widget.existingSource != null;

  @override
  void initState() {
    super.initState();
    final src = widget.existingSource;
    _nameController = TextEditingController(text: src?.name ?? '');
    _initialBalanceController = TextEditingController(
      text: RupiahFormatter.formatNumberOnly(src?.initialBalance ?? 0),
    );
    _selectedType = src?.type ?? 'bank';
    _selectedMode = src?.mode ?? 'detail';
    _isActive = src?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _initialBalanceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama sumber dana wajib diisi.')),
      );
      return;
    }

    final initialBalance = RupiahFormatter.parseDigitsOnly(
      _initialBalanceController.text,
    );

    setState(() => _isSaving = true);
    final actions = ref.read(fundingSourceActionsProvider);

    try {
      if (_isEditing) {
        await actions.updateSource(
          existing: widget.existingSource!,
          name: name,
          type: _selectedType,
          mode: _selectedMode,
          initialBalance: initialBalance,
          isActive: _isActive,
        );
      } else {
        await actions.createSource(
          name: name,
          type: _selectedType,
          mode: _selectedMode,
          initialBalance: initialBalance,
          isActive: _isActive,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan sumber dana: $e')),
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
              _isEditing ? 'Ubah Sumber Dana' : 'Tambah Sumber Dana',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            // Nama Sumber Dana
            TextField(
              controller: _nameController,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Sumber Dana',
                hintText: 'Contoh: Bank BCA, GoPay, Dompet Tunai',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),

            // Jenis Sumber Dana
            DropdownButtonFormField<String>(
              initialValue: _selectedType,
              decoration: const InputDecoration(
                labelText: 'Jenis Sumber Dana',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'bank', child: Text('Bank')),
                DropdownMenuItem(value: 'ewallet', child: Text('E-Wallet')),
                DropdownMenuItem(value: 'tunai', child: Text('Tunai')),
                DropdownMenuItem(value: 'lainnya', child: Text('Lainnya')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedType = val);
                }
              },
            ),
            const SizedBox(height: 14),

            // Mode Sumber Dana: Detail vs Pantau
            Text(
              'Mode Pencatatan Saldo',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'detail',
                    label: Text('Detail'),
                    icon: Icon(Icons.list_alt, size: 18),
                  ),
                  ButtonSegment(
                    value: 'pantau',
                    label: Text('Pantau'),
                    icon: Icon(Icons.visibility_outlined, size: 18),
                  ),
                ],
                selected: {_selectedMode},
                onSelectionChanged: (sel) {
                  setState(() => _selectedMode = sel.first);
                },
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _selectedMode == 'detail'
                  ? 'Saldo dihitung otomatis dari saldo awal ditambah seluruh transaksi aktif.'
                  : 'Saldo diperbarui secara berkala lewat tombol "Perbarui saldo" (snapshot).',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),

            // Saldo Awal (int Rupiah)
            TextField(
              controller: _initialBalanceController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Saldo Awal (Rp)',
                prefixText: 'Rp',
                border: OutlineInputBorder(),
              ),
              onChanged: (raw) {
                final val = RupiahFormatter.parseDigitsOnly(raw);
                final formatted = RupiahFormatter.formatNumberOnly(val);
                if (formatted != raw) {
                  _initialBalanceController.value = TextEditingValue(
                    text: formatted,
                    selection:
                    TextSelection.collapsed(offset: formatted.length),
                  );
                }
              },
            ),
            const SizedBox(height: 8),

            // Status Aktif / Nonaktif
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sumber Dana Aktif'),
              subtitle: const Text(
                'Hanya sumber dana aktif yang dihitung ke Total Uang di Beranda.',
              ),
              value: _isActive,
              onChanged: (val) => setState(() => _isActive = val),
            ),
            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: const Icon(Icons.save_outlined),
                label: Text(_isEditing ? 'Simpan Perubahan' : 'Tambah Sumber Dana'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}