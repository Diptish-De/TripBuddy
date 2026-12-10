class PackingItemEntity {
  final String id;
  final String tripId;
  final String itemName;
  final String category; // see PackingCategories
  final String? assignedTo;
  final String? assignedToName;
  final bool isPacked;
  final String addedBy;
  final DateTime createdAt;

  const PackingItemEntity({
    required this.id,
    required this.tripId,
    required this.itemName,
    required this.category,
    this.assignedTo,
    this.assignedToName,
    this.isPacked = false,
    required this.addedBy,
    required this.createdAt,
  });

  PackingItemEntity copyWith({
    String? itemName,
    String? category,
    String? assignedTo,
    String? assignedToName,
    bool clearAssignee = false,
    bool? isPacked,
  }) {
    return PackingItemEntity(
      id: id,
      tripId: tripId,
      itemName: itemName ?? this.itemName,
      category: category ?? this.category,
      assignedTo: clearAssignee ? null : (assignedTo ?? this.assignedTo),
      assignedToName: clearAssignee ? null : (assignedToName ?? this.assignedToName),
      isPacked: isPacked ?? this.isPacked,
      addedBy: addedBy,
      createdAt: createdAt,
    );
  }
}

class PackingCategories {
  PackingCategories._();

  static const List<String> all = [
    'clothing',
    'toiletries',
    'electronics',
    'documents',
    'medicine',
    'food',
    'gear',
    'other',
  ];

  static const Map<String, String> emoji = {
    'clothing': '👕',
    'toiletries': '🧴',
    'electronics': '🔌',
    'documents': '🪪',
    'medicine': '💊',
    'food': '🍫',
    'gear': '🎒',
    'other': '📦',
  };

  static const Map<String, String> label = {
    'clothing': 'Clothing',
    'toiletries': 'Toiletries',
    'electronics': 'Electronics',
    'documents': 'Documents',
    'medicine': 'Medicine',
    'food': 'Snacks',
    'gear': 'Gear',
    'other': 'Other',
  };

  /// Quick-add suggestions shown in the add-item sheet.
  static const Map<String, String> suggestions = {
    'Phone charger': 'electronics',
    'Power bank': 'electronics',
    'Earphones': 'electronics',
    'ID card / Aadhaar': 'documents',
    'Tickets': 'documents',
    'Cash & cards': 'documents',
    'Toothbrush': 'toiletries',
    'Sunscreen': 'toiletries',
    'Towel': 'toiletries',
    'Medicines': 'medicine',
    'First aid kit': 'medicine',
    'Jacket': 'clothing',
    'Extra socks': 'clothing',
    'Sunglasses': 'gear',
    'Water bottle': 'gear',
    'Snacks': 'food',
  };
}
