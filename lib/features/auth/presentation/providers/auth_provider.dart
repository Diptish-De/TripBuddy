import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:supabase_flutter/supabase_flutter.dart' as supa show AuthState;
import '../../../../core/supabase/supabase_config.dart';
import '../../../../core/utils/errors.dart';
import '../../domain/user_entity.dart';

enum AuthStatus { initial, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final UserEntity? user;
  final bool isLoading;

  /// Something went wrong (shown in red).
  final String? error;

  /// Neutral/positive message, e.g. "check your inbox" (shown in green).
  final String? info;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.isLoading = false,
    this.error,
    this.info,
  });

  /// [error] and [info] are cleared unless passed explicitly.
  AuthState copyWith({
    AuthStatus? status,
    UserEntity? user,
    bool? isLoading,
    String? error,
    String? info,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      info: info,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  StreamSubscription<supa.AuthState>? _authSubscription;

  AuthNotifier() : super(const AuthState()) {
    _init();
  }

  SupabaseClient? get _client => SupabaseConfig.client;

  static const _notConfigured = "This copy of TripBuddy isn't connected to a server, so accounts can't be used.";

  /// Whether real accounts are available in this build.
  bool get cloudAvailable => _client != null;

  Future<void> _init() async {
    final client = _client;
    if (client != null) {
      _authSubscription = client.auth.onAuthStateChange.listen(
        (data) {
          if (!mounted) return;
          final session = data.session;
          if (session != null) {
            final previous = state.user;
            final user = _userFromSupabase(session.user);
            state = AuthState(
              status: AuthStatus.authenticated,
              // Keep profile-only fields (UPI ID) across token refreshes.
              user: previous?.id == user.id ? user.copyWith(upiId: previous?.upiId) : user,
            );
            if (previous?.id != user.id) _loadProfile();
          } else if (data.event == AuthChangeEvent.signedOut) {
            state = const AuthState(status: AuthStatus.unauthenticated);
          }
        },
        onError: (Object e) => debugPrint('[AuthNotifier] auth stream error: $e'),
      );
    }
    await _restore();
  }

  UserEntity _userFromSupabase(User user) {
    final metadata = user.userMetadata ?? {};
    final displayName = (metadata['full_name'] as String?)?.trim().isNotEmpty == true
        ? metadata['full_name'] as String
        : (metadata['name'] as String?)?.trim().isNotEmpty == true
            ? metadata['name'] as String
            : (user.email?.split('@').first ?? 'Traveler');

    return UserEntity(
      id: user.id,
      displayName: displayName,
      email: user.email ?? '',
      avatarUrl: metadata['avatar_url'] as String?,
      createdAt: DateTime.tryParse(user.createdAt) ?? DateTime.now(),
      tripMoney: _tripMoneyFrom(metadata['trip_money']),
    );
  }

  static Map<String, double> _tripMoneyFrom(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        if (e.value is num && (e.value as num) > 0) e.key.toString(): (e.value as num).toDouble(),
    };
  }

  Future<void> _restore() async {
    try {
      final session = _client?.auth.currentSession;
      if (!mounted) return;
      if (session != null) {
        state = AuthState(status: AuthStatus.authenticated, user: _userFromSupabase(session.user));
        _loadProfile();
      } else {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
    } catch (e) {
      debugPrint('[AuthNotifier] restore error: $e');
      if (mounted) state = const AuthState(status: AuthStatus.unauthenticated);
    }
  }

  Future<bool> login(String email, String password) async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(error: _notConfigured);
      return false;
    }
    state = state.copyWith(isLoading: true);

    try {
      final response = await client.auth.signInWithPassword(email: email, password: password);
      final user = response.user;
      if (user == null) {
        state = state.copyWith(isLoading: false, error: 'Sign in failed. Please try again.');
        return false;
      }
      state = AuthState(status: AuthStatus.authenticated, user: _userFromSupabase(user));
      _loadProfile();
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: friendlyError(e));
      return false;
    }
  }

  Future<bool> signUp(String name, String email, String password) async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(error: _notConfigured);
      return false;
    }
    state = state.copyWith(isLoading: true);

    try {
      final response = await client.auth.signUp(
        email: email,
        password: password,
        data: {'full_name': name, 'name': name},
      );

      final user = response.user;
      if (user == null) {
        state = state.copyWith(isLoading: false, error: 'Sign up failed. Please try again.');
        return false;
      }

      // Supabase returns a user with no identities when the email is taken
      // (to avoid leaking which emails exist).
      if (user.identities != null && user.identities!.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: 'An account with this email already exists. Try signing in.',
        );
        return false;
      }

      if (response.session == null) {
        state = state.copyWith(
          isLoading: false,
          info: 'Almost there! We sent a confirmation link to $email. Open it, then sign in here.',
        );
        return false;
      }

      state = AuthState(status: AuthStatus.authenticated, user: _userFromSupabase(user));
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: friendlyError(e));
      return false;
    }
  }

  Future<void> logout() async {
    state = state.copyWith(isLoading: true);
    try {
      await _client?.auth.signOut();
    } catch (e) {
      debugPrint('[AuthNotifier] signOut error: $e');
    }
    if (mounted) state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Reads profile-only fields (the UPI ID) for the signed-in user.
  Future<void> _loadProfile() async {
    final client = _client;
    final uid = state.user?.id;
    if (client == null || uid == null) return;
    try {
      final row = await client.from('profiles').select().eq('id', uid).maybeSingle();
      final current = state.user;
      if (!mounted || row == null || current == null || current.id != uid) return;
      final upi = (row['upi_id'] as String?)?.trim();
      state = state.copyWith(user: current.copyWith(upiId: upi ?? ''));
    } catch (e) {
      debugPrint('[AuthNotifier] load profile: $e');
    }
  }

  /// Updates the display name. Throws on failure.
  Future<void> updateDisplayName(String name) async {
    final current = state.user;
    if (current == null) return;

    final client = _client;
    if (client == null) throw const AppException('Not connected.');
    await client.auth.updateUser(UserAttributes(data: {'full_name': name, 'name': name}));
    await client.from('profiles').update({'display_name': name}).eq('id', current.id);
    if (mounted) state = state.copyWith(user: current.copyWith(displayName: name));
  }

  /// Saves (or clears, with null) the UPI ID friends use to pay you. Throws on failure.
  Future<void> updateUpiId(String? upiId) async {
    final current = state.user;
    final client = _client;
    if (current == null || client == null) throw const AppException('Please sign in first.');
    final value = upiId?.trim();
    try {
      final updated = await client
          .from('profiles')
          .update({'upi_id': (value == null || value.isEmpty) ? null : value})
          .eq('id', current.id)
          .select('id');
      if (updated.isEmpty) throw const AppException("Couldn't save your UPI ID. Please try again.");
    } on PostgrestException catch (e) {
      // 42703: column missing — the database update hasn't been run yet.
      if (e.code == '42703' || e.code == 'PGRST204') {
        throw const AppException('Payments are not switched on for this server yet.');
      }
      if (e.code == '23514') throw const AppException("That doesn't look like a UPI ID (e.g. name@okaxis).");
      rethrow;
    }
    if (mounted) state = state.copyWith(user: current.copyWith(upiId: value ?? ''));
  }

  /// Saves (or clears, with null) how much money you are taking on [tripId].
  /// Kept in your own account data: only you can see it, on any device.
  /// Throws on failure.
  Future<void> setTripMoney(String tripId, double? amount) async {
    final current = state.user;
    final client = _client;
    if (current == null || client == null) throw const AppException('Please sign in first.');
    final money = Map<String, double>.of(current.tripMoney);
    if (amount == null || amount <= 0) {
      money.remove(tripId);
    } else {
      money[tripId] = amount;
    }
    await client.auth.updateUser(UserAttributes(data: {'trip_money': money}));
    final now = state.user;
    if (mounted && now != null && now.id == current.id) {
      state = state.copyWith(user: now.copyWith(tripMoney: money));
    }
  }

  void clearMessages() {
    if (state.error != null || state.info != null) state = state.copyWith();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});

final currentUserProvider = Provider<UserEntity?>((ref) {
  return ref.watch(authProvider).user;
});

final currentUserIdProvider = Provider<String>((ref) {
  return ref.watch(authProvider.select((s) => s.user?.id)) ?? '';
});
