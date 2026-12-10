import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// An error with a message that is safe and useful to show to the user.
class AppException implements Exception {
  final String message;
  const AppException(this.message);

  @override
  String toString() => message;
}

/// Converts any error into a short, human-friendly sentence.
String friendlyError(Object error) {
  if (error is AppException) return error.message;

  if (error is AuthException) {
    final msg = error.message.toLowerCase();
    if (msg.contains('invalid login')) return 'Wrong email or password.';
    if (msg.contains('email not confirmed')) {
      return 'Please confirm your email first — check your inbox for the link.';
    }
    if (msg.contains('already registered') || msg.contains('already been registered')) {
      return 'An account with this email already exists. Try signing in.';
    }
    if (msg.contains('rate limit') || msg.contains('too many')) {
      return 'Too many attempts. Please wait a minute and try again.';
    }
    if (_looksOffline(msg)) return _offline;
    return error.message;
  }

  if (error is PostgrestException) {
    final msg = error.message.toLowerCase();
    if (error.code == 'P0002' || msg.contains('no trip found') || (msg.contains('not found') && msg.contains('code'))) {
      return 'No trip found with that code. Double-check it with your friend.';
    }
    if (msg.contains('not signed in')) return 'Your session expired. Please sign in again.';
    if (error.code == '42501' || msg.contains('row-level security') || msg.contains('permission denied')) {
      return "You don't have permission to do that.";
    }
    if (error.code == 'PGRST205' || msg.contains('could not find the table')) {
      return 'The server database is not set up yet. Ask the trip organiser to run the setup script.';
    }
    if (error.code == 'PGRST202' || msg.contains('could not find the function')) {
      return 'The server is missing an update. Ask the trip organiser to run the latest setup script.';
    }
    if (error.code == '23505') return 'That already exists.';
    if (_looksOffline(msg)) return _offline;
    return error.message;
  }

  if (error is SocketException || error is HandshakeException) return _offline;
  if (error is TimeoutException) return 'The server took too long to respond. Please try again.';

  final text = error.toString();
  if (_looksOffline(text.toLowerCase())) return _offline;
  return 'Something went wrong. Please try again.';
}

const _offline = "You're offline or the server can't be reached. Check your internet and try again.";

bool _looksOffline(String msg) =>
    msg.contains('socketexception') ||
    msg.contains('failed host lookup') ||
    msg.contains('connection refused') ||
    msg.contains('connection closed') ||
    msg.contains('network is unreachable') ||
    msg.contains('clientexception') ||
    msg.contains('connection reset');
