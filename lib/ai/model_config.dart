import 'package:flutter_edge_ai/flutter_edge_ai.dart';

/// One place to change the on-device model.
///
/// The model is NOT bundled in the app. It downloads once on first launch
/// with a progress bar, then runs fully offline.
class ModelConfig {
  final String name;
  final String fileName;
  final String url;
  final String sizeLabel;
  final ModelType modelType;

  const ModelConfig({
    required this.name,
    required this.fileName,
    required this.url,
    required this.sizeLabel,
    required this.modelType,
  });
}

/// Qwen3 0.6B (quantized, ~614 MB, no Hugging Face token needed).
/// To switch models, change this value only.
const ModelConfig activeModel = ModelConfig(
  name: 'Qwen3 0.6B',
  fileName: 'Qwen3-0.6B.litertlm',
  url: 'https://huggingface.co/litert-community/Qwen3-0.6B/resolve/main/Qwen3-0.6B.litertlm',
  sizeLabel: '~614 MB',
  modelType: ModelType.qwen3,
);
