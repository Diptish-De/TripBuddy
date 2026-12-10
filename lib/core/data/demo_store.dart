import 'package:uuid/uuid.dart';
import '../../features/auth/domain/user_entity.dart';
import '../../features/trips/domain/trip_entity.dart';
import '../../features/itinerary/domain/itinerary_item_entity.dart';
import '../../features/expenses/domain/expense_entity.dart';
import '../../features/expenses/domain/balance_calculator.dart';
import '../../features/packing/domain/packing_item_entity.dart';
import '../../features/notes/domain/note_entity.dart';
import '../../features/voting/domain/poll_entity.dart';
import '../../features/chat/domain/message_entity.dart';

const _uuid = Uuid();

/// In-memory sample data for demo mode. Nothing here is sent to a server;
/// edits last until the app is closed or demo mode is exited.
class DemoStore {
  DemoStore._();

  static const currentUserId = 'user-1';
  static String currentUserName = 'You';

  static bool _seeded = false;
  static final List<TripEntity> trips = [];
  static final Map<String, List<ItineraryItemEntity>> itinerary = {};
  static final Map<String, List<ExpenseEntity>> expenses = {};
  static final Map<String, List<PackingItemEntity>> packing = {};
  static final Map<String, List<NoteEntity>> notes = {};
  static final Map<String, List<PollEntity>> polls = {};
  static final Map<String, List<MessageEntity>> messages = {};

  static const _friends = {
    'user-2': 'Arjun Mehta',
    'user-3': 'Priya Sharma',
    'user-4': 'Rahul Singh',
    'user-5': 'Sneha Patel',
    'user-6': 'Vikram Das',
  };

  static Map<String, String> get userNames => {currentUserId: currentUserName, ..._friends};

  static String nameOf(String id) => userNames[id] ?? 'Member';

  static UserEntity userEntity(String id) => UserEntity(
        id: id,
        displayName: nameOf(id),
        email: '${id.replaceAll('-', '')}@demo.tripbuddy',
        createdAt: DateTime(2024, 1, 1),
      );

  static void reset() {
    _seeded = false;
    trips.clear();
    itinerary.clear();
    expenses.clear();
    packing.clear();
    notes.clear();
    polls.clear();
    messages.clear();
  }

  static List<T> listFor<T>(Map<String, List<T>> map, String tripId) {
    ensureSeeded();
    return map.putIfAbsent(tripId, () => <T>[]);
  }

  /// Trip members with the current demo name applied.
  static List<TripEntity> tripsForCurrentUser() {
    ensureSeeded();
    return trips
        .where((t) => t.members.any((m) => m.userId == currentUserId))
        .map((t) => t.copyWith(
              members: t.members
                  .map((m) => TripMemberEntity(
                        id: m.id,
                        tripId: m.tripId,
                        userId: m.userId,
                        role: m.role,
                        joinedAt: m.joinedAt,
                        user: userEntity(m.userId),
                      ))
                  .toList(),
            ))
        .toList();
  }

  static TripMemberEntity _member(String tripId, String userId, String role, int daysAgo) => TripMemberEntity(
        id: _uuid.v4(),
        tripId: tripId,
        userId: userId,
        role: role,
        joinedAt: DateTime.now().subtract(Duration(days: daysAgo)),
        user: userEntity(userId),
      );

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  static void ensureSeeded() {
    if (_seeded) return;
    _seeded = true;
    final today = _today();

    // ── Trips ──
    final t1Start = today.add(const Duration(days: 12));
    trips.addAll([
      TripEntity(
        id: 'trip-1',
        name: 'Darjeeling Adventure',
        description: 'A week in the hills with the squad! Tea gardens, toy train, sunrise at Tiger Hill.',
        destination: 'Darjeeling, West Bengal',
        startDate: t1Start,
        endDate: t1Start.add(const Duration(days: 4)),
        inviteCode: 'DJG24X',
        createdBy: currentUserId,
        createdAt: today.subtract(const Duration(days: 5)),
        members: [
          _member('trip-1', currentUserId, 'admin', 5),
          for (final (i, id) in ['user-2', 'user-3', 'user-4', 'user-5', 'user-6'].indexed)
            _member('trip-1', id, 'member', 4 - i),
        ],
      ),
      TripEntity(
        id: 'trip-2',
        name: 'Goa Beach Vibes',
        description: 'Sun, sand, and good times!',
        destination: 'Goa',
        startDate: today.add(const Duration(days: 45)),
        endDate: today.add(const Duration(days: 49)),
        inviteCode: 'GOA4FN',
        createdBy: 'user-2',
        createdAt: today.subtract(const Duration(days: 2)),
        members: [
          _member('trip-2', 'user-2', 'admin', 2),
          _member('trip-2', currentUserId, 'member', 1),
          _member('trip-2', 'user-3', 'member', 0),
        ],
      ),
      TripEntity(
        id: 'trip-3',
        name: 'Manali Backpacking',
        description: 'Mountains are calling and we must go!',
        destination: 'Manali, Himachal Pradesh',
        startDate: today.subtract(const Duration(days: 40)),
        endDate: today.subtract(const Duration(days: 35)),
        inviteCode: 'MNL3BK',
        createdBy: currentUserId,
        createdAt: today.subtract(const Duration(days: 60)),
        members: [
          _member('trip-3', currentUserId, 'admin', 60),
          _member('trip-3', 'user-4', 'member', 58),
          _member('trip-3', 'user-5', 'member', 57),
        ],
      ),
    ]);

    // ── Itinerary (trip-1) ──
    DateTime at(int day, int h, int m) => DateTime(t1Start.year, t1Start.month, t1Start.day + day, h, m);
    ItineraryItemEntity item(String title, String cat, int day, int h, int m,
            {int? endH, int? endM, String? desc, String? loc, String by = currentUserId}) =>
        ItineraryItemEntity(
          id: _uuid.v4(),
          tripId: 'trip-1',
          title: title,
          description: desc,
          location: loc,
          date: at(day, 0, 0),
          startTime: at(day, h, m),
          endTime: endH != null ? at(day, endH, endM ?? 0) : null,
          category: cat,
          addedBy: by,
          sortOrder: 0,
          createdAt: today,
        );
    itinerary['trip-1'] = [
      item('Train to NJP', 'transport', 0, 6, 30, endH: 14, desc: 'Vande Bharat from Howrah', loc: 'Howrah Station'),
      item('Shared jeep to Darjeeling', 'transport', 0, 15, 0, endH: 18, loc: 'NJP Station', by: 'user-2'),
      item('Check-in at hotel', 'stay', 0, 18, 30, desc: 'Hotel Pine Ridge, Mall Road', loc: 'Mall Road, Darjeeling'),
      item("Dinner at Glenary's", 'food', 0, 20, 0, loc: "Glenary's, Nehru Road", by: 'user-3'),
      item('Tiger Hill sunrise', 'activity', 1, 4, 0, endH: 7, desc: 'Sunrise over Kanchenjunga — carry warm clothes!', loc: 'Tiger Hill'),
      item('Batasia Loop', 'activity', 1, 9, 0, endH: 11, loc: 'Batasia Loop', by: 'user-4'),
      item('Happy Valley tea estate', 'activity', 1, 14, 0, endH: 16, desc: 'Tour & tasting', loc: 'Happy Valley Tea Estate', by: 'user-5'),
      item('Toy train joy ride', 'activity', 2, 15, 0, endH: 17, loc: 'Darjeeling Station', by: 'user-6'),
    ];

    // ── Expenses (trip-1) ──
    const everyone = ['user-1', 'user-2', 'user-3', 'user-4', 'user-5', 'user-6'];
    ExpenseEntity exp(String title, double amount, String cat, String paidBy, int daysAgo) {
      final id = _uuid.v4();
      final shares = BalanceCalculator.splitEqually(amount, everyone.length);
      return ExpenseEntity(
        id: id,
        tripId: 'trip-1',
        paidBy: paidBy,
        paidByName: nameOf(paidBy),
        title: title,
        amount: amount,
        category: cat,
        splits: [
          for (var i = 0; i < everyone.length; i++)
            ExpenseSplitEntity(
              id: _uuid.v4(),
              expenseId: id,
              userId: everyone[i],
              userName: nameOf(everyone[i]),
              amount: shares[i],
            ),
        ],
        createdAt: DateTime.now().subtract(Duration(days: daysAgo, hours: daysAgo * 3)),
      );
    }

    expenses['trip-1'] = [
      exp('Train tickets', 8400, 'transport', 'user-1', 4),
      exp('Hotel booking (3 nights)', 18000, 'stay', 'user-3', 3),
      exp('Toy train tickets', 3000, 'activity', 'user-2', 3),
      exp('Tiger Hill jeep', 2400, 'transport', 'user-4', 2),
      exp("Dinner at Glenary's", 3600, 'food', 'user-1', 1),
      exp("Lunch at Keventer's", 2100, 'food', 'user-5', 1),
    ];

    // ── Packing (trip-1) ──
    PackingItemEntity pk(String name, String cat, {String? to, bool packed = false}) => PackingItemEntity(
          id: _uuid.v4(),
          tripId: 'trip-1',
          itemName: name,
          category: cat,
          assignedTo: to,
          assignedToName: to != null ? nameOf(to) : null,
          isPacked: packed,
          addedBy: to ?? currentUserId,
          createdAt: today,
        );
    packing['trip-1'] = [
      pk('Warm jacket', 'clothing', to: currentUserId, packed: true),
      pk('Thermal wear', 'clothing', to: currentUserId),
      pk('Rain poncho', 'clothing', to: 'user-3'),
      pk('Sunscreen SPF 50', 'toiletries', to: 'user-5', packed: true),
      pk('Power bank', 'electronics', to: 'user-2'),
      pk('Camera + tripod', 'electronics', to: 'user-6', packed: true),
      pk('ID proofs', 'documents'),
      pk('First aid kit', 'medicine', to: 'user-4'),
      pk('Snacks for the train', 'food'),
    ];

    // ── Notes (trip-1) ──
    NoteEntity note(String title, String content, String by, int daysAgo, {bool pinned = false}) => NoteEntity(
          id: _uuid.v4(),
          tripId: 'trip-1',
          title: title,
          content: content,
          isPinned: pinned,
          addedBy: by,
          addedByName: nameOf(by),
          createdAt: DateTime.now().subtract(Duration(days: daysAgo)),
          updatedAt: DateTime.now().subtract(Duration(days: daysAgo)),
        );
    notes['trip-1'] = [
      note('Hotel booking', 'Hotel Pine Ridge, Mall Road\nBooking ID: HTL-2024-8834\nCheck-in 2 PM · Check-out 11 AM\nWiFi: pineridge2024\n\n3 rooms (2 sharing each)', 'user-3', 3, pinned: true),
      note('Train details', 'Howrah → NJP\nPNR: 4521-7789-3344\nCoach C2, seats 21–26\nDeparts 6:30 AM — be at the station by 6!', currentUserId, 4, pinned: true),
      note('Emergency contacts', 'Hotel: +91 354-225-4078\nLocal guide (Tenzing): +91 98320-45672\nNearest hospital: Planters Hospital', currentUserId, 2),
      note('Must-try food', "1. Glenary's — bakery\n2. Keventer's — breakfast\n3. Kunga — Tibetan\n4. Sonam's Kitchen — momos", 'user-5', 1),
    ];

    // ── Polls (trip-1) ──
    PollOptionEntity opt(String pollId, String text, int order, List<String> voters) {
      final id = _uuid.v4();
      return PollOptionEntity(
        id: id,
        pollId: pollId,
        optionText: text,
        sortOrder: order,
        votes: [
          for (final v in voters) PollVoteEntity(id: _uuid.v4(), optionId: id, userId: v, userName: nameOf(v)),
        ],
      );
    }

    polls['trip-1'] = [
      PollEntity(
        id: 'poll-2',
        tripId: 'trip-1',
        question: 'What cuisine for Day 2 dinner?',
        createdBy: 'user-5',
        createdByName: nameOf('user-5'),
        createdAt: DateTime.now().subtract(const Duration(hours: 6)),
        options: [
          opt('poll-2', 'Tibetan 🥟', 0, ['user-5']),
          opt('poll-2', 'Bengali', 1, ['user-3', 'user-4']),
          opt('poll-2', 'Continental', 2, []),
        ],
      ),
      PollEntity(
        id: 'poll-1',
        tripId: 'trip-1',
        question: 'River rafting at Teesta on the way back?',
        createdBy: 'user-2',
        createdByName: nameOf('user-2'),
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        options: [
          opt('poll-1', 'Yes, definitely! 🏄', 0, ['user-2', 'user-6']),
          opt('poll-1', 'Maybe, depends on weather', 1, ['user-3']),
          opt('poll-1', 'No, too risky 😅', 2, ['user-4']),
        ],
      ),
    ];

    // ── Chat (trip-1) ──
    final now = DateTime.now();
    MessageEntity msg(String by, String text, Duration ago) => MessageEntity(
          id: _uuid.v4(),
          tripId: 'trip-1',
          userId: by,
          userName: nameOf(by),
          content: text,
          createdAt: now.subtract(ago),
        );
    messages['trip-1'] = [
      msg('user-2', "Let's gooo! 🏔️ This is going to be epic!", const Duration(days: 4, hours: 22)),
      msg('user-3', "I've booked the hotel — details are pinned in Notes.", const Duration(days: 4, hours: 20)),
      msg(currentUserId, "Amazing, thanks Priya! I'll handle the train tickets.", const Duration(days: 4, hours: 19)),
      msg('user-5', 'Should I bring the DSLR or are phone cameras enough?', const Duration(days: 3, hours: 10)),
      msg('user-6', "I'm bringing my camera and tripod, don't worry! 📸", const Duration(days: 3, hours: 9)),
      msg('user-4', "Pack warm, it'll be around 5–8°C there 🥶", const Duration(days: 2, hours: 5)),
      msg(currentUserId, 'Added the Tiger Hill sunrise to the plan. Wake-up call at 3:30 AM! 😤', const Duration(hours: 27)),
      msg('user-2', '3:30 AM?! 😱 Okay fine, it better be worth it', const Duration(hours: 26)),
      msg('user-5', 'Vote on the dinner poll btw! 🍽️', const Duration(hours: 6)),
    ];
  }
}
