  import 'package:flutter/material.dart';
  import 'package:flutter/services.dart';
  import 'package:flutter_riverpod/flutter_riverpod.dart';
  import 'package:intl/intl.dart';
  import 'package:catat_uang/core/utils/rupiah_formatter.dart';
  import 'package:catat_uang/domain/entities/goal_entity.dart';
  import 'package:catat_uang/presentation/providers/goal_budget_provider.dart';

  class GoalFormSheet extends ConsumerStatefulWidget {
    final GoalEntity? existingGoal;

    const GoalFormSheet({
      super.key,
      this.existingGoal,
    });

    @override
    ConsumerState<GoalFormSheet> createState() => _GoalFormSheetState();
  }

  class _GoalFormSheetState extends ConsumerState<GoalFormSheet> {
    late TextEditingController _nameController;
    late TextEditingController _targetController;
    late TextEditingController _initialCollectedController;
    late DateTime _deadline;
    late bool _isEmergencyFund;
    late int _priority;
    bool _isSaving = false;

    bool get _isEditing => widget.existingGoal != null;

    @override
    void initState() {
      super.initState();
      final g = widget.existingGoal;
      _nameController = TextEditingController(text: g?.name ?? '');
      _targetController = TextEditingController(
        text: g != null ? RupiahFormatter.formatNumberOnly(g.targetAmount) : '',
      );
      _initialCollectedController = TextEditingController(text: '0');
      final now = DateTime.now();
      _deadline = g?.deadline ?? DateTime(now.year, now.month + 6, now.day);
      _isEmergencyFund = g?.isEmergencyFund ?? false;
      _priority = g?.priority ?? 1;
    }

    @override
    void dispose() {
      _nameController.dispose();
      _targetController.dispose();
      _initialCollectedController.dispose();
      super.dispose();
    }

    Future<void> _pickDeadline() async {
      final now = DateTime.now();
      final picked = await showDatePicker(
        context: context,
        initialDate: _deadline.isBefore(now) ? now : _deadline,
        firstDate: DateTime(now.year - 1),
        lastDate: DateTime(2100),
      );
      if (picked != null) {
        setState(() {
          _deadline = DateTime(picked.year, picked.month, picked.day);
        });
      }
    }

    Future<void> _submit() async {
      final name = _nameController.text.trim();
      final target = RupiahFormatter.parseDigitsOnly(_targetController.text);

      if (name.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nama tujuan wajib diisi.')),
        );
        return;
      }
      if (target <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Target nominal harus lebih dari Rp0.')),
        );
        return;
      }

      setState(() => _isSaving = true);
      final actions = ref.read(goalBudgetActionsProvider);

      try {
        if (_isEditing) {
          await actions.updateGoal(
            existing: widget.existingGoal!,
            name: name,
            targetAmount: target,
            deadline: _deadline,
            priority: _priority,
            isEmergencyFund: _isEmergencyFund,
          );
        } else {
          final initialCollected = RupiahFormatter.parseDigitsOnly(
            _initialCollectedController.text,
          );
          await actions.createGoal(
            name: name,
            targetAmount: target,
            deadline: _deadline,
            priority: _priority,
            isEmergencyFund: _isEmergencyFund,
            initialCollected: initialCollected,
          );
        }

        if (!mounted) return;
        Navigator.of(context).pop(true);
      } catch (e) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan tujuan: $e')),
        );
      }
    }

    @override
    Widget build(BuildContext context) {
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
                _isEditing ? 'Ubah Tujuan Tabungan' : 'Tambah Tujuan Tabungan',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameController,
                autofocus: !_isEditing,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Tujuan',
                  hintText: 'Contoh: Dana Darurat, Laptop Kerja, Liburan',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _targetController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Target Nominal (Rp)',
                  prefixText: 'Rp',
                  border: OutlineInputBorder(),
                ),
                onChanged: (raw) {
                  final val = RupiahFormatter.parseDigitsOnly(raw);
                  final formatted = RupiahFormatter.formatNumberOnly(val);
                  if (formatted != raw) {
                    _targetController.value = TextEditingValue(
                      text: formatted,
                      selection:
                      TextSelection.collapsed(offset: formatted.length),
                    );
                  }
                },
              ),
              if (!_isEditing) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _initialCollectedController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Dana Terkumpul Awal (opsional)',
                    prefixText: 'Rp',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (raw) {
                    final val = RupiahFormatter.parseDigitsOnly(raw);
                    final formatted = RupiahFormatter.formatNumberOnly(val);
                    if (formatted != raw) {
                      _initialCollectedController.value = TextEditingValue(
                        text: formatted,
                        selection:
                        TextSelection.collapsed(offset: formatted.length),
                      );
                    }
                  },
                ),
              ],
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDeadline,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tenggat Waktu',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.event, size: 18),
                  ),
                  child: Text(DateFormat('dd MMMM yyyy').format(_deadline)),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _priority,
                decoration: const InputDecoration(
                  labelText: 'Tingkat Prioritas',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('1 - Sangat Tinggi')),
                  DropdownMenuItem(value: 2, child: Text('2 - Tinggi')),
                  DropdownMenuItem(value: 3, child: Text('3 - Sedang')),
                  DropdownMenuItem(value: 4, child: Text('4 - Rendah')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _priority = val);
                },
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dana Darurat'),
                subtitle: const Text(
                  'Otomatis menempati prioritas pertama dalam urutan pengisian tujuan.',
                ),
                value: _isEmergencyFund,
                onChanged: (val) => setState(() => _isEmergencyFund = val),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _submit,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Tujuan'),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }