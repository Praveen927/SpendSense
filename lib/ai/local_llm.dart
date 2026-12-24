import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';

import 'model_config.dart';

/// Thin wrapper around the on-device model (flutter_edge_ai + LiteRT-LM).
///
/// Everything runs on the phone. No network call happens after the one-time
/// model download.
class LocalLlm {
  bool _initialized = false;

  Future<void> _ensureInit() async {
    if (_initialized) return;
    await FlutterEdgeAi.initialize(
      inferenceEngines: const [LiteRtLmEngine()],
    );
    _initialized = true;
  }

  /// True when a model file is installed on this device.
  bool get isInstalled => FlutterEdgeAi.activeModelSpec != null;

  /// Download the model once. [onProgress] gets 0..100.
  Future<void> downloadModel(void Function(int percent) onProgress) async {
    await _ensureInit();
    await FlutterEdgeAi.installModel(
      modelType: activeModel.modelType,
      fileType: ModelFileType.litertlm,
    )
        .fromNetwork(activeModel.url)
        .withProgress(onProgress)
        .install();
  }

  /// Delete the installed model to free space.
  Future<void> removeModel() async {
    await _ensureInit();
    await FlutterEdgeAi.uninstallModel(activeModel.fileName);
    await FlutterEdgeAi.clearActiveInferenceIdentity();
  }

  /// One-shot text generation. Returns the full reply as a string.
  Future<String> generate({
    required String system,
    required String user,
    int maxOutputTokens = 256,
  }) async {
    await _ensureInit();
    final model = await FlutterEdgeAi.getActiveModel(
      maxTokens: 2048,
      maxConcurrentSessions: 1,
    );
    try {
      final chat = await model.openChat(
        systemInstruction: system,
        maxOutputTokens: maxOutputTokens,
        enableThinking: false,
      );
      try {
        await chat.addQueryChunk(Message.text(text: user, isUser: true));
        final buffer = StringBuffer();
        await for (final response in chat.generateChatResponseAsync()) {
          if (response is TextResponse) {
            buffer.write(response.token);
          }
        }
        return buffer.toString();
      } finally {
        await chat.close();
      }
    } finally {
      await model.close();
    }
  }
}
