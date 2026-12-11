import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/design/tb.dart';

/// Opens the "How to use TripBuddy" guide.
Future<void> openGuide(BuildContext context) {
  return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GuideScreen()));
}

/// Whether the "New to TripBuddy?" card on Home has been closed on this phone.
class GuideDismissedNotifier extends StateNotifier<bool> {
  static const _key = 'guide_dismissed';

  // Starts hidden so the card doesn't flash for people who already closed it.
  GuideDismissedNotifier() : super(true) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) state = prefs.getBool(_key) ?? false;
  }

  Future<void> dismiss() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}

final guideDismissedProvider = StateNotifierProvider<GuideDismissedNotifier, bool>((ref) => GuideDismissedNotifier());

/// Home card that points new people to the guide.
class GuideCard extends ConsumerWidget {
  const GuideCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(guideDismissedProvider)) return const SizedBox.shrink();
    final notifier = ref.read(guideDismissedProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TbCard(
        color: TB.lavender,
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        onTap: () {
          notifier.dismiss();
          openGuide(context);
        },
        child: Row(
          children: [
            const TbIconBox('help', tone: TbTone.violet, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('New to TripBuddy?', style: TB.t(14, weight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text('See how it works in one minute', style: TB.t(12, color: TB.muted)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hide',
              onPressed: notifier.dismiss,
              icon: const TbIcon('close', size: 18, color: TB.faint),
            ),
          ],
        ),
      ),
    );
  }
}

/// Six short steps that cover everything in the app.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  static const _steps = [
    _Step('trips', TbTone.blue, 'Start or join a trip', [
      'Tap New trip and add the name, place and dates.',
      'Show friends the trip QR, or send them the 6-letter code.',
      'Friends tap Join trip, then scan the QR or type the code.',
    ]),
    _Step('qr', TbTone.coral, 'Add your UPI QR', [
      'Profile → My UPI QR → upload a screenshot of your UPI QR from GPay, PhonePe, Paytm or any UPI app.',
      'Now friends can pay you back in a tap.',
    ]),
    _Step('users', TbTone.green, 'Add a group expense', [
      'Expenses → Group expenses → +.',
      'Write what it was for, the amount and who paid.',
      'Tick who was part of it. TripBuddy splits it equally.',
    ]),
    _Step('wallet', TbTone.amber, 'Track your own money', [
      'Expenses → My expenses → Set my trip money: how much you are taking.',
      'Add things only you paid for with +. Only you can see them.',
      'Money left goes down by itself, including your share of group bills.',
    ]),
    _Step('check', TbTone.violet, 'Settle up with UPI', [
      'Expenses → Settle up shows who pays whom, in the fewest payments.',
      'Tap Pay. The amount you owe is filled in: change it if you are paying less or more.',
      'Then pick GPay, PhonePe, Paytm, or Other app to see every UPI app on your phone.',
      'After paying, tap I paid so everyone sees it. Got paid in cash? Tap Got it.',
    ]),
    _Step('calendar', TbTone.sky, 'Plan together', [
      'Trips tab → Itinerary for the day plan, Packing for who brings what.',
      'Polls to decide things, Group chat to talk.',
      'The Activity tab shows everything friends add.',
    ]),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TB.bg,
      appBar: const TbSubHeader(title: 'How to use TripBuddy', subtitle: '6 quick steps'),
      body: TbDotted(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
          itemCount: _steps.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            if (i == _steps.length) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Tip: pull down on any page to refresh it.',
                  textAlign: TextAlign.center,
                  style: TB.t(12.5, color: TB.muted),
                ),
              );
            }
            return _StepCard(number: i + 1, step: _steps[i]);
          },
        ),
      ),
    );
  }
}

class _Step {
  final String icon;
  final TbTone tone;
  final String title;
  final List<String> lines;
  const _Step(this.icon, this.tone, this.title, this.lines);
}

class _StepCard extends StatelessWidget {
  final int number;
  final _Step step;
  const _StepCard({required this.number, required this.step});

  @override
  Widget build(BuildContext context) {
    return TbCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TbIconBox(step.icon, tone: step.tone, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('STEP $number', style: TB.label(10, color: TB.eyebrow, spacing: 1.2)),
                    const SizedBox(height: 2),
                    Text(step.title, style: TB.h(17)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final line in step.lines)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 9),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: TB.blue, shape: BoxShape.circle),
                    ),
                  ),
                  Expanded(child: Text(line, style: TB.t(13.5, height: 1.4))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
