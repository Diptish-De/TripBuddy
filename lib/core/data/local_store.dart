import '../../features/auth/domain/user_entity.dart';
import '../../features/trips/domain/trip_entity.dart';
import '../../features/itinerary/domain/itinerary_item_entity.dart';
import '../../features/expenses/domain/expense_entity.dart';
import '../../features/packing/domain/packing_item_entity.dart';
import '../../features/notes/domain/note_entity.dart';
import '../../features/voting/domain/poll_entity.dart';
import '../../features/chat/domain/message_entity.dart';

/// Empty in-memory storage used only when there is no server session (for
/// example in automated checks). It starts with no data at all; real users
/// always go through Supabase.
class LocalStore {
  LocalStore._();

  static String currentUserId = 'local-user';
  static String currentUserName = 'You';

  static final List<TripEntity> trips = [];
  static final Map<String, List<ItineraryItemEntity>> itinerary = {};
  static final Map<String, List<ExpenseEntity>> expenses = {};
  static final Map<String, List<PackingItemEntity>> packing = {};
  static final Map<String, List<NoteEntity>> notes = {};
  static final Map<String, List<PollEntity>> polls = {};
  static final Map<String, List<MessageEntity>> messages = {};

  /// userId → display name for people known locally.
  static final Map<String, String> userNames = {};

  static String nameOf(String id) => id == currentUserId ? currentUserName : (userNames[id] ?? 'Member');

  static UserEntity userEntity(String id) => UserEntity(id: id, displayName: nameOf(id), email: '', createdAt: DateTime.now());

  static void reset() {
    trips.clear();
    itinerary.clear();
    expenses.clear();
    packing.clear();
    notes.clear();
    polls.clear();
    messages.clear();
    userNames.clear();
  }

  static List<T> listFor<T>(Map<String, List<T>> map, String tripId) => map.putIfAbsent(tripId, () => <T>[]);

  static List<TripEntity> tripsForCurrentUser() =>
      trips.where((t) => t.members.any((m) => m.userId == currentUserId)).toList();
}
