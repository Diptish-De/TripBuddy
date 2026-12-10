import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/local_store.dart';
import '../../../../core/data/trip_collection_notifier.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/itinerary_item_entity.dart';

const _uuid = Uuid();

class ItineraryNotifier extends TripCollectionNotifier<ItineraryItemEntity> {
  ItineraryNotifier(super.ref, super.tripId);

  @override
  List<String> get tripTables => const ['itinerary_items'];

  @override
  List<ItineraryItemEntity> get localItems => LocalStore.listFor(LocalStore.itinerary, tripId);

  @override
  String idOf(ItineraryItemEntity item) => item.id;

  @override
  List<ItineraryItemEntity> sortItems(List<ItineraryItemEntity> items) {
    return [...items]
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        if (byDate != 0) return byDate;
        if (a.startTime == null && b.startTime == null) return a.createdAt.compareTo(b.createdAt);
        if (a.startTime == null) return 1;
        if (b.startTime == null) return -1;
        return a.startTime!.compareTo(b.startTime!);
      });
  }

  @override
  Future<List<ItineraryItemEntity>> fetchCloud() async {
    final rows = await db.from('itinerary_items').select().eq('trip_id', tripId);
    return rows.map((map) {
      final date = DateTime.parse(map['date'] as String);
      return ItineraryItemEntity(
        id: map['id'] as String,
        tripId: tripId,
        title: map['title'] as String? ?? '',
        description: map['description'] as String?,
        location: map['location'] as String?,
        date: date,
        startTime: _parseTime(map['start_time'] as String?, date),
        endTime: _parseTime(map['end_time'] as String?, date),
        category: map['category'] as String? ?? 'other',
        addedBy: map['created_by'] as String? ?? '',
        sortOrder: 0,
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      );
    }).toList();
  }

  static DateTime? _parseTime(String? value, DateTime date) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return DateTime(date.year, date.month, date.day, h, m);
  }

  static String? _formatTime(DateTime? t) => t == null
      ? null
      : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

  Map<String, dynamic> _row({
    required String title,
    String? description,
    String? location,
    required DateTime date,
    DateTime? startTime,
    DateTime? endTime,
    required String category,
  }) =>
      {
        'title': title,
        'description': description,
        'location': location,
        'date': AppFormatters.dbDate(date),
        'start_time': _formatTime(startTime),
        'end_time': _formatTime(endTime),
        'category': category,
      };

  Future<void> addItem({
    required String title,
    String? description,
    String? location,
    required DateTime date,
    DateTime? startTime,
    DateTime? endTime,
    required String category,
  }) async {
    if (isCloud) {
      await db.from('itinerary_items').insert({
        ..._row(
          title: title,
          description: description,
          location: location,
          date: date,
          startTime: startTime,
          endTime: endTime,
          category: category,
        ),
        'trip_id': tripId,
        'created_by': currentUserId,
      });
      await refresh();
      return;
    }

    localItems.add(ItineraryItemEntity(
      id: _uuid.v4(),
      tripId: tripId,
      title: title,
      description: description,
      location: location,
      date: date,
      startTime: startTime,
      endTime: endTime,
      category: category,
      addedBy: currentUserId,
      sortOrder: 0,
      createdAt: DateTime.now(),
    ));
    emitLocal();
  }

  Future<void> updateItem(ItineraryItemEntity updated) async {
    if (isCloud) {
      await db
          .from('itinerary_items')
          .update(_row(
            title: updated.title,
            description: updated.description,
            location: updated.location,
            date: updated.date,
            startTime: updated.startTime,
            endTime: updated.endTime,
            category: updated.category,
          ))
          .eq('id', updated.id);
      await refresh();
      return;
    }
    final list = localItems;
    final i = list.indexWhere((e) => e.id == updated.id);
    if (i != -1) list[i] = updated;
    emitLocal();
  }

  Future<void> removeItem(String itemId) async {
    final previous = items;
    setItems(previous.where((i) => i.id != itemId).toList());
    if (isCloud) {
      try {
        await db.from('itinerary_items').delete().eq('id', itemId);
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    localItems.removeWhere((i) => i.id == itemId);
  }
}

final itineraryProvider = StateNotifierProvider.autoDispose
    .family<ItineraryNotifier, AsyncValue<List<ItineraryItemEntity>>, String>(
  (ref, tripId) => ItineraryNotifier(ref, tripId),
);
