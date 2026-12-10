import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/local_store.dart';
import '../../../../core/data/trip_collection_notifier.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/note_entity.dart';

const _uuid = Uuid();

class NotesNotifier extends TripCollectionNotifier<NoteEntity> {
  NotesNotifier(super.ref, super.tripId);

  @override
  List<String> get tripTables => const ['notes'];

  @override
  List<NoteEntity> get localItems => LocalStore.listFor(LocalStore.notes, tripId);

  @override
  String idOf(NoteEntity item) => item.id;

  @override
  List<NoteEntity> sortItems(List<NoteEntity> items) => [...items]
    ..sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });

  @override
  Future<List<NoteEntity>> fetchCloud() async {
    final rows = await db.from('notes').select().eq('trip_id', tripId);
    final names = ref.read(tripMemberNamesProvider(tripId));
    return rows.map((map) {
      final addedBy = map['created_by'] as String? ?? '';
      final created = DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now();
      return NoteEntity(
        id: map['id'] as String,
        tripId: tripId,
        title: map['title'] as String? ?? '',
        content: map['content'] as String? ?? '',
        isPinned: map['is_pinned'] as bool? ?? false,
        addedBy: addedBy,
        addedByName: names[addedBy] ?? 'Former member',
        createdAt: created,
        updatedAt: created,
      );
    }).toList();
  }

  Future<void> addNote({required String title, required String content}) async {
    if (isCloud) {
      await db.from('notes').insert({
        'trip_id': tripId,
        'title': title,
        'content': content,
        'created_by': currentUserId,
        'is_pinned': false,
      });
      await refresh();
      return;
    }
    localItems.add(NoteEntity(
      id: _uuid.v4(),
      tripId: tripId,
      title: title,
      content: content,
      addedBy: currentUserId,
      addedByName: LocalStore.currentUserName,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    ));
    emitLocal();
  }

  Future<void> updateNote(String noteId, {required String title, required String content}) async {
    if (isCloud) {
      await db.from('notes').update({'title': title, 'content': content}).eq('id', noteId);
      await refresh();
      return;
    }
    final list = localItems;
    final i = list.indexWhere((n) => n.id == noteId);
    if (i != -1) list[i] = list[i].copyWith(title: title, content: content, updatedAt: DateTime.now());
    emitLocal();
  }

  Future<void> togglePin(String noteId) async {
    final previous = items;
    final note = previous.where((n) => n.id == noteId).firstOrNull;
    if (note == null) return;
    final updated = note.copyWith(isPinned: !note.isPinned);
    setItems([for (final n in previous) n.id == noteId ? updated : n]);

    if (isCloud) {
      try {
        await db.from('notes').update({'is_pinned': updated.isPinned}).eq('id', noteId);
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    final list = localItems;
    final i = list.indexWhere((n) => n.id == noteId);
    if (i != -1) list[i] = updated;
  }

  Future<void> deleteNote(String noteId) async {
    final previous = items;
    setItems(previous.where((n) => n.id != noteId).toList());
    if (isCloud) {
      try {
        await db.from('notes').delete().eq('id', noteId);
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    localItems.removeWhere((n) => n.id == noteId);
  }
}

final notesProvider = StateNotifierProvider.autoDispose
    .family<NotesNotifier, AsyncValue<List<NoteEntity>>, String>(
  (ref, tripId) => NotesNotifier(ref, tripId),
);
