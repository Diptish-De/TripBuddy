import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/local_store.dart';
import '../../../../core/data/trip_collection_notifier.dart';
import '../../../../core/supabase/supabase_config.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/message_entity.dart';

const _uuid = Uuid();
const _historyLimit = 300;

class ChatNotifier extends StateNotifier<AsyncValue<List<MessageEntity>>> {
  ChatNotifier(this.ref, this.tripId) : super(const AsyncLoading()) {
    isCloud = isCloudSession(ref);
    refresh();
    if (isCloud) _subscribe();
  }

  final Ref ref;
  final String tripId;
  late final bool isCloud;
  RealtimeChannel? _channel;

  SupabaseClient get _db => SupabaseConfig.client!;
  String get _uid => ref.read(authProvider).user?.id ?? '';

  List<MessageEntity> get _messages => state.valueOrNull ?? const [];

  MessageEntity _fromRow(Map<String, dynamic> map) {
    final senderId = map['sender_id'] as String? ?? '';
    return MessageEntity(
      id: map['id'] as String,
      tripId: tripId,
      userId: senderId,
      userName: '',
      content: map['text'] as String? ?? '',
      messageType: senderId == 'system' ? 'system' : 'text',
      createdAt: DateTime.tryParse(map['timestamp'] as String? ?? '')?.toLocal() ?? DateTime.now(),
    );
  }

  Future<void> refresh({bool throwOnError = false}) async {
    if (!isCloud) {
      state = AsyncData(List.of(LocalStore.listFor(LocalStore.messages, tripId)));
      return;
    }
    try {
      final rows = await _db
          .from('messages')
          .select()
          .eq('trip_id', tripId)
          .order('timestamp', ascending: false)
          .limit(_historyLimit);
      final loaded = rows.map(_fromRow).toList().reversed.toList();
      // Keep any of our messages that are still sending or failed.
      final unsent = _messages.where((m) => (m.isPending || m.isFailed) && !loaded.any((l) => l.id == m.id));
      if (mounted) state = AsyncData([...loaded, ...unsent]);
    } catch (e, st) {
      debugPrint('[ChatNotifier] load failed: $e');
      if (mounted) {
        state = state.hasValue
            ? AsyncValue<List<MessageEntity>>.error(e, st).copyWithPrevious(state)
            : AsyncError<List<MessageEntity>>(e, st);
      }
      if (throwOnError) rethrow;
    }
  }

  void _subscribe() {
    try {
      final channel = _db.channel('chat:$tripId:${DateTime.now().microsecondsSinceEpoch}');
      channel
        ..onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'trip_id',
            value: tripId,
          ),
          callback: (payload) {
            if (!mounted || payload.newRecord.isEmpty) return;
            final incoming = _fromRow(payload.newRecord);
            final current = _messages;
            final index = current.indexWhere((m) => m.id == incoming.id);
            if (index != -1) {
              state = AsyncData([...current]..[index] = incoming);
            } else {
              state = AsyncData([...current, incoming]);
            }
          },
        )
        ..subscribe();
      _channel = channel;
    } catch (e) {
      debugPrint('[ChatNotifier] realtime subscribe failed: $e');
    }
  }

  Future<void> sendMessage(String content) async {
    final text = content.trim();
    if (text.isEmpty) return;
    final message = MessageEntity(
      id: _uuid.v4(),
      tripId: tripId,
      userId: _uid,
      userName: '',
      content: text,
      createdAt: DateTime.now(),
      isPending: isCloud,
    );
    state = AsyncData([..._messages, message]);

    if (!isCloud) {
      LocalStore.listFor(LocalStore.messages, tripId).add(message);
      return;
    }
    await _deliver(message);
  }

  Future<void> retry(String messageId) async {
    final message = _messages.where((m) => m.id == messageId).firstOrNull;
    if (message == null) return;
    _replace(message.copyWith(isPending: true, isFailed: false));
    await _deliver(message);
  }

  Future<void> _deliver(MessageEntity message) async {
    try {
      await _db.from('messages').insert({
        'id': message.id,
        'trip_id': tripId,
        'sender_id': message.userId,
        'text': message.content,
      });
      _markDelivered(message.id);
    } on PostgrestException catch (e) {
      // 23505 = the first attempt actually reached the server; treat as sent.
      if (e.code == '23505') {
        _markDelivered(message.id);
        return;
      }
      _replace(message.copyWith(isPending: false, isFailed: true));
      rethrow;
    } catch (e) {
      _replace(message.copyWith(isPending: false, isFailed: true));
      rethrow;
    }
  }

  void _markDelivered(String id) {
    final current = _messages.where((m) => m.id == id).firstOrNull;
    if (current != null && current.isPending) _replace(current.copyWith(isPending: false));
  }

  void _replace(MessageEntity message) {
    if (!mounted) return;
    final current = _messages;
    final index = current.indexWhere((m) => m.id == message.id);
    if (index == -1) return;
    state = AsyncData([...current]..[index] = message);
  }

  void discard(String messageId) {
    if (!mounted) return;
    state = AsyncData(_messages.where((m) => m.id != messageId).toList());
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) SupabaseConfig.client?.removeChannel(channel);
    super.dispose();
  }
}

final chatProvider = StateNotifierProvider.autoDispose
    .family<ChatNotifier, AsyncValue<List<MessageEntity>>, String>(
  (ref, tripId) => ChatNotifier(ref, tripId),
);
