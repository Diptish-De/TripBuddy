import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/local_store.dart';
import '../../../../core/supabase/supabase_config.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/trip_entity.dart';
import '../../../auth/domain/user_entity.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

const _uuid = Uuid();

class TripsNotifier extends StateNotifier<AsyncValue<List<TripEntity>>> {
  TripsNotifier(this._ref, {required this.userId})
      : super(const AsyncLoading()) {
    refresh();
    if (_isCloud) {
      _ensureProfile();
      _subscribe();
    }
  }

  final Ref _ref;
  final String? userId;

  RealtimeChannel? _channel;
  Timer? _debounce;
  int _loadToken = 0;

  SupabaseClient get _db => SupabaseConfig.client!;

  bool get _isCloud =>
      userId != null && SupabaseConfig.client?.auth.currentUser != null;

  List<TripEntity> get trips => state.valueOrNull ?? const [];

  static List<TripEntity> _sorted(List<TripEntity> trips) =>
      [...trips]..sort((a, b) => a.startDate.compareTo(b.startDate));

  Future<void> refresh({bool throwOnError = false}) async {
    if (userId == null) {
      state = const AsyncData([]);
      return;
    }
    if (!_isCloud) {
      state = AsyncData(_sorted(LocalStore.tripsForCurrentUser()));
      return;
    }

    final token = ++_loadToken;
    try {
      // RLS already limits this to trips the user created or belongs to.
      final rows = await _db.from('trips').select('*, members:trip_members(*)');

      final memberIds = <String>{
        for (final r in rows)
          for (final m in (r['members'] as List? ?? const [])) m['user_id'] as String,
      };
      final profiles = memberIds.isEmpty
          ? const <Map<String, dynamic>>[]
          : await _db
              .from('profiles')
              .select()
              .inFilter('id', memberIds.toList());
      final profileById = {for (final p in profiles) p['id'] as String: p};

      final result = rows.map((r) => _tripFromRow(r, profileById)).toList();
      if (!mounted || token != _loadToken) return;
      state = AsyncData(_sorted(result));
    } catch (e, st) {
      debugPrint('[TripsNotifier] load failed: $e');
      if (mounted && token == _loadToken) {
        state = state.hasValue
            ? AsyncValue<List<TripEntity>>.error(e, st).copyWithPrevious(state)
            : AsyncError<List<TripEntity>>(e, st);
      }
      if (throwOnError) rethrow;
    }
  }

  TripEntity _tripFromRow(Map<String, dynamic> map, Map<String, Map<String, dynamic>> profiles) {
    final tripId = map['id'] as String;
    final members = (map['members'] as List? ?? const []).map((m) {
      final uid = m['user_id'] as String;
      final p = profiles[uid];
      return TripMemberEntity(
        id: m['id'] as String,
        tripId: tripId,
        userId: uid,
        role: (m['role'] as String?) ?? 'member',
        joinedAt: DateTime.tryParse(m['joined_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        user: UserEntity(
          id: uid,
          displayName: (p?['display_name'] as String?)?.trim().isNotEmpty == true
              ? p!['display_name'] as String
              : 'Traveler',
          email: (p?['email'] as String?) ?? '',
          avatarUrl: p?['avatar_url'] as String?,
          createdAt: DateTime.tryParse(p?['created_at'] as String? ?? '') ?? DateTime.now(),
          upiId: (p?['upi_id'] as String?)?.trim(),
        ),
      );
    }).toList()
      ..sort((a, b) => a.joinedAt.compareTo(b.joinedAt));

    return TripEntity(
      id: tripId,
      name: map['name'] as String? ?? 'Trip',
      description: map['description'] as String?,
      destination: map['destination'] as String? ?? '',
      coverImageUrl: map['cover_image_url'] as String?,
      startDate: DateTime.parse(map['start_date'] as String),
      endDate: DateTime.parse(map['end_date'] as String),
      inviteCode: map['invite_code'] as String? ?? '',
      createdBy: map['created_by'] as String? ?? '',
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      members: members,
      budget: (map['budget'] as num?)?.toDouble(),
    );
  }

  /// Older accounts may predate the profile trigger; make sure a row exists.
  Future<void> _ensureProfile() async {
    try {
      final user = _ref.read(authProvider).user;
      if (user == null) return;
      await _db.from('profiles').upsert(
        {'id': user.id, 'display_name': user.displayName, 'email': user.email},
        onConflict: 'id',
        ignoreDuplicates: true,
      );
    } catch (e) {
      debugPrint('[TripsNotifier] ensureProfile: $e');
    }
  }

  void _subscribe() {
    try {
      final channel = _db.channel('trips:$userId:${DateTime.now().microsecondsSinceEpoch}');
      channel
        ..onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'trip_members',
          callback: (_) => _scheduleRefresh(),
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'trips',
          callback: (_) => _scheduleRefresh(),
        )
        // A trip-mate changed their name or UPI ID.
        ..onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'profiles',
          callback: (p) {
            final id = p.newRecord['id']?.toString();
            if (id == null || trips.any((t) => t.members.any((m) => m.userId == id))) _scheduleRefresh();
          },
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'trip_members',
          callback: (p) {
            final id = p.oldRecord['id']?.toString();
            if (id == null || trips.any((t) => t.members.any((m) => m.id == id))) _scheduleRefresh();
          },
        )
        ..onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'trips',
          callback: (p) {
            final id = p.oldRecord['id']?.toString();
            if (id == null || trips.any((t) => t.id == id)) _scheduleRefresh();
          },
        )
        ..subscribe();
      _channel = channel;
    } catch (e) {
      debugPrint('[TripsNotifier] realtime subscribe failed: $e');
    }
  }

  void _scheduleRefresh() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) refresh();
    });
  }

  TripEntity? _byId(String id) => trips.where((t) => t.id == id).firstOrNull;

  // ───────────────────────── Mutations (throw on failure) ─────────────────────────

  Future<TripEntity?> createTrip({
    required String name,
    required String destination,
    String? description,
    required DateTime startDate,
    required DateTime endDate,
    double? budget,
  }) async {
    final uid = userId;
    if (uid == null) throw const AppException('Please sign in first.');

    if (_isCloud) {
      Map<String, dynamic>? created;
      for (var attempt = 0; attempt < 3 && created == null; attempt++) {
        try {
          final res = await _db.rpc('create_trip_atomic', params: {
            'p_name': name,
            'p_destination': destination,
            'p_description': description,
            'p_start_date': AppFormatters.dbDate(startDate),
            'p_end_date': AppFormatters.dbDate(endDate),
            'p_invite_code': generateInviteCode(),
          });
          created = Map<String, dynamic>.from(res as Map);
        } on PostgrestException catch (e) {
          // Invite code collision: try again with a new code.
          if (e.code == '23505' && attempt < 2) continue;
          rethrow;
        }
      }
      final newId = created!['id'] as String;
      if (budget != null && budget > 0) {
        try {
          await _db.from('trips').update({'budget': budget}).eq('id', newId);
        } catch (e) {
          debugPrint('[TripsNotifier] budget not saved: $e');
        }
      }
      await refresh(throwOnError: true);
      return _byId(newId);
    }

    final tripId = 'trip-${_uuid.v4()}';
    final trip = TripEntity(
      id: tripId,
      name: name,
      description: description,
      destination: destination,
      startDate: startDate,
      endDate: endDate,
      inviteCode: generateInviteCode(),
      createdBy: uid,
      createdAt: DateTime.now(),
      budget: budget,
      members: [
        TripMemberEntity(
          id: _uuid.v4(),
          tripId: tripId,
          userId: uid,
          role: 'admin',
          joinedAt: DateTime.now(),
          user: LocalStore.userEntity(uid),
        ),
      ],
    );
    LocalStore.trips.add(trip);
    await refresh();
    return _byId(tripId);
  }

  Future<TripEntity?> joinTrip(String code) async {
    final cleanCode = code.trim().toUpperCase();
    final uid = userId;
    if (uid == null) throw const AppException('Please sign in first.');

    if (_isCloud) {
      final res = await _db.rpc('join_trip_by_code', params: {'p_invite_code': cleanCode});
      final tripId = (res as Map)['id'] as String;
      await refresh(throwOnError: true);
      return _byId(tripId);
    }

    final index = LocalStore.trips.indexWhere((t) => t.inviteCode.toUpperCase() == cleanCode);
    if (index == -1) {
      throw const AppException('No trip found with that code. Double-check it with your friend.');
    }
    final trip = LocalStore.trips[index];
    if (!trip.members.any((m) => m.userId == uid)) {
      LocalStore.trips[index] = trip.copyWith(members: [
        ...trip.members,
        TripMemberEntity(
          id: _uuid.v4(),
          tripId: trip.id,
          userId: uid,
          role: 'member',
          joinedAt: DateTime.now(),
          user: LocalStore.userEntity(uid),
        ),
      ]);
    }
    await refresh();
    return _byId(trip.id);
  }

  Future<void> updateTrip(
    String tripId, {
    required String name,
    required String destination,
    String? description,
    required DateTime startDate,
    required DateTime endDate,
    double? budget,
    bool budgetChanged = false,
  }) async {
    if (_isCloud) {
      final List<Map<String, dynamic>> updated;
      try {
        updated = await _db
            .from('trips')
            .update({
              'name': name,
              'destination': destination,
              'description': description,
              'start_date': AppFormatters.dbDate(startDate),
              'end_date': AppFormatters.dbDate(endDate),
              // Only sent when edited, so older databases keep working.
              if (budgetChanged) 'budget': (budget != null && budget > 0) ? budget : null,
            })
            .eq('id', tripId)
            .select('id');
      } on PostgrestException catch (e) {
        if (budgetChanged && (e.code == '42703' || e.code == 'PGRST204')) {
          throw const AppException('Budgets are not switched on for this server yet.');
        }
        rethrow;
      }
      if (updated.isEmpty) throw const AppException('Only trip admins can edit the trip.');
      await refresh(throwOnError: true);
      return;
    }

    final index = LocalStore.trips.indexWhere((t) => t.id == tripId);
    if (index != -1) {
      final old = LocalStore.trips[index];
      LocalStore.trips[index] = TripEntity(
        id: old.id,
        name: name,
        description: description,
        destination: destination,
        startDate: startDate,
        endDate: endDate,
        inviteCode: old.inviteCode,
        createdBy: old.createdBy,
        createdAt: old.createdAt,
        members: old.members,
        budget: budgetChanged ? budget : old.budget,
      );
    }
    await refresh();
  }

  Future<void> leaveTrip(String tripId) => removeMember(tripId, userId ?? '');

  Future<void> removeMember(String tripId, String memberUserId) async {
    if (_isCloud) {
      final removed = await _db
          .from('trip_members')
          .delete()
          .eq('trip_id', tripId)
          .eq('user_id', memberUserId)
          .select('id');
      if (removed.isEmpty) throw const AppException("Couldn't remove — you may not have permission.");
      await refresh(throwOnError: true);
      return;
    }
    final index = LocalStore.trips.indexWhere((t) => t.id == tripId);
    if (index != -1) {
      final trip = LocalStore.trips[index];
      LocalStore.trips[index] =
          trip.copyWith(members: trip.members.where((m) => m.userId != memberUserId).toList());
    }
    await refresh();
  }

  Future<void> deleteTrip(String tripId) async {
    if (_isCloud) {
      final deleted = await _db.from('trips').delete().eq('id', tripId).select('id');
      if (deleted.isEmpty) throw const AppException('Only the person who created the trip can delete it.');
      await refresh(throwOnError: true);
      return;
    }
    LocalStore.trips.removeWhere((t) => t.id == tripId);
    await refresh();
  }

  static String generateInviteCode() {
    // 6 chars, uppercase, avoiding look-alikes (0/O, 1/I).
    const chars = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
    final random = Random.secure();
    return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    final channel = _channel;
    if (channel != null) SupabaseConfig.client?.removeChannel(channel);
    super.dispose();
  }
}

final tripsProvider = StateNotifierProvider<TripsNotifier, AsyncValue<List<TripEntity>>>((ref) {
  // Rebuild (and reload) whenever a different user signs in.
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  return TripsNotifier(ref, userId: userId);
});

final tripByIdProvider = Provider.family<TripEntity?, String>((ref, tripId) {
  final trips = ref.watch(tripsProvider).valueOrNull ?? const [];
  return trips.where((t) => t.id == tripId).firstOrNull;
});

/// userId → display name for everyone in the trip.
final tripMemberNamesProvider = Provider.family<Map<String, String>, String>((ref, tripId) {
  return ref.watch(tripByIdProvider(tripId))?.memberNames ?? const {};
});
