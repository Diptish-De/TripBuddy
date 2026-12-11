import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Money typed into a box: digits with up to two decimals.
class AmountInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;
    return RegExp(r'^\d{0,8}(\.\d{0,2})?$').hasMatch(text) ? newValue : oldValue;
  }
}

/// The amount in a money box, 0 when it is empty.
double parseAmount(String text) => double.tryParse(text.trim()) ?? 0;

/// An amount as it should sit in a money box: "1250" or "1250.5".
String amountText(double amount) {
  final fixed = amount.toStringAsFixed(2);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

class AppFormatters {
  AppFormatters._();

  static final _wholeFormat = NumberFormat('#,##,##0', 'en_IN');
  static final _decimalFormat = NumberFormat('#,##,##0.00', 'en_IN');

  // ── Currency ──
  static String currency(double amount, {String symbol = '₹'}) {
    final abs = amount.abs();
    final rounded = (abs * 100).round() / 100;
    final isWhole = rounded == rounded.truncateToDouble();
    final body = isWhole ? _wholeFormat.format(rounded) : _decimalFormat.format(rounded);
    return '${amount < 0 ? '-' : ''}$symbol$body';
  }

  static String currencyCompact(double amount, {String symbol = '₹'}) {
    if (amount.abs() >= 100000) {
      return '$symbol${(amount / 100000).toStringAsFixed(1)}L';
    } else if (amount.abs() >= 10000) {
      return '$symbol${(amount / 1000).toStringAsFixed(1)}K';
    }
    return currency(amount, symbol: symbol);
  }

  // ── Date ──
  static String dateShort(DateTime date) => DateFormat('d MMM').format(date);
  static String dateFull(DateTime date) => DateFormat('d MMMM yyyy').format(date);
  static String dateWithDay(DateTime date) => DateFormat('EEE, d MMM').format(date);
  static String dateWithDayYear(DateTime date) => DateFormat('EEE, d MMM yyyy').format(date);

  /// yyyy-MM-dd for Postgres `date` columns.
  static String dbDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  static String dateRange(DateTime start, DateTime end) {
    if (start.year == end.year && start.month == end.month) {
      if (start.day == end.day) return DateFormat('d MMM yyyy').format(start);
      return '${start.day}–${DateFormat('d MMM yyyy').format(end)}';
    } else if (start.year == end.year) {
      return '${DateFormat('d MMM').format(start)} – ${DateFormat('d MMM yyyy').format(end)}';
    }
    return '${DateFormat('d MMM yyyy').format(start)} – ${DateFormat('d MMM yyyy').format(end)}';
  }

  /// "Today", "Yesterday", or "Mon, 12 Dec".
  static String relativeDay(DateTime date) {
    final today = dateOnly(DateTime.now());
    final d = dateOnly(date);
    final diff = d.difference(today).inDays;
    if (diff == 0) return 'Today';
    if (diff == -1) return 'Yesterday';
    if (diff == 1) return 'Tomorrow';
    if (d.year == today.year) return dateWithDay(d);
    return dateWithDayYear(d);
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  // ── Time ──
  static String time(DateTime dateTime) => DateFormat('h:mm a').format(dateTime);

  static String timeFromTimeOfDay(int hour, int minute) =>
      DateFormat('h:mm a').format(DateTime(2024, 1, 1, hour, minute));

  // ── Relative Time ──
  static String timeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return dateShort(dateTime);
  }

  // ── Trip Duration ──
  static String tripDuration(DateTime start, DateTime end) {
    final days = dateOnly(end).difference(dateOnly(start)).inDays + 1;
    final nights = days - 1;
    if (nights <= 0) return '1 day';
    return '$days days · $nights ${nights == 1 ? 'night' : 'nights'}';
  }

  // ── Initials ──
  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return parts[0][0].toUpperCase();
  }

  static String firstName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Someone';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  static String plural(int count, String singular, [String? pluralForm]) =>
      '$count ${count == 1 ? singular : (pluralForm ?? '${singular}s')}';
}
