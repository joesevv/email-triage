import '../models/email_message.dart';
import '../models/triage_report.dart';
import '../services/triage_analyzer.dart';
import 'deadline_extractor.dart';
import 'synopsis_builder.dart';

/// Deterministic, offline triage. No network, no model calls, no clock reads
/// when `now` is supplied — the same inbox always produces the same report.
///
/// Every email walks the gates in this order and the first confident match
/// wins, because the order is where the priority disputes are settled:
///
/// 1. spam (but a trusted sender vetoes the heuristic score),
/// 2. deadline (a resolvable due date *plus* deadline wording),
/// 3. important person (teacher / boss / institution) — unless a bare .edu or
///    .gov domain is the only evidence and the message reads like a life
///    update, in which case it defers to gate 4,
/// 4. life update (weather, closures, fraud alerts, deliveries),
/// 5. other.
class RuleBasedTriageEngine implements TriageAnalyzer {
  const RuleBasedTriageEngine({
    this.extractor = const DeadlineExtractor(),
    this.synopsisBuilder = const SynopsisBuilder(),
  });

  final DeadlineExtractor extractor;
  final SynopsisBuilder synopsisBuilder;

  // --- tunables -------------------------------------------------------------

  /// A resolved due date only counts when it lands inside this window around
  /// the email's own timestamp.
  static const Duration _deadlineLookBack = Duration(hours: 24);
  static const Duration _deadlineLookAhead = Duration(days: 30);

  /// Spam score at or above this files the message as spam.
  static const double _spamThreshold = 0.6;

  @override
  Future<TriageReport> analyze(
    List<EmailMessage> emails, {
    DateTime? now,
  }) async {
    final generatedAt = now ?? DateTime.now();

    final deadlines = <TriagedEmail>[];
    final importantPeople = <TriagedEmail>[];
    final lifeUpdates = <TriagedEmail>[];
    final likelySpam = <TriagedEmail>[];
    final other = <TriagedEmail>[];

    for (final email in emails) {
      final triaged = _classify(email, generatedAt);
      switch (triaged.category) {
        case TriageCategory.deadline:
          deadlines.add(triaged);
        case TriageCategory.importantPerson:
          importantPeople.add(triaged);
        case TriageCategory.lifeUpdate:
          lifeUpdates.add(triaged);
        case TriageCategory.likelySpam:
          likelySpam.add(triaged);
        case TriageCategory.other:
          other.add(triaged);
      }
    }

    // Deadlines soonest-first; everything else newest-first.
    deadlines.sort((a, b) {
      final byDue = a.deadline!.compareTo(b.deadline!);
      if (byDue != 0) return byDue;
      return b.email.receivedAt.compareTo(a.email.receivedAt);
    });
    for (final bucket in [importantPeople, lifeUpdates, likelySpam, other]) {
      bucket.sort((a, b) => b.email.receivedAt.compareTo(a.email.receivedAt));
    }

    return TriageReport(
      generatedAt: generatedAt,
      totalEmails: emails.length,
      synopsis: synopsisBuilder.build(
        totalEmails: emails.length,
        deadlines: deadlines,
        importantPeople: importantPeople,
        lifeUpdates: lifeUpdates,
        likelySpam: likelySpam,
        other: other,
        now: generatedAt,
      ),
      deadlines: deadlines,
      importantPeople: importantPeople,
      lifeUpdates: lifeUpdates,
      likelySpam: likelySpam,
      other: other,
    );
  }

  TriagedEmail _classify(EmailMessage email, DateTime now) {
    final subject = email.subject.toLowerCase();
    final text = '${email.subject}\n${email.body}'.toLowerCase();
    final sender = '${email.fromName} ${email.fromEmail}'.toLowerCase();
    final domain = _domainOf(email.fromEmail);
    final trust = _trustEvidence(sender, domain);

    // 1. SPAM ---------------------------------------------------------------
    if (email.labelIds.contains('SPAM')) {
      return TriagedEmail(
        email: email,
        category: TriageCategory.likelySpam,
        confidence: 0.99,
        reason: 'Gmail marked this spam',
      );
    }
    if (trust.isEmpty) {
      final spam = _scoreSpam(email, subject, text, domain);
      if (spam.score >= _spamThreshold) {
        return TriagedEmail(
          email: email,
          category: TriageCategory.likelySpam,
          confidence: _round(spam.score.clamp(_spamThreshold, 0.95)),
          reason: _joinEvidence(spam.evidence),
        );
      }
    }

    // 2. DEADLINE -----------------------------------------------------------
    final keyword =
        _firstMatch(_deadlineKeywords, text) ??
        _byDatePattern.firstMatch(text)?.group(0)?.trim();
    if (keyword != null) {
      final due = extractor.extract(text, reference: now);
      if (due != null && _withinDeadlineWindow(due, email.receivedAt)) {
        var confidence = 0.4 + 0.3; // keyword + a date that actually resolved
        if (trust.isNotEmpty) confidence += 0.2;
        final overdue = due.isBefore(now);
        final reason =
            'Deadline language ("$keyword") with a due date of '
            '${SynopsisBuilder.formatDueDate(due)}'
            '${overdue ? ' (past due)' : ''}';
        return TriagedEmail(
          email: email,
          category: TriageCategory.deadline,
          confidence: _round(confidence.clamp(0.0, 0.95)),
          reason: reason,
          deadline: due,
        );
      }
    }

    // 3. IMPORTANT PERSON ---------------------------------------------------
    final personEvidence = _importantPersonEvidence(
      sender,
      subject,
      domain,
      trust,
    );
    if (personEvidence.isNotEmpty) {
      // A .edu/.gov address is an institution, not a person. Flood warnings and
      // campus closings come from exactly those domains, so when the domain is
      // the *only* thing pointing at a person, a life-update signal wins.
      if (_domainIsOnlyPersonEvidence(sender, subject, domain)) {
        final institutional = _lifeUpdateSignal(sender, text);
        if (institutional != null) {
          return TriagedEmail(
            email: email,
            category: TriageCategory.lifeUpdate,
            confidence: institutional.confidence,
            reason:
                '${institutional.reason} from '
                '${domain.endsWith('.edu') ? 'an .edu' : 'a .gov'} address',
          );
        }
      }
      final confidence = 0.5 + 0.15 * personEvidence.length;
      return TriagedEmail(
        email: email,
        category: TriageCategory.importantPerson,
        confidence: _round(confidence.clamp(0.0, 0.9)),
        reason: _joinEvidence(personEvidence),
      );
    }

    // 4. LIFE UPDATE --------------------------------------------------------
    final life = _lifeUpdateSignal(sender, text);
    if (life != null) {
      return TriagedEmail(
        email: email,
        category: TriageCategory.lifeUpdate,
        confidence: life.confidence,
        reason: life.reason,
      );
    }

    // 5. OTHER --------------------------------------------------------------
    return TriagedEmail(
      email: email,
      category: TriageCategory.other,
      confidence: 0.4,
      reason: 'No strong triage signals',
    );
  }

  bool _withinDeadlineWindow(DateTime due, DateTime receivedAt) {
    return !due.isBefore(receivedAt.subtract(_deadlineLookBack)) &&
        !due.isAfter(receivedAt.add(_deadlineLookAhead));
  }

  // --- trusted senders ------------------------------------------------------

  /// Evidence that this sender is a real human/institution the user deals
  /// with. Any hit vetoes the spam heuristic (a professor is allowed to write
  /// "LAST CHANCE to submit your homework") and adds +0.2 to deadline
  /// confidence. The Gmail SPAM label is *not* vetoed.
  List<String> _trustEvidence(String sender, String domain) {
    final evidence = <String>[];
    if (domain.endsWith('.edu')) evidence.add('From a .edu address');
    if (domain.endsWith('.gov')) evidence.add('From a .gov address');
    final title = _firstMatch(_academicTitles, sender);
    if (title != null) evidence.add('Sender is titled "$title"');
    final boss = _firstMatch(_workTitles, sender);
    if (boss != null) evidence.add('Sender looks like work ("$boss")');
    return evidence;
  }

  // --- spam -----------------------------------------------------------------

  _SpamScore _scoreSpam(
    EmailMessage email,
    String subject,
    String text,
    String domain,
  ) {
    var score = 0.0;
    final evidence = <String>[];

    final phrases = _matches(_promoPhrases, text).take(2).toList();
    if (phrases.isNotEmpty) {
      score += 0.25 * phrases.length; // capped at two phrases = 0.5
      evidence.add('Promotional language (${_quoteAll(phrases)})');
    }
    final prize = _firstMatch(_prizePhrases, text);
    if (prize != null) {
      score += 0.35;
      evidence.add('Prize/lottery pitch ("$prize")');
    }
    final crypto = _firstMatch(_cryptoPhrases, text);
    if (crypto != null) {
      score += 0.3;
      evidence.add('Crypto pitch ("$crypto")');
    }
    if (_isShouting(email.subject)) {
      score += 0.2;
      evidence.add('Subject is mostly capital letters');
    }
    if (_currencyCount(text) >= 2 || _emojiCount(email.subject) >= 3) {
      score += 0.2;
      evidence.add('Currency symbols and emoji in the pitch');
    }
    final tld = _suspiciousTlds.firstWhere(domain.endsWith, orElse: () => '');
    if (tld.isNotEmpty) {
      score += 0.35;
      evidence.add('Sender domain ends in $tld');
    }
    final blast = _firstMatch(_blastMailboxes, email.fromEmail.toLowerCase());
    if (blast != null && phrases.isNotEmpty) {
      score += 0.25;
      evidence.add('Marketing-blast sender ($blast)');
    }
    if (email.labelIds.contains('CATEGORY_PROMOTIONS')) {
      score += 0.3;
      evidence.add('Gmail filed it under Promotions');
    }
    return _SpamScore(score, evidence);
  }

  bool _isShouting(String subject) {
    final letters = subject.replaceAll(RegExp('[^A-Za-z]'), '');
    if (letters.length < 8) return false;
    final upper = letters.replaceAll(RegExp('[^A-Z]'), '').length;
    return upper / letters.length > 0.6;
  }

  int _currencyCount(String text) => RegExp(r'[$€£¥₿]').allMatches(text).length;

  int _emojiCount(String text) {
    var count = 0;
    for (final rune in text.runes) {
      final isPictograph =
          (rune >= 0x1F000 && rune <= 0x1FAFF) ||
          (rune >= 0x2600 && rune <= 0x27BF) ||
          (rune >= 0x2B00 && rune <= 0x2BFF);
      if (isPictograph) count++;
    }
    return count;
  }

  // --- important person -----------------------------------------------------

  List<String> _importantPersonEvidence(
    String sender,
    String subject,
    String domain,
    List<String> trust,
  ) {
    final evidence = <String>[...trust];
    final lms = _firstMatch(_lmsSenders, sender);
    if (lms != null) evidence.add('From your course platform ($lms)');
    final topic = _firstMatch(_importantSubjects, subject);
    if (topic != null) evidence.add('subject mentions "$topic"');
    return evidence;
  }

  /// True when the sender's .edu/.gov domain is the *only* important-person
  /// evidence: no academic or work title, no course platform, and nothing
  /// person-ish in the subject.
  bool _domainIsOnlyPersonEvidence(
    String sender,
    String subject,
    String domain,
  ) {
    if (!domain.endsWith('.edu') && !domain.endsWith('.gov')) return false;
    return _firstMatch(_academicTitles, sender) == null &&
        _firstMatch(_workTitles, sender) == null &&
        _firstMatch(_lmsSenders, sender) == null &&
        _firstMatch(_importantSubjects, subject) == null;
  }

  // --- life update ----------------------------------------------------------

  _LifeSignal? _lifeUpdateSignal(String sender, String text) {
    final fraud = _firstMatch(_fraudPhrases, text);
    if (fraud != null) {
      return _LifeSignal(
        0.9,
        'Account security notice ("$fraud") — check this one yourself',
      );
    }
    final weather = _firstMatch(_weatherPhrases, text);
    final weatherSender = _firstMatch(_weatherSenders, sender);
    if (weather != null && (weatherSender != null || _weatherIsSevere(text))) {
      return _LifeSignal(0.75, 'Weather advisory ("$weather")');
    }
    final closure = _firstMatch(_closurePhrases, text);
    if (closure != null) {
      return _LifeSignal(0.7, 'Closure or disruption notice ("$closure")');
    }
    final civic = _firstMatch(_civicPhrases, text);
    if (civic != null) {
      return _LifeSignal(0.65, 'Account or appointment notice ("$civic")');
    }
    final delivery = _firstMatch(_deliveryPhrases, text);
    if (delivery != null) {
      return _LifeSignal(0.6, 'Delivery update ("$delivery")');
    }
    if (weather != null) {
      return _LifeSignal(0.6, 'Weather mention ("$weather")');
    }
    return null;
  }

  bool _weatherIsSevere(String text) =>
      _firstMatch(_severeWeatherPhrases, text) != null;

  // --- helpers --------------------------------------------------------------

  String _domainOf(String address) {
    final at = address.lastIndexOf('@');
    return (at < 0 ? address : address.substring(at + 1)).toLowerCase().trim();
  }

  String? _firstMatch(List<String> needles, String haystack) {
    for (final needle in needles) {
      if (_containsPhrase(haystack, needle)) return needle;
    }
    return null;
  }

  List<String> _matches(List<String> needles, String haystack) => [
    for (final needle in needles)
      if (_containsPhrase(haystack, needle)) needle,
  ];

  /// Whole-word containment, so "closes" never fires on "closed" and "ta-"
  /// never fires in the middle of a word.
  bool _containsPhrase(String haystack, String needle) {
    final escaped = RegExp.escape(needle);
    final head = RegExp(r'^\w').hasMatch(needle) ? r'\b' : '';
    final tail = RegExp(r'\w$').hasMatch(needle) ? r'\b' : '';
    return RegExp('$head$escaped$tail').hasMatch(haystack);
  }

  String _quoteAll(List<String> items) => items.map((i) => '"$i"').join(', ');

  String _joinEvidence(List<String> evidence) => evidence.isEmpty
      ? 'No strong triage signals'
      : evidence.take(3).join('; ');

  /// Keeps confidences off floating-point dust like 0.7000000000000001.
  double _round(num value) => (value * 100).round() / 100;

  // --- vocabularies ---------------------------------------------------------

  static const List<String> _deadlineKeywords = [
    'payment due',
    'rsvp by',
    'register by',
    'renew by',
    'deadline',
    'due',
    'submit',
    'turn in',
    'expires',
    'expiring',
    'closes',
    'closing',
    'last day',
    'assignment',
    'homework',
    'quiz',
    'exam on',
  ];

  /// "by <a date or a time>" — the wording that turns a bare date into a due
  /// date. Checked separately because it is a pattern, not a phrase.
  static final RegExp _byDatePattern = RegExp(
    r'\bby\s+(?:\d{1,2}[:/]|\d{1,2}\s*[ap]\.?\s?m|next\s|this\s|'
    r'monday|tuesday|wednesday|thursday|friday|saturday|sunday|'
    r'jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec|'
    r'today|tonight|tomorrow|midnight|noon|eod|end of)',
  );

  static const List<String> _academicTitles = [
    'prof',
    'professor',
    'dr.',
    'instructor',
    'ta-',
    'teaching assistant',
    'dean',
    'advisor',
    'principal',
  ];

  static const List<String> _workTitles = [
    'boss',
    'manager',
    'supervisor',
    'hr@',
    'ceo@',
    'direct report',
  ];

  static const List<String> _lmsSenders = [
    'canvas',
    'gradescope',
    'moodle',
    'blackboard',
    'brightspace',
  ];

  static const List<String> _importantSubjects = [
    'grade',
    'grades',
    'feedback',
    'meeting',
    '1:1',
    'review',
    'recommendation letter',
    'office hours',
  ];

  static const List<String> _promoPhrases = [
    'limited time',
    'act now',
    '% off',
    'free shipping',
    'exclusive deal',
    'last chance',
    'buy now',
    'flash sale',
    'gift card',
    'no obligation',
    'risk-free',
    'claim your',
    'unsubscribe to stop',
  ];

  static const List<String> _prizePhrases = [
    "you've won",
    'you have won',
    'you won',
    'winner',
    'grand prize',
    'lottery',
    'sweepstakes',
    'randomly selected',
  ];

  static const List<String> _cryptoPhrases = [
    'bitcoin',
    'crypto',
    'ethereum',
    'airdrop',
    'double your',
    'giveaway',
    'wallet address',
  ];

  static const List<String> _suspiciousTlds = [
    '.xyz',
    '.top',
    '.click',
    '.loan',
  ];

  static const List<String> _blastMailboxes = [
    'deals@',
    'promo@',
    'marketing@',
    'newsletter@',
    'offers@',
  ];

  static const List<String> _weatherPhrases = [
    'storm',
    'hurricane',
    'tornado',
    'flood',
    'winter weather',
    'advisory',
    'forecast',
    'watch',
    'warning',
  ];

  /// Weather words that are alarming enough to stand on their own, without a
  /// weather-service sender ("watch"/"warning"/"advisory" are too generic).
  static const List<String> _severeWeatherPhrases = [
    'storm',
    'hurricane',
    'tornado',
    'flood',
    'winter weather',
  ];

  static const List<String> _weatherSenders = ['noaa', 'nws', 'weather'];

  static const List<String> _closurePhrases = [
    'closed',
    'closure',
    'canceled',
    'cancelled',
    'delayed',
    'delay',
    'outage',
    'power restored',
    'boil water',
  ];

  static const List<String> _fraudPhrases = [
    'fraud alert',
    'suspicious activity',
    'suspicious sign-in',
    'unusual sign-in',
    'unrecognized device',
    'unauthorized',
  ];

  static const List<String> _civicPhrases = [
    'statement ready',
    'statement is ready',
    'payment received',
    'appointment reminder',
    'prescription ready',
    'jury duty',
  ];

  static const List<String> _deliveryPhrases = [
    'out for delivery',
    'delivered',
    'shipped',
    'on the truck',
  ];
}

class _SpamScore {
  const _SpamScore(this.score, this.evidence);

  final double score;
  final List<String> evidence;
}

class _LifeSignal {
  const _LifeSignal(this.confidence, this.reason);

  final double confidence;
  final String reason;
}
