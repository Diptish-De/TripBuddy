import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/local_store.dart';
import '../../../../core/data/trip_collection_notifier.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/packing_item_entity.dart';

const _uuid = Uuid();

class PackingNotifier extends TripCollectionNotifier<PackingItemEntity> {
  PackingNotifier(super.ref, super.tripId);

  @override
  List<String> get tripTables => const ['packing_items'];

  @override
  List<PackingItemEntity> get localItems => LocalStore.listFor(LocalStore.packing, tripId);

  @override
  String idOf(PackingItemEntity item) => item.id;

  @override
  List<PackingItemEntity> sortItems(List<PackingItemEntity> items) =>
      [...items]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<List<PackingItemEntity>> fetchCloud() async {
    final rows = await db.from('packing_items').select().eq('trip_id', tripId);
    final names = ref.read(tripMemberNamesProvider(tripId));
    return rows.map((map) {
      final assignedTo = map['assigned_to'] as String?;
      return PackingItemEntity(
        id: map['id'] as String,
        tripId: tripId,
        itemName: map['name'] as String? ?? '',
        category: map['category'] as String? ?? 'other',
        isPacked: map['is_packed'] as bool? ?? false,
        assignedTo: assignedTo,
        assignedToName: assignedTo != null ? names[assignedTo] : null,
        addedBy: '',
        createdAt: DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> addItems(List<String> names, {required String category, String? assignedTo}) async {
    final clean = names.map((n) => n.trim()).where((n) => n.isNotEmpty).toList();
    if (clean.isEmpty) return;

    if (isCloud) {
      await db.from('packing_items').insert([
        for (final name in clean)
          {
            'trip_id': tripId,
            'name': name,
            'category': category,
            'assigned_to': assignedTo,
            'is_packed': false,
          },
      ]);
      await refresh();
      return;
    }

    final memberNames = ref.read(tripMemberNamesProvider(tripId));
    for (final name in clean) {
      localItems.add(PackingItemEntity(
        id: _uuid.v4(),
        tripId: tripId,
        itemName: name,
        category: category,
        assignedTo: assignedTo,
        assignedToName: assignedTo != null ? memberNames[assignedTo] : null,
        addedBy: currentUserId,
        createdAt: DateTime.now(),
      ));
    }
    emitLocal();
  }

  Future<void> togglePacked(String itemId) async {
    final previous = items;
    final item = previous.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return;
    final updated = item.copyWith(isPacked: !item.isPacked);
    setItems([for (final i in previous) i.id == itemId ? updated : i]);

    if (isCloud) {
      try {
        await db.from('packing_items').update({'is_packed': updated.isPacked}).eq('id', itemId);
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    final list = localItems;
    final index = list.indexWhere((i) => i.id == itemId);
    if (index != -1) list[index] = updated;
  }

  Future<void> assign(String itemId, String? userId) async {
    final names = ref.read(tripMemberNamesProvider(tripId));
    final previous = items;
    final item = previous.where((i) => i.id == itemId).firstOrNull;
    if (item == null) return;
    final updated = userId == null
        ? item.copyWith(clearAssignee: true)
        : item.copyWith(assignedTo: userId, assignedToName: names[userId]);
    setItems([for (final i in previous) i.id == itemId ? updated : i]);

    if (isCloud) {
      try {
        await db.from('packing_items').update({'assigned_to': userId}).eq('id', itemId);
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    final list = localItems;
    final index = list.indexWhere((i) => i.id == itemId);
    if (index != -1) list[index] = updated;
  }

  Future<void> removeItem(String itemId) async {
    final previous = items;
    setItems(previous.where((i) => i.id != itemId).toList());
    if (isCloud) {
      try {
        await db.from('packing_items').delete().eq('id', itemId);
      } catch (_) {
        setItems(previous);
        rethrow;
      }
      return;
    }
    localItems.removeWhere((i) => i.id == itemId);
  }
}

final packingProvider = StateNotifierProvider.autoDispose
    .family<PackingNotifier, AsyncValue<List<PackingItemEntity>>, String>(
  (ref, tripId) => PackingNotifier(ref, tripId),
);
