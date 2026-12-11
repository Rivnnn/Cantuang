import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart';
import 'package:catat_uang/presentation/providers/encrypted_backup_provider.dart';
import 'package:catat_uang/presentation/widgets/top_toast_notification.dart';

class CreateEncryptedBackupDialog extends ConsumerStatefulWidget {
  const CreateEncryptedBackupDialog({super.key});

  @override
  ConsumerState<CreateEncryptedBackupDialog> createState() =>
      _CreateEncryptedBackupDialogState();
}

class _CreateEncryptedBackupDialogState
    extends ConsumerState<CreateEncryptedBackupDialog> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _obscure = true;
  bool _isSaving = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pwd = _passwordController.text;
    final confirm = _confirmController.text;

    if (pwd.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kata sandi minimal 6 karakter.')),
      );
      return;
    }

    if (pwd != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konfirmasi kata sandi tidak cocok.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    final summary = await ref
        .read(encryptedBackupProvider.notifier)
        .createBackup(pwd);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (summary != null) {
      Navigator.of(context).pop(summary);
    } else {
      final err = ref.read(encryptedBackupProvider).errorMessage ??
          'Gagal membuat cadangan.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Buat Cadangan Terenkripsi'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lindungi file cadangan database Anda dengan kata sandi enkripsi AES-256.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _passwordController,
              obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Kata Sandi Enkripsi',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _confirmController,
              obscureText: _obscure,
              decoration: const InputDecoration(
                labelText: 'Ulangi Kata Sandi',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _submit,
          child: Text(_isSaving ? 'Menyimpan...' : 'Buat Cadangan'),
        ),
      ],
    );
  }
}

class RestoreEncryptedBackupSheet extends ConsumerStatefulWidget {
  const RestoreEncryptedBackupSheet({super.key});

  @override
  ConsumerState<RestoreEncryptedBackupSheet> createState() =>
      _RestoreEncryptedBackupSheetState();
}

class _RestoreEncryptedBackupSheetState
    extends ConsumerState<RestoreEncryptedBackupSheet> {
  String? _selectedFilePath;
  String? _selectedFileName;
  final TextEditingController _passwordController = TextEditingController();
  bool _isRestoring = false;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final XFile? file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'Cantuang Backup',
          extensions: ['bak', 'catatuang'],
        ),
      ],
    );
    if (file != null) {
      setState(() {
        _selectedFilePath = file.path;
        _selectedFileName = file.name;
      });
      if (context.mounted) {
        TopToast.showSuccess(context, 'Berkas dipilih: ${file.name}');
      }
    }
  }

  Future<void> _submit() async {
    if (_selectedFilePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih berkas cadangan (.bak) terlebih dahulu.')),
      );
      return;
    }

    final password = _passwordController.text;
    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan kata sandi berkas cadangan.')),
      );
      return;
    }

    setState(() => _isRestoring = true);
    final result = await ref
        .read(encryptedBackupProvider.notifier)
        .restoreBackup(filePath: _selectedFilePath!, password: password);

    if (!mounted) return;
    setState(() => _isRestoring = false);

    if (result != null) {
      Navigator.of(context).pop(result);
    } else {
      final err = ref.read(encryptedBackupProvider).errorMessage ??
          'Gagal memulihkan cadangan.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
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
              'Pulihkan Cadangan Terenkripsi',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pemulihan akan menggantikan seluruh data lokal saat ini dengan isi berkas cadangan .bak.',
              style: TextStyle(fontSize: 12, color: colorScheme.error),
            ),
            const SizedBox(height: 16),

            // Tombol Utama Buka Folder Manager
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.tonal.icon(
                onPressed: _pickFile,
                icon: const Icon(Icons.folder_open_rounded, size: 20),
                label: Text(
                  _selectedFileName != null
                      ? 'Ganti Berkas (${_selectedFileName!})'
                      : 'Pilih Berkas dari Folder Manager',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),

            if (_selectedFilePath != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(Icons.insert_drive_file_outlined, color: colorScheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedFileName ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _selectedFilePath!,
                            style: TextStyle(fontSize: 11, color: colorScheme.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Kata Sandi Cadangan',
                border: OutlineInputBorder(),
                isDense: true,
                prefixIcon: Icon(Icons.lock_outline, size: 20),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: (_isRestoring || _selectedFilePath == null) ? null : _submit,
                icon: const Icon(Icons.restore),
                label: Text(
                  _isRestoring ? 'Memulihkan Data...' : 'Pulihkan Sekarang',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
