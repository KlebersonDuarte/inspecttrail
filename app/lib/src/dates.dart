const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String weekday(DateTime date) => _weekdays[date.weekday - 1];

String fullDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// The year only appears when it is not the current one.
String shortDate(DateTime today, DateTime date) => date.year == today.year
    ? '${date.day} ${_months[date.month - 1]}'
    : fullDate(date);

String clockTime(DateTime today, DateTime moment) {
  final time =
      '${moment.hour.toString().padLeft(2, '0')}:'
      '${moment.minute.toString().padLeft(2, '0')}';
  return daysBetween(moment, today) == 0
      ? 'today at $time'
      : '${shortDate(today, moment)} at $time';
}

String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Whole calendar days, also across daylight saving changes.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

String dueText(DateTime today, DateTime dueOn) =>
    switch (daysBetween(today, dueOn)) {
      -1 => '1 day overdue',
      < 0 && final days => '${-days} days overdue',
      0 => 'Due today',
      1 => 'Due tomorrow',
      _ => 'Due ${weekday(dueOn)}, ${shortDate(today, dueOn)}',
    };
