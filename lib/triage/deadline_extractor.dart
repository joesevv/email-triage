/// Pulls a concrete due date out of free-form email text.
///
/// Pure regex + [DateTime] arithmetic: no packages, and no clock reads — the
/// caller supplies [reference], so every result is deterministic in tests.
///
/// The extractor is deliberately dumb about *intent*: it answers "what is the
/// soonest date this text points at?", not "is this a deadline?". The triage
/// engine layers keyword evidence and a tighter date window on top.
class DeadlineExtractor {
  const DeadlineExtractor();

  /// How far into the past a resolved date may sit and still count as
  /// plausible. The grace exists so callers can detect *past due* items and so
  /// a bare "August 26" seen on August 27 stays in the current year instead of
  /// rolling forward twelve months.
  static const Duration _pastGrace = Duration(days: 7);

  /// Anything further out than this is treated as noise (order numbers, years
  /// in prose, etc.).
  static const Duration _futureHorizon = Duration(days: 365);

  /// A time token has to sit within this many characters of a date token
  /// before it is merged into it ("Friday at 5pm" yes, a stray "6 PM" three
  /// sentences later no).
  static const int _timeProximity = 45;

  /// Time of day used when a date carries no time of its own.
  static const int _defaultHour = 23;
  static const int _defaultMinute = 59;

  static final RegExp _isoDate = RegExp(r'\b(\d{4})-(\d{1,2})-(\d{1,2})\b');
  static final RegExp _numericDate = RegExp(
    r'\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b',
  );
  static final RegExp _monthNameDate = RegExp(
    r'\b(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+'
    r'(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?\b',
  );
  static final RegExp _weekdayDate = RegExp(
    r'(?:\b(this|next|by|on|coming|before)\s+)?'
    r'\b(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b',
  );
  static final RegExp _todayWord = RegExp(r'\b(?:today|tonight)\b');
  static final RegExp _tomorrowWord = RegExp(r'\btomorrow\b');

  static final RegExp _clockTime = RegExp(
    r'\b(\d{1,2})(?::(\d{2}))?\s*([ap])\.?\s?m\.?(?![a-z])',
  );
  static final RegExp _militaryTime = RegExp(
    r'\b(?:at|by)\s+(\d{1,2}):(\d{2})(?!\s*[ap]\.?\s?m)',
  );
  static final RegExp _namedTime = RegExp(
    r'\b(noon|midnight|eod|end of (?:the )?day|tonight)\b',
  );

  static const List<String> _monthKeys = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];

  /// Returns the soonest plausible due date mentioned in [text], or null when
  /// nothing resolves. Dates without a time of day land at 11:59 PM.
  DateTime? extract(String text, {required DateTime reference}) {
    final lower = text.toLowerCase();
    final times = _findTimes(lower);
    final hits = <_DateHit>[
      ..._isoHits(lower),
      ..._numericHits(lower, reference),
      ..._monthNameHits(lower, reference),
      ..._weekdayHits(lower, reference),
      ..._relativeDayHits(lower, reference),
    ];

    // A bare time with no date anywhere ("submit by EOD", "due by midnight")
    // anchors to the reference day.
    if (hits.isEmpty) {
      for (final time in times) {
        hits.add(
          _DateHit(
            _atTime(reference, 0, time.hour, time.minute),
            time.start,
            time.end,
          ),
        );
      }
    }
    if (hits.isEmpty) return null;

    final earliest = reference.subtract(_pastGrace);
    final latest = reference.add(_futureHorizon);
    DateTime? best;
    for (final hit in hits) {
      final resolved = _mergeTime(hit, times);
      if (resolved.isBefore(earliest) || resolved.isAfter(latest)) continue;
      if (best == null || resolved.isBefore(best)) best = resolved;
    }
    return best;
  }

  Iterable<_DateHit> _isoHits(String lower) sync* {
    for (final m in _isoDate.allMatches(lower)) {
      final date = _buildDate(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
      if (date != null) yield _DateHit(date, m.start, m.end);
    }
  }

  Iterable<_DateHit> _numericHits(String lower, DateTime reference) sync* {
    for (final m in _numericDate.allMatches(lower)) {
      final month = int.parse(m.group(1)!);
      final day = int.parse(m.group(2)!);
      final rawYear = m.group(3);
      DateTime? date;
      if (rawYear == null) {
        date = _nextOccurrence(month, day, reference);
      } else {
        final parsed = int.parse(rawYear);
        date = _buildDate(parsed < 100 ? 2000 + parsed : parsed, month, day);
      }
      if (date != null) yield _DateHit(date, m.start, m.end);
    }
  }

  Iterable<_DateHit> _monthNameHits(String lower, DateTime reference) sync* {
    for (final m in _monthNameDate.allMatches(lower)) {
      final month = _monthKeys.indexOf(m.group(1)!) + 1;
      final day = int.parse(m.group(2)!);
      final rawYear = m.group(3);
      final date = rawYear == null
          ? _nextOccurrence(month, day, reference)
          : _buildDate(int.parse(rawYear), month, day);
      if (date != null) yield _DateHit(date, m.start, m.end);
    }
  }

  Iterable<_DateHit> _weekdayHits(String lower, DateTime reference) sync* {
    for (final m in _weekdayDate.allMatches(lower)) {
      final target = _weekdayNumber(m.group(2)!);
      final isNext = m.group(1) == 'next';
      yield _DateHit(
        _resolveWeekday(target, isNext, reference),
        m.start,
        m.end,
      );
    }
  }

  Iterable<_DateHit> _relativeDayHits(String lower, DateTime reference) sync* {
    for (final m in _todayWord.allMatches(lower)) {
      yield _DateHit(_atTime(reference, 0), m.start, m.end);
    }
    for (final m in _tomorrowWord.allMatches(lower)) {
      yield _DateHit(_atTime(reference, 1), m.start, m.end);
    }
  }

  List<_TimeHit> _findTimes(String lower) {
    final hits = <_TimeHit>[];
    for (final m in _clockTime.allMatches(lower)) {
      var hour = int.parse(m.group(1)!);
      final minute = int.parse(m.group(2) ?? '0');
      final isPm = m.group(3) == 'p';
      if (hour > 12 || minute > 59) continue;
      if (hour == 12) hour = 0;
      if (isPm) hour += 12;
      hits.add(_TimeHit(hour, minute, m.start, m.end));
    }
    for (final m in _militaryTime.allMatches(lower)) {
      final hour = int.parse(m.group(1)!);
      final minute = int.parse(m.group(2)!);
      if (hour > 23 || minute > 59) continue;
      hits.add(_TimeHit(hour, minute, m.start, m.end));
    }
    for (final m in _namedTime.allMatches(lower)) {
      final word = m.group(1)!;
      final hour = switch (word) {
        'noon' => 12,
        'midnight' => 23,
        'tonight' => 21,
        _ => 17, // eod / end of day / end of the day
      };
      final minute = word == 'midnight' ? 59 : 0;
      hits.add(_TimeHit(hour, minute, m.start, m.end));
    }
    hits.sort((a, b) => a.start.compareTo(b.start));
    return hits;
  }

  /// Applies the nearest time token to [hit], if one is close enough.
  DateTime _mergeTime(_DateHit hit, List<_TimeHit> times) {
    _TimeHit? nearest;
    var bestDistance = _timeProximity + 1;
    for (final time in times) {
      final distance = _gap(hit, time);
      if (distance > _timeProximity) continue;
      if (distance < bestDistance) {
        bestDistance = distance;
        nearest = time;
      }
    }
    if (nearest == null) return hit.date;
    return DateTime(
      hit.date.year,
      hit.date.month,
      hit.date.day,
      nearest.hour,
      nearest.minute,
    );
  }

  /// Characters between a date token and a time token. Overlapping tokens
  /// ("tonight" is both the day and the time) count as touching.
  int _gap(_DateHit hit, _TimeHit time) {
    if (time.start >= hit.end) return time.start - hit.end;
    if (hit.start >= time.end) return hit.start - time.end;
    return 0;
  }

  /// Month/day with no year: keep the reference year unless that is already
  /// well in the past, in which case the writer meant next year.
  DateTime? _nextOccurrence(int month, int day, DateTime reference) {
    final thisYear = _buildDate(reference.year, month, day);
    if (thisYear != null &&
        !thisYear.isBefore(reference.subtract(_pastGrace))) {
      return thisYear;
    }
    return _buildDate(reference.year + 1, month, day) ?? thisYear;
  }

  /// "this Friday"/"by Friday" = the next Friday on or after the reference day.
  /// "next Friday" = the Friday of the following calendar week.
  DateTime _resolveWeekday(int target, bool isNext, DateTime reference) {
    if (isNext) {
      final daysToNextWeekStart = 8 - reference.weekday; // Monday of next week
      return _atTime(reference, daysToNextWeekStart + target - 1);
    }
    return _atTime(reference, (target - reference.weekday + 7) % 7);
  }

  DateTime? _buildDate(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final date = DateTime(year, month, day, _defaultHour, _defaultMinute);
    if (date.month != month || date.day != day) return null;
    return date;
  }

  /// Day arithmetic via the constructor (not [Duration]) so daylight-saving
  /// transitions cannot shift the calendar day.
  DateTime _atTime(
    DateTime reference,
    int dayOffset, [
    int hour = _defaultHour,
    int minute = _defaultMinute,
  ]) {
    return DateTime(
      reference.year,
      reference.month,
      reference.day + dayOffset,
      hour,
      minute,
    );
  }

  int _weekdayNumber(String name) {
    return const {
      'monday': DateTime.monday,
      'tuesday': DateTime.tuesday,
      'wednesday': DateTime.wednesday,
      'thursday': DateTime.thursday,
      'friday': DateTime.friday,
      'saturday': DateTime.saturday,
      'sunday': DateTime.sunday,
    }[name]!;
  }
}

class _DateHit {
  const _DateHit(this.date, this.start, this.end);

  final DateTime date;
  final int start;
  final int end;
}

class _TimeHit {
  const _TimeHit(this.hour, this.minute, this.start, this.end);

  final int hour;
  final int minute;
  final int start;
  final int end;
}
