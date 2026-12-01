import '../../../core/generation/contracts/studio_generation_stopped.dart';
import '../../script_studio/data/codex_rpc_client.dart';

import '../application/use_cases/director_spend_operation.dart';
import '../domain/director_spend.dart';

// Only a few RPC threads are active concurrently; do not retain every past ID.
const directorSpendTrackedThreads = 64;

/// A transport-only decorator: every vision/segmenter call uses the text
/// channel; a dedicated image connection uses the image channel. No response,
/// input, approval, model choice or document content is substituted.
class DirectorSpendRpc implements CodexRpc {
  DirectorSpendRpc(this.inner, this.operation, this.kind);
  final CodexRpc inner;
  final DirectorSpendOperation operation;
  final DirectorSpendKind kind;
  String? _account;
  final Map<String, String> _models = {};
  @override
  Stream<Map<String, dynamic>> get events => inner.events;
  @override
  Future<void> connect() => inner.connect();
  @override
  Future<void> close() async {
    _models.clear();
    await inner.close();
  }

  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method != 'turn/start') {
      final response = await inner.request(method, params);
      if (method == 'account/read') {
        final account = response['account'];
        final checked = account is Map
            ? Map<String, dynamic>.from(account)
            : null;
        operation.observeAccount(checked);
        try {
          _account = checked == null ? null : directorSpendAccount(checked);
        } on FormatException {
          _account = null;
        }
      }
      if (method == 'thread/start' &&
          response['thread'] is Map &&
          params['model'] is String) {
        final id = (response['thread'] as Map)['id'];
        if (id is String) {
          _models[id] = params['model'] as String;
          while (_models.length > directorSpendTrackedThreads) {
            _models.remove(_models.keys.first);
          }
        }
      }
      return response;
    }
    final account = _account;
    final model = params['model'] ?? _models[params['threadId']];
    if (account == null || model is! String) {
      throw const StudioGenerationStopped(directorSpendUnavailable);
    }
    final permit = await operation.reserve(
      kind,
      model: model,
      account: account,
    );
    try {
      operation.checkPermit(permit);
      final response = await inner.request(method, params);
      await operation.settle(permit, DirectorSpendOutcome.accepted);
      return response;
    } catch (_) {
      // Even a rejected dispatch or unknown result stays charged. Persistence
      // errors fail closed, and restarting never restores this slot.
      await operation.settle(permit, DirectorSpendOutcome.uncertain);
      rethrow;
    }
  }
}
