import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../engine/waveform.dart';
import '../infrastructure/waveform_decoder.dart';

class WaveformState {
  const WaveformState({this.waveform, this.loading = false, this.error});
  final Waveform? waveform;
  final bool loading;
  final String? error;
  WaveformState copyWith({
    Waveform? waveform,
    bool? loading,
    String? error,
    bool clear = false,
  }) => WaveformState(
    waveform: clear ? null : waveform ?? this.waveform,
    loading: loading ?? this.loading,
    error: error,
  );
}

/// Content-keyed peak cache; large source hashing and PCM reduction use workers.
const maxWaveformCacheBytes = 32 * 1024 * 1024;
const maxWaveformCacheEntries = 12;
// Small clips retain their established synchronous content-cache contract.
// Large encoded payloads never hash on UI.
const _inlineKeyLimit = 2 * 1024 * 1024;
String _waveformDigest(String data) =>
    sha256.convert(data.codeUnits).toString();

class WaveformRepository {
  WaveformRepository({Future<Waveform> Function(String)? decode})
    : _decode = decode ?? decodeWaveform;
  final Future<Waveform> Function(String) _decode;
  final _cache = <(bool, String), (Future<Waveform>, int)>{};
  final _pending = Map<String, Future<Waveform>>.identity();
  Future<Waveform> load(String data) {
    // Web compute runs on its event loop. Preserve the established browser
    // cache policy rather than move large digest work onto that UI thread.
    if (kIsWeb) {
      if (data.length * 2 > maxWaveformCacheBytes) return _decode(data);
      return _cached((false, data), data);
    }
    // Preserve immediate content-cache delivery for small recordings.
    if (data.length <= _inlineKeyLimit) return _cached((false, data), data);
    final existing = _pending[data];
    if (existing != null) return existing;
    final future = _load(data);
    _pending[data] = future;
    // Remove encoded source references once preparation settles. Cached keys
    // use digests for large recordings, including those above the cache budget.
    future.then<void>(
      (_) {
        if (identical(_pending[data], future)) _pending.remove(data);
      },
      onError: (Object _, StackTrace _) {
        if (identical(_pending[data], future)) _pending.remove(data);
      },
    );
    return future;
  }

  Future<Waveform> _load(String data) async {
    final digest = await compute(_waveformDigest, data);
    return _cached((true, digest), data);
  }

  Future<Waveform> _cached((bool, String) key, String data) {
    final cached = _cache[key];
    if (cached != null) return cached.$1;
    // Preserve existing byte/count eviction semantics. An oversized recording
    // may occupy the cache alone because no encoded payload is retained there.
    final charge = (data.length * 2).clamp(0, maxWaveformCacheBytes);
    while (_cache.isNotEmpty &&
        (_cache.length >= maxWaveformCacheEntries ||
            _cache.values.fold<int>(0, (n, item) => n + item.$2) + charge >
                maxWaveformCacheBytes)) {
      _cache.remove(_cache.keys.first);
    }
    final future = _decode(data);
    _cache[key] = (future, charge);
    // Failures are not reusable results. Keep the original future/error for its
    // callers, but permit a later request to retry a transient decoder failure.
    future.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {
        if (identical(_cache[key]?.$1, future)) _cache.remove(key);
      },
    );
    return future;
  }
}

class WaveformCubit extends Cubit<WaveformState> {
  WaveformCubit(this.repository) : super(const WaveformState());
  final WaveformRepository repository;
  int _generation = 0;
  Future<void> load(String data) async {
    final generation = ++_generation;
    emit(state.copyWith(loading: true, clear: true));
    try {
      final waveform = await repository.load(data);
      if (!isClosed && generation == _generation) {
        emit(state.copyWith(waveform: waveform, loading: false));
      }
    } catch (_) {
      if (!isClosed && generation == _generation) {
        emit(state.copyWith(loading: false, error: 'Waveform unavailable'));
      }
    }
  }
}
