import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tb.dart';
import '../../../../core/utils/errors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/ui.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../trips/domain/trip_entity.dart';
import '../../../trips/presentation/providers/trip_provider.dart';
import '../../../trips/presentation/widgets/members_sheet.dart';
import '../../domain/message_entity.dart';
import '../providers/chat_provider.dart';

/// Messages closer together than this from the same person share one header.
const _groupGap = Duration(minutes: 5);
const _bubbleGrey = Color(0xFFF1F3F7);
const _metaGrey = Color(0xFF929AAA);

/// The trip's group chat, live over Supabase realtime.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.tripId});
  final String tripId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToLatest() {
    // The list is reversed, so the newest message sits at offset 0.
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  Future<void> _send(String tripId) async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    _scrollToLatest();
    try {
      await ref.read(chatProvider(tripId).notifier).sendMessage(text);
    } catch (_) {
      if (mounted) showSnack(context, 'Message not sent. Tap it to retry.', error: true);
    }
  }

  void _showMessageActions(String tripId, MessageEntity m) {
    final notifier = ref.read(chatProvider(tripId).notifier);
    showAppSheet<void>(
      context,
      title: m.isFailed ? 'Message not sent' : 'Message',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (m.isFailed) ...[
            _ActionRow(
              icon: 'send',
              label: 'Try again',
              onTap: () {
                Navigator.pop(sheet);
                runGuarded(context, () => notifier.retry(m.id));
              },
            ),
            _ActionRow(
              icon: 'trash',
              label: "Don't send",
              danger: true,
              onTap: () {
                Navigator.pop(sheet);
                notifier.discard(m.id);
              },
            ),
          ],
          _ActionRow(
            icon: 'copy',
            label: 'Copy text',
            onTap: () {
              Navigator.pop(sheet);
              copyToClipboard(context, m.content, label: 'Message');
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trip = ref.watch(tripByIdProvider(widget.tripId));
    if (trip == null) {
      final loading = ref.watch(tripsProvider.select((s) => s.isLoading && !s.hasValue));
      return _MissingTrip(loading: loading);
    }

    final canSend = _input.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: TB.bg,
      appBar: TbSubHeader(
        title: '${trip.name} crew',
        subtitle: AppFormatters.plural(trip.members.length, 'member'),
        action: TbRoundButton(
          icon: 'users',
          tooltip: 'Members',
          background: Colors.transparent,
          onTap: () => showMembersSheet(context, trip),
        ),
      ),
      body: TbDotted(
        child: Column(
          children: [
            Expanded(child: _buildMessages(trip)),
            _Composer(
              controller: _input,
              focusNode: _focus,
              canSend: canSend,
              onSend: () => _send(trip.id),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages(TripEntity trip) {
    final async = ref.watch(chatProvider(trip.id));
    final notifier = ref.read(chatProvider(trip.id).notifier);
    final uid = ref.watch(currentUserIdProvider);
    final names = ref.watch(tripMemberNamesProvider(trip.id));

    if (!async.hasValue) {
      if (async.hasError) {
        return _CenteredMessage(
          icon: 'close',
          tone: TbTone.coral,
          title: "Couldn't load messages",
          body: friendlyError(async.error!),
          action: 'Try again',
          onAction: () => notifier.refresh(),
        );
      }
      return const Center(child: CircularProgressIndicator(color: TB.blue));
    }

    final messages = async.requireValue;
    if (messages.isEmpty) {
      return _CenteredMessage(
        emoji: '👋',
        title: 'Say hi to the crew',
        body: 'Messages here are only visible to people in ${trip.name}.',
      );
    }

    final list = messages.reversed.toList();
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      itemCount: list.length,
      itemBuilder: (context, i) {
        final m = list[i];
        final older = i + 1 < list.length ? list[i + 1] : null;
        final newer = i > 0 ? list[i - 1] : null;
        final newDay = older == null || !_sameDay(older.createdAt, m.createdAt);
        final firstInGroup = newDay || !_sameGroup(older, m);
        final lastInGroup = newer == null || !_sameDay(newer.createdAt, m.createdAt) || !_sameGroup(m, newer);
        final mine = m.userId == uid;
        final name = names[m.userId] ?? (m.userName.isNotEmpty ? m.userName : 'Former member');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (newDay) _DayDivider(date: m.createdAt),
            if (m.isSystem)
              _SystemLine(text: m.content)
            else
              _Bubble(
                message: m,
                mine: mine,
                name: name,
                firstInGroup: firstInGroup,
                lastInGroup: lastInGroup,
                onTap: m.isFailed ? () => _showMessageActions(trip.id, m) : null,
                onLongPress: () => _showMessageActions(trip.id, m),
              ),
          ],
        );
      },
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _sameGroup(MessageEntity? earlier, MessageEntity later) {
    if (earlier == null) return false;
    if (earlier.isSystem || later.isSystem) return false;
    return earlier.userId == later.userId && later.createdAt.difference(earlier.createdAt).abs() < _groupGap;
  }
}

// ───────────────────────────── Messages ─────────────────────────────

class _DayDivider extends StatelessWidget {
  final DateTime date;
  const _DayDivider({required this.date});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 18),
      child: Text(
        AppFormatters.relativeDay(date).toUpperCase(),
        textAlign: TextAlign.center,
        style: TB.label(10.5, color: const Color(0xFF9AA2B2), spacing: 1.2),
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
      padding: const EdgeInsets.fromLTRB(24, 2, 24, 14),
      child: Text(text, textAlign: TextAlign.center, style: TB.t(11.5, color: TB.faint)),
    );
  }
}

class _Bubble extends StatelessWidget {
  final MessageEntity message;
  final bool mine;
  final String name;
  final bool firstInGroup;
  final bool lastInGroup;
  final VoidCallback? onTap;
  final VoidCallback onLongPress;

  const _Bubble({
    required this.message,
    required this.mine,
    required this.name,
    required this.firstInGroup,
    required this.lastInGroup,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final m = message;
    const avatarSize = 36.0;
    const corner = Radius.circular(14);
    const tight = Radius.circular(4);
    final radius = BorderRadius.only(
      topLeft: !mine && firstInGroup ? tight : corner,
      topRight: mine && firstInGroup ? tight : corner,
      bottomLeft: corner,
      bottomRight: corner,
    );
    final color = mine ? (m.isFailed ? TB.red : TB.blue) : _bubbleGrey;
    final header = '${mine ? 'You' : AppFormatters.firstName(name)} · ${AppFormatters.time(m.createdAt)}';

    final bubble = GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: m.isPending ? 0.7 : 1,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: color, borderRadius: radius),
          child: Text(
            m.content,
            style: TB.t(13.5, color: mine ? Colors.white : TB.navy, height: 1.45),
          ),
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: lastInGroup ? 18 : 5),
      child: Row(
        mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!mine) ...[
            firstInGroup
                ? UserAvatar(name: name, seed: m.userId, size: avatarSize, borderColor: Colors.white)
                : const SizedBox(width: avatarSize),
            const SizedBox(width: 9),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (firstInGroup) ...[
                  Text(
                    header,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TB.t(10.5, color: _metaGrey, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                ],
                bubble,
                if (m.isFailed)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Not sent · tap to retry',
                      style: TB.t(11, color: TB.red, weight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Composer ─────────────────────────────

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool canSend;
  final VoidCallback onSend;

  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.canSend,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: TB.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                  cursorColor: TB.blue,
                  style: TB.t(14),
                  decoration: InputDecoration(
                    hintText: 'Message the group',
                    hintStyle: TB.t(14, color: TB.faint),
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFFF8F9FB),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: border(TB.border),
                    enabledBorder: border(TB.border),
                    focusedBorder: border(TB.blue, 1.5),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SendButton(enabled: canSend, onTap: onSend),
            ],
          ),
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  const _SendButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Tooltip(
      message: 'Send',
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: enabled ? 1 : 0.45,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: const [BoxShadow(color: TB.blueDark, offset: Offset(0, 3))],
          ),
          child: Material(
            color: TB.blue,
            borderRadius: radius,
            child: InkWell(
              onTap: enabled ? onTap : null,
              borderRadius: radius,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Center(child: TbIcon('send', size: 19, color: Colors.white)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Bits ─────────────────────────────

class _ActionRow extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  const _ActionRow({required this.icon, required this.label, required this.onTap, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final color = danger ? TB.red : TB.navy;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
        child: Row(
          children: [
            TbIcon(icon, size: 20, color: color),
            const SizedBox(width: 14),
            Expanded(child: Text(label, style: TB.t(14.5, color: color, weight: FontWeight.w600))),
          ],
        ),
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  final String? emoji;
  final String? icon;
  final TbTone tone;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  const _CenteredMessage({
    this.emoji,
    this.icon,
    this.tone = TbTone.violet,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (emoji != null) Text(emoji!, style: const TextStyle(fontSize: 46)),
            if (icon != null) TbIconBox(icon!, tone: tone, size: 62),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: TB.h(20)),
            const SizedBox(height: 6),
            Text(body, textAlign: TextAlign.center, style: TB.t(13.5, color: TB.muted)),
            if (action != null) ...[
              const SizedBox(height: 20),
              SizedBox(width: 240, child: TbPrimaryButton(label: action!, onPressed: onAction)),
            ],
          ],
        ),
      ),
    );
  }
}

class _MissingTrip extends StatelessWidget {
  final bool loading;
  const _MissingTrip({required this.loading});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TB.bg,
      appBar: TbSubHeader(title: 'Group chat', subtitle: loading ? 'Loading…' : 'Not available'),
      body: TbDotted(
        child: Center(
          child: loading
              ? const CircularProgressIndicator(color: TB.blue)
              : Text('Trip not found', style: TB.t(14, color: TB.muted)),
        ),
      ),
    );
  }
}
