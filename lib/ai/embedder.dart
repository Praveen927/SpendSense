import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'wordpiece.dart';

/// Turns text into a unit-length meaning vector.
abstract class Embedder {
  Future<Float32List> embed(String text);
}

/// MiniLM-L6 (INT8) running through ONNX Runtime. Inference happens in the
/// native plugin, so the UI isolate is never blocked.
class OnnxEmbedder implements Embedder {
  OnnxEmbedder._(this._session, this._tok);
  final OrtSession _session;
  final WordPiece _tok;
  static const dim = 384;

  static Future<OnnxEmbedder> load(File model, File vocab) async {
    final session = await OnnxRuntime().createSession(model.path);
    return OnnxEmbedder._(session, WordPiece(await vocab.readAsLines()));
  }

  @override
  Future<Float32List> embed(String text) async {
    final ids = _tok.encode(text);
    final n = ids.length;
    final inputs = <String, OrtValue>{
      'input_ids': await OrtValue.fromList(Int64List.fromList(ids), [1, n]),
      'attention_mask':
          await OrtValue.fromList(Int64List.fromList(List.filled(n, 1)), [1, n]),
      if (_session.inputNames.contains('token_type_ids'))
        'token_type_ids':
            await OrtValue.fromList(Int64List.fromList(List.filled(n, 0)), [1, n]),
    };
    final out = await _session.run(inputs);
    final flat = await out[_session.outputNames.first]!.asFlattenedList();
    final v = Float32List(dim); // mean over tokens
    for (var t = 0; t < n; t++) {
      for (var d = 0; d < dim; d++) {
        v[d] += (flat[t * dim + d] as num).toDouble() / n;
      }
    }
    final norm = sqrt(v.fold<double>(0, (a, b) => a + b * b));
    if (norm > 0) {
      for (var d = 0; d < dim; d++) {
        v[d] /= norm;
      }
    }
    for (final x in [...inputs.values, ...out.values]) {
      await x.dispose();
    }
    return v;
  }
}
