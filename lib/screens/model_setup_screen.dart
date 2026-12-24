import 'package:flutter/material.dart';

import '../ai/model_config.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// First-launch screen: download the small on-device AI model once.
class ModelSetupScreen extends StatefulWidget {
  const ModelSetupScreen({super.key});

  @override
  State<ModelSetupScreen> createState() => _ModelSetupScreenState();
}

class _ModelSetupScreenState extends State<ModelSetupScreen> {
  bool _downloading = false;
  int _percent = 0;
  String? _error;

  Future<void> _startDownload() async {
    setState(() {
      _downloading = true;
      _error = null;
      _percent = 0;
    });
    try {
      await AppController.instance.downloadModel((percent) {
        if (mounted) setState(() => _percent = percent);
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Download failed. Check your internet connection and try again.';
          _downloading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppController.instance;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.bolt_rounded,
                  color: AppColors.emerald, size: 40),
              const SizedBox(height: 12),
              const Text(
                'SpendSense',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              const TagBadge('Private & Local AI'),
              const SizedBox(height: 20),
              const Text(
                'Type your expenses in normal words. Everything is stored on '
                'your phone, and the AI runs on your phone too.',
                style: TextStyle(color: AppColors.muted, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 28),
              AppCard(
                borderColor: AppColors.emerald.withValues(alpha: 0.4),
                background: AppColors.emerald.withValues(alpha: 0.08),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.memory, color: AppColors.emerald),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'One-time setup: ${activeModel.name}',
                            style: const TextStyle(
                                color: AppColors.text,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The AI model (${activeModel.sizeLabel}) downloads once. '
                      'After that, SpendSense works fully offline. No account, '
                      'no cloud, no data leaves your phone.',
                      style: const TextStyle(
                          color: AppColors.muted, fontSize: 13, height: 1.5),
                    ),
                    const SizedBox(height: 14),
                    if (_downloading) ...[
                      LinearProgressIndicator(
                        value: _percent / 100,
                        backgroundColor: AppColors.border,
                        color: AppColors.emerald,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      const SizedBox(height: 8),
                      Text('Downloading $_percent%',
                          style: const TextStyle(
                              color: AppColors.emerald, fontSize: 12)),
                    ] else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _startDownload,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.emerald,
                            foregroundColor: AppColors.bg,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: Text('Download AI model (${activeModel.sizeLabel})'),
                        ),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!,
                          style: const TextStyle(
                              color: AppColors.red, fontSize: 12)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (!_downloading)
                TextButton(
                  onPressed: () => controller.skipModelSetup(true),
                  child: const Text(
                    'Skip for now (use simple rules only)',
                    style: TextStyle(color: AppColors.muted),
                  ),
                ),
              const Spacer(),
              const Text(
                'Simple sentences like "Spent ₹250 on lunch" work even '
                'without the AI model.',
                style: TextStyle(color: AppColors.faint, fontSize: 12),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
