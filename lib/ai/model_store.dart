import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Downloads the small embedding model once, then it works fully offline.
/// MiniLM-L6 INT8 for arm64 (~23 MB) + its vocabulary (~230 KB).
class ModelStore {
  // Pinned to a commit so an upstream change cannot silently swap the files.
  static const _revision = '1110a243fdf4706b3f48f1d95db1a4f5529b4d41';
  static const _base =
      'https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2/resolve/$_revision/';
  static const _modelUrl = '${_base}onnx/model_qint8_arm64.onnx';
  static const _vocabUrl = '${_base}vocab.txt';
  static const _modelBytes = 23026053; // integrity check instead of a hash
  static const _vocabLines = 30522;

  Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationSupportDirectory()).path}/models');
    return d.create(recursive: true);
  }

  Future<File> cacheFile() async =>
      File('${(await getApplicationSupportDirectory()).path}/embeddings.json');

  Future<(File, File)?> existing() async {
    final d = await _dir();
    final m = File('${d.path}/model.onnx'), v = File('${d.path}/vocab.txt');
    return (await m.exists() && await v.exists()) ? (m, v) : null;
  }

  /// Returns the files, downloading what is missing. [onProgress] gets 0..1.
  Future<(File, File)> ensure(void Function(double) onProgress) async {
    final have = await existing();
    if (have != null) return have;
    final d = await _dir();
    final vocab = File('${d.path}/vocab.txt'), model = File('${d.path}/model.onnx');
    if (!await vocab.exists()) {
      await _get(_vocabUrl, vocab, (_) {});
      if ((await vocab.readAsLines()).length < _vocabLines) {
        await vocab.delete();
        throw const FormatException('Vocabulary download was incomplete.');
      }
    }
    await _get(_modelUrl, model, onProgress);
    if (await model.length() != _modelBytes) {
      await model.delete();
      throw const FormatException('Model download was incomplete. Try again.');
    }
    return (model, vocab);
  }

  Future<void> _get(String url, File dest, void Function(double) onProgress) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final part = File('${dest.path}.part');
    try {
      final res = await (await client.getUrl(Uri.parse(url))).close();
      if (res.statusCode != 200) {
        throw HttpException('Download failed (HTTP ${res.statusCode})');
      }
      final total = res.contentLength;
      var got = 0;
      final sink = part.openWrite();
      // A connection that goes silent must fail, not spin forever.
      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) onProgress(got / total);
      }
      await sink.close();
      await part.rename(dest.path); // only a finished file gets the final name
    } finally {
      client.close();
      if (await part.exists() && !await dest.exists()) await part.delete();
    }
  }
}
