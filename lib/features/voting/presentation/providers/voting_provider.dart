import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/local_store.dart';
import '../../../../core/data/trip_collection_notifier.dart';
import '../../../../core/utils/errors.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/poll_entity.dart';

const _uuid = Uuid();

class VotingNotifier extends TripCollectionNotifier<PollEntity> {
  VotingNotifier(super.ref, super.tripId);

  @override
  List<String> get tripTables => const ['polls'];

  @override
  List<String> get childTables => const ['poll_options', 'poll_votes'];

  @override
  List<PollEntity> get localItems => LocalStore.listFor(LocalStore.polls, tripId);

  @override
  String idOf(PollEntity item) => item.id;

  @override
  List<PollEntity> sortItems(List<PollEntity> items) => [...items]
    ..sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });

  @override
  Future<List<PollEntity>> fetchCloud() async {
    final rows = await db
        .from('polls')
        .select('*, options:poll_options(*, votes:poll_votes(*))')
        .eq('trip_id', tripId);
    final names = ref.read(tripMemberNamesProvider(tripId));

    return rows.map((map) {
      final pollId = map['id'] as String;
      final createdBy = map['created_by'] as String? ?? '';
      final options = (map['options'] as List? ?? const []).map((o) {
        final optId = o['id'] as String;
        return PollOptionEntity(
          id: optId,
          pollId: pollId,
          optionText: o['text'] as String? ?? '',
          sortOrder: (o['sort_order'] as num?)?.toInt() ?? 0,
          votes: (o['votes'] as List? ?? const []).map((v) {
            final uid = v['user_id'] as String;
            return PollVoteEntity(
              id: v['id'] as String,
              optionId: optId,
              userId: uid,
              userName: names[uid] ?? 'Former member',
            );
          }).toList(),
        );
      }).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

      return PollEntity(
        id: pollId,
        tripId: tripId,
        question: map['question'] as String? ?? '',
        allowMultiple: map['is_multiple_choice'] as bool? ?? false,
        isActive: map['is_active'] as bool? ?? true,
        createdBy: createdBy,
        createdByName: names[createdBy] ?? 'Former member',
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        options: options,
      );
    }).toList();
  }

  Future<void> createPoll({
    required String question,
    required List<String> options,
    bool allowMultiple = false,
  }) async {
    final clean = options.map((o) => o.trim()).where((o) => o.isNotEmpty).toList();
    if (clean.length < 2) throw const AppException('Add at least two options.');

    if (isCloud) {
      final poll = await db
          .from('polls')
          .insert({
            'trip_id': tripId,
            'question': question,
            'is_multiple_choice': allowMultiple,
            'created_by': currentUserId,
          })
          .select('id')
          .single();
      final pollId = poll['id'] as String;
      try {
        await db.from('poll_options').insert([
          for (var i = 0; i < clean.length; i++) {'poll_id': pollId, 'text': clean[i], 'sort_order': i},
        ]);
      } catch (_) {
        await db.from('polls').delete().eq('id', pollId);
        rethrow;
      }
      await refresh();
      return;
    }

    final pollId = _uuid.v4();
    localItems.add(PollEntity(
      id: pollId,
      tripId: tripId,
      question: question,
      allowMultiple: allowMultiple,
      createdBy: currentUserId,
      createdByName: LocalStore.currentUserName,
      createdAt: DateTime.now(),
      options: [
        for (var i = 0; i < clean.length; i++)
          PollOptionEntity(id: _uuid.v4(), pollId: pollId, optionText: clean[i], sortOrder: i),
      ],
    ));
    emitLocal();
  }

  /// Tapping an option you voted for removes your vote; otherwise it votes
  /// (replacing your previous choice on single-choice polls).
  Future<void> vote(String pollId, String optionId) async {
    final uid = currentUserId;
    final previous = items;
    final poll = previous.where((p) => p.id == pollId).firstOrNull;
    if (poll == null || !poll.isActive) return;
    final option = poll.options.where((o) => o.id == optionId).firstOrNull;
    if (option == null) return;

    // Decide from the state *before* the optimistic update.
    final removing = option.hasVoted(uid);
    final myName = ref.read(tripMemberNamesProvider(tripId))[uid] ?? LocalStore.currentUserName;

    final updatedPoll = poll.copyWith(
      options: poll.options.map((o) {
        if (o.id == optionId) {
          return o.copyWith(
            votes: removing
                ? o.votes.where((v) => v.userId != uid).toList()
                : [...o.votes, PollVoteEntity(id: _uuid.v4(), optionId: o.id, userId: uid, userName: myName)],
          );
        }
        if (!removing && !poll.allowMultiple) {
          return o.copyWith(votes: o.votes.where((v) => v.userId != uid).toList());
        }
        return o;
      }).toList(),
    );
    setItems([for (final p in previous) p.id == pollId ? updatedPoll : p]);

    if (isCloud) {
      try {
        if (removing) {
          await db.from('poll_votes').delete().eq('option_id', optionId).eq('user_id', uid);
        } else {
          if (!poll.allowMultiple) {
            await db
                .from('poll_votes')
                .delete()
                .eq('user_id', uid)
                .inFilter('option_id', poll.options.map((o) => o.id).toList());
          }
          await db.from('poll_votes').insert({'option_id': optionId, 'user_id': uid});
        }
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    final list = localItems;
    final i = list.indexWhere((p) => p.id == pollId);
    if (i != -1) list[i] = updatedPoll;
  }

  Future<void> setActive(String pollId, bool active) async {
    final previous = items;
    setItems([for (final p in previous) p.id == pollId ? p.copyWith(isActive: active) : p]);
    if (isCloud) {
      try {
        final updated = await db.from('polls').update({'is_active': active}).eq('id', pollId).select('id');
        if (updated.isEmpty) throw const AppException("You can't change this poll.");
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    final list = localItems;
    final i = list.indexWhere((p) => p.id == pollId);
    if (i != -1) list[i] = list[i].copyWith(isActive: active);
  }

  Future<void> deletePoll(String pollId) async {
    final previous = items;
    setItems(previous.where((p) => p.id != pollId).toList());
    if (isCloud) {
      try {
        final deleted = await db.from('polls').delete().eq('id', pollId).select('id');
        if (deleted.isEmpty) throw const AppException('Only the poll creator can delete it.');
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    localItems.removeWhere((p) => p.id == pollId);
  }
}

final votingProvider = StateNotifierProvider.autoDispose
    .family<VotingNotifier, AsyncValue<List<PollEntity>>, String>(
  (ref, tripId) => VotingNotifier(ref, tripId),
);
