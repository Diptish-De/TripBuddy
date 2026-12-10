import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;
import 'package:supabase_flutter/supabase_flutter.dart' as supa show AuthState;
import '../../../../core/data/demo_store.dart';
import '../../../../core/supabase/supabase_config.dart';
import '../../../../core/utils/errors.dart';
import '../../domain/user_entity.dart';

enum AuthStatus { initial, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final UserEntity? user;
  final bool isDemo;
  final bool isLoading;

  /// Something went wrong (shown in red).
  final String? error;

  /// Neutral/positive message, e.g. "check your inbox" (shown in green).
  final String? info;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.isDemo = false,
    this.isLoading = false,
    this.error,
    this.info,
  });

  /// [error] and [info] are cleared unless passed explicitly.
  AuthState copyWith({
    AuthStatus? status,
    UserEntity? user,
    bool? isDemo,
    bool? isLoading,
    String? error,
    String? info,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      isDemo: isDemo ?? this.isDemo,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      info: info,
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  static const _demoKey = 'is_demo_mode';
  static const _demoNameKey = 'demo_display_name';

  StreamSubscription<supa.AuthState>? _authSubscription;

  AuthNotifier() : super(const AuthState()) {
    _init();
  }

  SupabaseClient? get _client => SupabaseConfig.client;

  /// Whether real accounts are available in this build.
  bool get cloudAvailable => _client != null;

  Future<void> _init() async {
    final client = _client;
    if (client != null) {
      _authSubscription = client.auth.onAuthStateChange.listen(
        (data) {
          if (state.isDemo || !mounted) return;
          final session = data.session;
          if (session != null) {
            state = AuthState(
              status: AuthStatus.authenticated,
              user: _userFromSupabase(session.user),
            );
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
    );
  }

  Future<UserEntity> _demoUser(SharedPreferences prefs) async {
    final name = prefs.getString(_demoNameKey) ?? 'Alex';
    DemoStore.currentUserName = name;
    return UserEntity(
      id: DemoStore.currentUserId,
      displayName: name,
      email: 'demo@tripbuddy.app',
      createdAt: DateTime.now(),
    );
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_demoKey) ?? false) {
        final user = await _demoUser(prefs);
        if (!mounted) return;
        state = AuthState(status: AuthStatus.authenticated, user: user, isDemo: true);
        return;
      }

      final session = _client?.auth.currentSession;
      if (!mounted) return;
      if (session != null) {
        state = AuthState(status: AuthStatus.authenticated, user: _userFromSupabase(session.user));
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
      state = state.copyWith(error: 'Accounts are not set up in this version of the app. Try the demo instead.');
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
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_demoKey, false);
      state = AuthState(status: AuthStatus.authenticated, user: _userFromSupabase(user));
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: friendlyError(e));
      return false;
    }
  }

  Future<bool> signUp(String name, String email, String password) async {
    final client = _client;
    if (client == null) {
      state = state.copyWith(error: 'Accounts are not set up in this version of the app. Try the demo instead.');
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

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_demoKey, false);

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

  Future<void> continueAsDemo() async {
    state = state.copyWith(isLoading: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_demoKey, true);
    DemoStore.reset();
    final user = await _demoUser(prefs);
    if (!mounted) return;
    state = AuthState(status: AuthStatus.authenticated, user: user, isDemo: true);
  }

  Future<void> logout() async {
    final wasDemo = state.isDemo;
    state = state.copyWith(isLoading: true);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_demoKey, false);

    if (wasDemo) {
      DemoStore.reset();
    } else {
      try {
        await _client?.auth.signOut();
      } catch (e) {
        debugPrint('[AuthNotifier] signOut error: $e');
      }
    }
    if (mounted) state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Updates the display name. Throws on failure.
  Future<void> updateDisplayName(String name) async {
    final current = state.user;
    if (current == null) return;

    if (state.isDemo) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_demoNameKey, name);
      DemoStore.currentUserName = name;
    } else {
      final client = _client;
      if (client == null) throw const AppException('Not connected.');
      await client.auth.updateUser(UserAttributes(data: {'full_name': name, 'name': name}));
      await client.from('profiles').update({'display_name': name}).eq('id', current.id);
    }
    if (mounted) state = state.copyWith(user: current.copyWith(displayName: name));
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

final isDemoModeProvider = Provider<bool>((ref) {
  return ref.watch(authProvider).isDemo;
});
