import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/tb.dart';
import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import 'errors.dart';

/// Shows a short message at the bottom of the screen.
void showSnack(BuildContext context, String message, {bool error = false, SnackBarAction? action}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
              color: error ? const Color(0xFFFF8A8A) : const Color(0xFF7CF0A9),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message, style: TB.t(13.5, color: Colors.white, weight: FontWeight.w600))),
          ],
        ),
        backgroundColor: TB.navy,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Colors.white, width: 1.5),
        ),
        duration: Duration(seconds: error ? 4 : 2),
        action: action,
      ),
    );
}

/// Runs [action]; on failure shows a friendly error. Returns true on success.
Future<bool> runGuarded(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) showSnack(context, success);
    return true;
  } catch (e, st) {
    debugPrint('[runGuarded] $e\n$st');
    if (context.mounted) showSnack(context, friendlyError(e), error: true);
    return false;
  }
}

/// For RefreshIndicator: reloads and shows a message if it fails.
Future<void> pullRefresh(BuildContext context, Future<void> Function() reload) async {
  try {
    await reload();
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(e), error: true);
  }
}

/// Asks the user to confirm. Returns true if they confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Cancel', style: TextStyle(color: context.palette.textSecondary)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor: destructive ? AppColors.error : AppColors.primaryPurple,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<void> copyToClipboard(BuildContext context, String text, {String? label}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showSnack(context, '${label ?? 'Text'} copied');
}

/// Standard bottom sheet with a drag handle, title and keyboard-aware padding.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required Widget Function(BuildContext context) builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 9, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6D9E1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: Text(title, style: TB.h(21))),
                  const SizedBox(width: 10),
                  Material(
                    color: TB.softGrey,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(sheetContext).maybePop(),
                      child: const SizedBox(
                        width: 32,
                        height: 32,
                        child: Center(child: TbIcon('close', size: 16, color: TB.navy)),
                      ),
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle, style: TB.t(13, color: TB.muted)),
              ],
              const SizedBox(height: 16),
              builder(sheetContext),
            ],
          ),
        ),
      );
    },
  );
}

/// Small uppercase label used above form groups.
class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7, left: 1, top: 2),
      child: Text(
        text.toUpperCase(),
        style: TB.label(11, color: const Color(0xFF747E92), spacing: 0.9),
      ),
    );
  }
}
