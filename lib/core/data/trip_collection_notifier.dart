import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../supabase/supabase_config.dart';

/// True when the signed-in user is on the real backend (not demo mode).
bool isCloudSession(Ref ref) {
  final auth = ref.read(authProvider);
  return !auth.isDemo && SupabaseConfig.client?.auth.currentUser != null;
}

/// Base for every list that belongs to one trip (itinerary, expenses, …).
///
/// * Cloud mode: loads from Supabase and listens to realtime changes so that
///   edits made by friends show up automatically.
/// * Demo mode: reads/writes an in-memory list.
///
/// Mutations in subclasses should throw on failure — never silently fall back
/// to local data — so the UI can tell the user something didn't save.
abstract class TripCollectionNotifier<T> extends StateNotifier<AsyncValue<List<T>>> {
  TripCollectionNotifier(this.ref, this.tripId) : super(const AsyncLoading()) {
    isCloud = isCloudSession(ref);
    refresh();
    if (isCloud) _subscribe();
  }

  final Ref ref;
  final String tripId;
  late final bool isCloud;

  RealtimeChannel? _channel;
  Timer? _debounce;
  int _loadToken = 0;

  SupabaseClient get db => SupabaseConfig.client!;
  String get currentUserId => ref.read(authProvider).user?.id ?? '';

  /// Loads the list from Supabase.
  Future<List<T>> fetchCloud();

  /// The mutable in-memory list used in demo mode.
  List<T> get demoItems;

  /// Tables that have a `trip_id` column and feed this list.
  List<String> get tripTables;

  /// Child tables without `trip_id` (e.g. expense_splits) that also feed it.
  List<String> get childTables => const [];

  String idOf(T item);

  List<T> sortItems(List<T> items) => items;

  List<T> get items => state.valueOrNull ?? const [];

  /// Reloads data. With [throwOnError] the error is rethrown (for pull-to-refresh).
  Future<void> refresh({bool throwOnError = false}) async {
    if (!isCloud) {
      emitDemo();
      return;
    }
    final token = ++_loadToken;
    try {
      final data = await fetchCloud();
      if (!mounted || token != _loadToken) return;
      state = AsyncData(sortItems(data));
    } catch (e, st) {
      debugPrint('[$runtimeType] load failed: $e');
      if (mounted && token == _loadToken) {
        state = state.hasValue
            ? AsyncValue<List<T>>.error(e, st).copyWithPrevious(state)
            : AsyncError<List<T>>(e, st);
      }
      if (throwOnError) rethrow;
    }
  }

  void emitDemo() {
    if (!mounted) return;
    state = AsyncData(sortItems(List<T>.of(demoItems)));
  }

  /// Replaces the visible list immediately (optimistic update).
  void setItems(List<T> items) {
    if (!mounted) return;
    state = AsyncData(sortItems(items));
  }

  void _scheduleRefresh() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) refresh();
    });
  }

  void _subscribe() {
    try {
      final name = 'trip:$tripId:$runtimeType:${DateTime.now().microsecondsSinceEpoch}';
      final channel = db.channel(name);
      for (final table in tripTables) {
        channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'trip_id',
            value: tripId,
          ),
          callback: (_) => _scheduleRefresh(),
        );
        // Delete events can't be filtered server-side; only react to rows we show.
        channel.onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: table,
          callback: (payload) {
            final id = payload.oldRecord['id']?.toString();
            if (id == null || items.any((i) => idOf(i) == id)) _scheduleRefresh();
          },
        );
      }
      for (final table in childTables) {
        channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (_) => _scheduleRefresh(),
        );
      }
      channel.subscribe((status, error) {
        if (error != null) debugPrint('[$runtimeType] realtime: $status $error');
      });
      _channel = channel;
    } catch (e) {
      debugPrint('[$runtimeType] realtime subscribe failed: $e');
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final channel = _channel;
    if (channel != null) {
      SupabaseConfig.client?.removeChannel(channel);
    }
    super.dispose();
  }
}
