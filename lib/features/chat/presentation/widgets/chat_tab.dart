import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/async_content.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../domain/message_entity.dart';
import '../providers/chat_provider.dart';

const _groupGap = Duration(minutes: 5);

class ChatTab extends ConsumerStatefulWidget {
  final TripEntity trip;

  /// Whether the chat tab is the one on screen (it stays alive in an IndexedStack).
  final bool isActive;

  const ChatTab({super.key, required this.trip, required this.isActive});

  @override
  ConsumerState<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends ConsumerState<ChatTab> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant ChatTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) _focus.unfocus();
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
    try {
      await ref.read(chatProvider(widget.trip.id).notifier).sendMessage(text);
    } catch (_) {
      if (mounted) showSnack(context, "Message not sent. Tap it to retry.", error: true);
    }
  }

  void _showMessageActions(MessageEntity m, bool mine) {
    final notifier = ref.read(chatProvider(widget.trip.id).notifier);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (m.isFailed) ...[
              ListTile(
                leading: const Icon(Icons.refresh_rounded),
                title: const Text('Try again'),
                onTap: () {
                  Navigator.pop(sheet);
                  runGuarded(context, () => notifier.retry(m.id));
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                title: const Text("Don't send", style: TextStyle(color: AppColors.error)),
                onTap: () {
                  Navigator.pop(sheet);
                  notifier.discard(m.id);
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy text'),
              onTap: () {
                Navigator.pop(sheet);
                copyToClipboard(context, m.content, label: 'Message');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final trip = widget.trip;
    final async = ref.watch(chatProvider(trip.id));
    final notifier = ref.read(chatProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);
    final names = ref.watch(tripMemberNamesProvider(trip.id));
    final canSend = _input.text.trim().isNotEmpty;

    return Column(
      children: [
        Expanded(
          child: AsyncContent<List<MessageEntity>>(
            value: async,
            onRetry: notifier.refresh,
            builder: (messages) {
              if (messages.isEmpty) return _EmptyChat(trip: trip);
              final list = messages.reversed.toList();
              return ListView.builder(
                controller: _scroll,
                reverse: true,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                itemCount: list.length,
                itemBuilder: (context, i) {
                  final m = list[i];
                  final older = i + 1 < list.length ? list[i + 1] : null;
                  final newer = i > 0 ? list[i - 1] : null;
                  final newDay = older == null || !_sameDay(older.createdAt, m.createdAt);
                  final firstInGroup = newDay || !_sameGroup(older, m);
                  final lastInGroup = newer == null || !_sameDay(newer.createdAt, m.createdAt) || !_sameGroup(m, newer);
                  final mine = m.userId == uid;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (newDay) _DateChip(date: m.createdAt),
                      if (m.isSystem)
                        _SystemLine(text: m.content)
                      else
                        _Bubble(
                          message: m,
                          mine: mine,
                          name: names[m.userId] ?? (m.userName.isNotEmpty ? m.userName : 'Former member'),
                          showName: firstInGroup && !mine,
                          showAvatar: lastInGroup && !mine,
                          lastInGroup: lastInGroup,
                          onTap: m.isFailed ? () => _showMessageActions(m, mine) : null,
                          onLongPress: () => _showMessageActions(m, mine),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
        // ── Input bar ──
        Container(
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 5,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      decoration: InputDecoration(
                        hintText: 'Message the crew…',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: AppColors.primaryPurple.withValues(alpha: 0.6)),
                        ),
                        filled: true,
                        fillColor: p.surfaceAlt,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 150),
                    opacity: canSend ? 1 : 0.45,
                    child: Material(
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: Ink(
                        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
                        child: IconButton(
                          tooltip: 'Send',
                          onPressed: canSend ? _send : null,
                          icon: const Icon(Icons.send_rounded, color: Colors.white, size: 22),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _sameGroup(MessageEntity? earlier, MessageEntity later) {
    if (earlier == null) return false;
    if (earlier.isSystem || later.isSystem) return false;
    return earlier.userId == later.userId && later.createdAt.difference(earlier.createdAt).abs() < _groupGap;
  }
}

class _EmptyChat extends StatelessWidget {
  final TripEntity trip;
  const _EmptyChat({required this.trip});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('👋', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text('Say hi to the crew', style: AppTypography.headlineMedium.copyWith(color: p.textPrimary)),
            const SizedBox(height: 6),
            Text(
              'Messages here are only visible to people in ${trip.name}.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyMedium.copyWith(color: p.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  final DateTime date;
  const _DateChip({required this.date});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          AppFormatters.relativeDay(date),
          style: AppTypography.caption.copyWith(color: p.textSecondary, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _SystemLine extends StatelessWidget {
  final String text;
  const _SystemLine({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.caption.copyWith(color: context.palette.textTertiary),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final MessageEntity message;
  final bool mine;
  final String name;
  final bool showName;
  final bool showAvatar;
  final bool lastInGroup;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;

  const _Bubble({
    required this.message,
    required this.mine,
    required this.name,
    required this.showName,
    required this.showAvatar,
    required this.lastInGroup,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = message;
    const avatarSize = 30.0;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(18),
      topRight: const Radius.circular(18),
      bottomLeft: Radius.circular(!mine && lastInGroup ? 4 : 18),
      bottomRight: Radius.circular(mine && lastInGroup ? 4 : 18),
    );
    final textColor = mine ? Colors.white : p.textPrimary;
    final metaColor = mine ? Colors.white.withValues(alpha: 0.75) : p.textTertiary;

    Widget status() {
      if (m.isFailed) return const Icon(Icons.error_rounded, size: 14, color: Color(0xFFFFB4B4));
      if (m.isPending) return Icon(Icons.schedule_rounded, size: 12, color: metaColor);
      if (mine) return Icon(Icons.done_rounded, size: 13, color: metaColor);
      return const SizedBox.shrink();
    }

    final bubble = GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.74),
        padding: const EdgeInsets.fromLTRB(13, 9, 11, 7),
        decoration: BoxDecoration(
          gradient: mine && !m.isFailed ? AppColors.primaryGradient : null,
          color: mine ? (m.isFailed ? AppColors.error.withValues(alpha: 0.8) : null) : p.surfaceAlt,
          borderRadius: radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: Text(m.content, style: AppTypography.bodyMedium.copyWith(color: textColor, height: 1.35)),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  m.isFailed ? 'Not sent · tap to retry' : AppFormatters.time(m.createdAt),
                  style: AppTypography.caption.copyWith(color: metaColor, fontSize: 10.5),
                ),
                const SizedBox(width: 4),
                status(),
              ],
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: lastInGroup ? 10 : 3),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!mine) ...[
            showAvatar
                ? UserAvatar(name: name, seed: m.userId, size: avatarSize)
                : const SizedBox(width: avatarSize),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (showName)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 3),
                    child: Text(
                      name,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.avatarColor(m.userId),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                bubble,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
