// End-to-end smoke test of the demo-mode UI: walks through every tab and
// sheet on a small phone screen so layout overflows and runtime errors fail.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trip_buddy/app.dart';
import 'package:trip_buddy/core/data/demo_store.dart';
import 'package:trip_buddy/core/widgets/gradient_button.dart';

const tripId = 'trip-1';

Future<void> settle(WidgetTester tester, [int frames = 20]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Taps the submit button of the open bottom sheet.
Future<void> submitSheet(WidgetTester tester) async {
  final button = find.byType(GradientButton).last;
  await tester.ensureVisible(button);
  await settle(tester, 4);
  await tester.tap(button);
  await settle(tester, 30);
}

Future<void> closeSheet(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).last).pop();
  await settle(tester);
}

Future<void> clearSnackBars(WidgetTester tester) async {
  tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).clearSnackBars();
  await settle(tester, 8);
}

/// Text widgets only (not text inside input fields).
Finder label(String text) => find.byWidgetPredicate((w) => w is Text && w.data == text);

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({'is_demo_mode': true, 'demo_display_name': 'Alex'});
    DemoStore.reset();
  });

  Future<void> boot(WidgetTester tester, {Size size = const Size(360, 760)}) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ProviderScope(child: TripBuddyApp()));
    await settle(tester, 40);
  }

  Future<void> openTrip(WidgetTester tester) async {
    await tester.tap(label('Darjeeling Adventure').first);
    await settle(tester, 30);
    expect(find.byType(NavigationBar), findsOneWidget);
  }

  testWidgets('demo: home shows trips and actions', (tester) async {
    await boot(tester);
    expect(label('Darjeeling Adventure'), findsWidgets);
    expect(label('New trip'), findsOneWidget);
    expect(label('Join trip'), findsOneWidget);
  });

  testWidgets('demo: add a plan item', (tester) async {
    await boot(tester);
    await openTrip(tester);

    await tester.tap(label('Add plan'));
    await settle(tester);
    expect(label('Add to plan'), findsWidgets);
    await tester.enterText(find.byType(TextFormField).first, 'Toy train ride');
    await submitSheet(tester);

    final items = DemoStore.listFor(DemoStore.itinerary, tripId);
    expect(items.any((i) => i.title == 'Toy train ride'), isTrue);
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('demo: add an expense, open it, settle up exists', (tester) async {
    await boot(tester);
    await openTrip(tester);

    await tester.tap(label('Expenses'));
    await settle(tester);
    expect(label('TOTAL TRIP SPEND'), findsOneWidget);

    await tester.tap(label('Add expense'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField).at(0), '900');
    await tester.enterText(find.byType(TextFormField).at(1), 'Momos for everyone');
    await settle(tester, 4);
    await submitSheet(tester);

    final expense = DemoStore.listFor(DemoStore.expenses, tripId).where((e) => e.title == 'Momos for everyone').single;
    expect(expense.amount, 900);
    expect(expense.splits.fold<double>(0, (s, x) => s + x.amount), closeTo(900, 0.001));
    expect(find.byType(BottomSheet), findsNothing);

    await clearSnackBars(tester);
    await tester.scrollUntilVisible(label('Momos for everyone'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(label('Momos for everyone'));
    await settle(tester);
    expect(label('SPLIT BETWEEN'), findsOneWidget);
    expect(label('Delete expense'), findsOneWidget);
    await closeSheet(tester);
  });

  testWidgets('demo: packing add, toggle, filter', (tester) async {
    await boot(tester);
    await openTrip(tester);

    await tester.tap(label('Packing'));
    await settle(tester);
    await tester.tap(label('Add items'));
    await settle(tester);
    expect(label('Add to packing list'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Woollen cap, Gloves');
    await settle(tester, 4);
    await submitSheet(tester);

    final names = DemoStore.listFor(DemoStore.packing, tripId).map((i) => i.itemName);
    expect(names, containsAll(['Woollen cap', 'Gloves']));
    expect(find.byType(BottomSheet), findsNothing);

    // Toggle the first visible item.
    final before = DemoStore.listFor(DemoStore.packing, tripId).where((i) => i.isPacked).length;
    await tester.tap(find.byType(Checkbox).first);
    await settle(tester, 6);
    final after = DemoStore.listFor(DemoStore.packing, tripId).where((i) => i.isPacked).length;
    expect(after, isNot(before));

    await tester.tap(find.textContaining('Mine ('));
    await settle(tester, 6);
  });

  testWidgets('demo: notes and polls', (tester) async {
    await boot(tester);
    await openTrip(tester);

    await tester.tap(label('Notes').last);
    await settle(tester);
    await tester.tap(label('New note'));
    await settle(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'Hotel Wi-Fi');
    await tester.enterText(find.byType(TextFormField).at(1), 'Password: mountains123');
    await submitSheet(tester);
    expect(DemoStore.listFor(DemoStore.notes, tripId).any((n) => n.title == 'Hotel Wi-Fi'), isTrue);

    await tester.tap(label('Polls'));
    await settle(tester);
    expect(label('New poll'), findsOneWidget);
    await tester.tap(label('New poll'));
    await settle(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Dinner tonight?');
    await tester.enterText(fields.at(1), 'Momos');
    await tester.enterText(fields.at(2), 'Thukpa');
    await submitSheet(tester);
    final poll = DemoStore.listFor(DemoStore.polls, tripId).where((p) => p.question == 'Dinner tonight?').single;
    expect(poll.options.map((o) => o.optionText), ['Momos', 'Thukpa']);

    // Vote on the new poll.
    await clearSnackBars(tester);
    await tester.scrollUntilVisible(label('Thukpa'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(label('Thukpa'));
    await settle(tester, 6);
    final voted = DemoStore.listFor(DemoStore.polls, tripId).where((p) => p.question == 'Dinner tonight?').single;
    expect(voted.hasVoted(DemoStore.currentUserId), isTrue);
  });

  testWidgets('demo: chat send', (tester) async {
    await boot(tester);
    await openTrip(tester);

    await tester.tap(label('Chat'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Hello from the test');
    await settle(tester, 4);
    await tester.tap(find.byTooltip('Send'));
    await settle(tester, 10);
    expect(label('Hello from the test'), findsOneWidget);
    expect(DemoStore.listFor(DemoStore.messages, tripId).last.content, 'Hello from the test');
  });

  testWidgets('demo: trip menu and members sheet', (tester) async {
    await boot(tester);
    await openTrip(tester);

    await tester.tap(find.byTooltip('Trip options'));
    await settle(tester);
    await tester.tap(find.textContaining('Members ('));
    await settle(tester);
    expect(label('Trip crew'), findsOneWidget);
    await closeSheet(tester);

    await tester.tap(find.byTooltip('Invite friends'));
    await settle(tester);
    expect(find.textContaining('DJG24X'), findsWidgets);
    await closeSheet(tester);
  });

  testWidgets('demo: home sheets (new trip, join, profile)', (tester) async {
    await boot(tester);

    await tester.tap(label('New trip'));
    await settle(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    await closeSheet(tester);

    await tester.tap(label('Join trip'));
    await settle(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    await closeSheet(tester);
  });

  testWidgets('demo: dark mode and large text do not overflow', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await boot(tester, size: const Size(340, 700));

    await openTrip(tester);
    for (final tab in ['Packing', 'Notes', 'Chat', 'Plan', 'Expenses']) {
      await tester.tap(label(tab).last);
      await settle(tester);
    }
    await tester.tap(label('Add expense').last);
    await settle(tester);
  });
}
