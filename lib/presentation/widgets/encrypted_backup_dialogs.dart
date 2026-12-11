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
        .createBackup(password: pwd);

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
    final colorScheme = Theme.of(context).colorScheme;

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
  final TextEditingController _pathController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isRestoring = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(encryptedBackupProvider.notifier).refreshFiles();
      final files = ref.read(encryptedBackupProvider).availableFiles;
      if (files.isNotEmpty && _pathController.text.isEmpty && mounted) {
        setState(() => _pathController.text = files.first.path);
      }
    });
  }

  @override
  void dispose() {
    _pathController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final path = _pathController.text.trim();
    final password = _passwordController.text;

    if (path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih atau masukkan path berkas .bak.')),
      );
      return;
    }

    if (password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan kata sandi berkas cadangan.')),
      );
      return;
    }

    setState(() => _isRestoring = true);
    final result = await ref
        .read(encryptedBackupProvider.notifier)
        .restoreBackup(filePath: path, password: password);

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
    final state = ref.watch(encryptedBackupProvider);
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
              'Pemulihan akan menggantikan seluruh data lokal saat ini dengan isi berkas cadangan .catatuang.bak.',
              style: TextStyle(fontSize: 12, color: colorScheme.error),
            ),
            const SizedBox(height: 12),
            // Tombol Browse File Manual
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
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
                      _pathController.text = file.path;
                    });
                    if (context.mounted) {
                      TopToast.showSuccess(
                        context,
                        'Berkas dipilih: ${file.name}',
                      );
                    }
                  }
                },
                icon: const Icon(Icons.folder_open_outlined, size: 18),
                label: const Text('Pilih Berkas Lain dari Penyimpanan (Browse)'),
              ),
            ),
            const SizedBox(height: 12),
            if (state.availableFiles.isNotEmpty) ...[
              const Text(
                'Berkas Cadangan di Perangkat:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              ...state.availableFiles.map((f) {
                final name = f.path.split(RegExp(r'[/\\]')).last;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text(name),
                  subtitle: Text(
                    f.path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                  onTap: () => setState(() => _pathController.text = f.path),
                );
              }),
              const Divider(height: 18),
            ],
            TextField(
              controller: _pathController,
              decoration: const InputDecoration(
                labelText: 'Path Berkas (.catatuang.bak)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Kata Sandi Cadangan',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _isRestoring ? null : _submit,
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
