import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../utils/errors.dart';
import 'empty_state.dart';

/// Renders an [AsyncValue] list: spinner on first load, error with retry,
/// otherwise the data (keeping stale data visible while refreshing).
class AsyncContent<T> extends StatelessWidget {
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  const AsyncContent({
    super.key,
    required this.value,
    required this.onRetry,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return builder(value.requireValue);
    if (value.hasError) {
      return ErrorState(message: friendlyError(value.error!), onRetry: onRetry);
    }
    return const Center(child: CircularProgressIndicator());
  }
}
