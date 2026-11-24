import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static final DateFormat _dateFormat = DateFormat('MMM dd, yyyy');
  static final DateFormat _timeFormat = DateFormat('hh:mm a');
  static final DateFormat _dateTimeFormat = DateFormat('MMM dd, hh:mm a');
  static final NumberFormat _currencyFormat = NumberFormat.currency(symbol: '\$', decimalDigits: 2);

  static String formatDate(DateTime dateTime) => _dateFormat.format(dateTime);
  static String formatTime(DateTime dateTime) => _timeFormat.format(dateTime);
  static String formatDateTime(DateTime dateTime) => _dateTimeFormat.format(dateTime);
  static String formatCurrency(double amount) => _currencyFormat.format(amount);

  static String formatDuration(Duration duration) {
    if (duration.inMinutes < 60) {
      return '${duration.inMinutes}m';
    }
    final hours = duration.inHours;
    final mins = duration.inMinutes % 60;
    return '${hours}h ${mins}m';
  }
}
