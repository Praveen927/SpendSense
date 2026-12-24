import 'package:flutter/material.dart';

import '../ai/model_config.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;
  int _percent = 0;
  String? _status;

  AppController get controller => AppController.instance;

  Future<void> _download() async {
    setState(() {
      _busy = true;
      _percent = 0;
      _status = null;
    });
    try {
      await controller.downloadModel((p) {
        if (mounted) setState(() => _percent = p);
      });
      if (mounted) setState(() => _status = 'Model installed. Offline AI is ready.');
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Download failed. Check your network and retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    setState(() => _busy = true);
    try {
      await controller.removeModel();
      if (mounted) setState(() => _status = 'Model removed from this device.');
    } catch (_) {
      if (mounted) setState(() => _status = 'Could not remove the model.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    try {
      final path = await controller.exportBackup();
      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.card,
          title: const Text('Backup saved',
              style: TextStyle(color: AppColors.text)),
          content: Text(
            'Your data was saved as JSON on this phone:\n\n$path',
            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK', style: TextStyle(color: AppColors.emerald)),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e is UnsupportedError
          ? (e.message ?? 'Backup export is not available here.')
          : 'Could not export the backup.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final installed = controller.modelInstalled;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Settings',
                    style: TextStyle(
                        color: AppColors.text,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                const Text('Private. Offline-first. Effortless.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12)),
                const SizedBox(height: 16),
                AppCard(
                  borderColor: installed
                      ? AppColors.emerald.withValues(alpha: 0.35)
                      : AppColors.border,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.memory,
                              color: installed
                                  ? AppColors.emerald
                                  : AppColors.muted),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text('On-device AI model',
                                style: TextStyle(
                                    color: AppColors.text,
                                    fontWeight: FontWeight.w600)),
                          ),
                          TagBadge(installed ? 'Installed' : 'Not installed'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${activeModel.name} (${activeModel.sizeLabel}). '
                        'Runs fully on this phone. No cloud calls.',
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12.5, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      if (_busy) ...[
                        LinearProgressIndicator(
                          value: _percent / 100,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(8),
                          backgroundColor: AppColors.border,
                          color: AppColors.emerald,
                        ),
                        const SizedBox(height: 6),
                        Text('Downloading $_percent%',
                            style: const TextStyle(
                                color: AppColors.emerald, fontSize: 11.5)),
                      ] else if (installed)
                        OutlinedButton.icon(
                          onPressed: _remove,
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: const Text('Remove model'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.muted,
                            side: const BorderSide(color: AppColors.border),
                          ),
                        )
                      else
                        FilledButton.icon(
                          onPressed: _download,
                          icon: const Icon(Icons.download, size: 16),
                          label: Text('Download model (${activeModel.sizeLabel})'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            foregroundColor: AppColors.bg,
                          ),
                        ),
                      if (_status != null) ...[
                        const SizedBox(height: 8),
                        Text(_status!,
                            style: const TextStyle(
                                color: AppColors.muted, fontSize: 11.5)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Data & backup',
                          style: TextStyle(
                              color: AppColors.text,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      const Text(
                        'All expenses stay in a local SQLite database on this '
                        'device. Nothing is uploaded.',
                        style: TextStyle(
                            color: AppColors.muted, fontSize: 12.5, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _export,
                        icon: const Icon(Icons.file_download_outlined, size: 16),
                        label: const Text('Export backup (JSON)'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.text,
                          side: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Learned keyword rules',
                          style: TextStyle(
                              color: AppColors.text,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      FutureBuilder(
                        future: controller.db.keywordRules(),
                        builder: (context, snapshot) {
                          final rules = snapshot.data ?? const [];
                          if (rules.isEmpty) {
                            return const Text(
                              'When you fix a category by hand, SpendSense '
                              'remembers the word. It will categorise better '
                              'next time.',
                              style: TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 12.5,
                                  height: 1.5),
                            );
                          }
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final r in rules)
                                PillChip(
                                  label:
                                      '${r.keyword} → ${controller.categoryById[r.categoryId]?.name ?? 'Misc'}',
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Center(
                  child: Text('SpendSense 0.1.0 • MVP',
                      style: TextStyle(color: AppColors.faint, fontSize: 11)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
