import '../models/email_message.dart';
import 'email_source.dart';

/// A fabricated 15-message inbox used for the sample-inbox path and as the
/// engine's ground-truth fixture.
///
/// Everything here is invented — the people, schools, banks, shops and
/// services are all fictional, and every domain is `.example.com`-style or an
/// obviously bogus TLD. Timestamps are generated relative to [clock] so tests
/// can pin them.
class DemoEmailSource implements EmailSource {
  DemoEmailSource({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  @override
  Future<List<EmailMessage>> fetchLast24h() async => buildInbox(_clock());

  /// Newest first, spread across the 24 hours before [now].
  static List<EmailMessage> buildInbox(DateTime now) {
    EmailMessage at(
      int minutesAgo, {
      required String id,
      required String fromName,
      required String fromEmail,
      required String subject,
      required String body,
      List<String> labelIds = const ['INBOX'],
      bool isUnread = true,
    }) {
      return EmailMessage(
        id: id,
        fromName: fromName,
        fromEmail: fromEmail,
        subject: subject,
        snippet: _snippet(body),
        body: body,
        receivedAt: now.subtract(Duration(minutes: minutesAgo)),
        labelIds: labelIds,
        isUnread: isUnread,
      );
    }

    return [
      // 1 — professor; the due date appears ONLY in the body.
      at(
        60,
        id: 'demo-01',
        fromName: 'Dr. Elena Vasquez',
        fromEmail: 'e.vasquez@statecollege.edu',
        subject: 'CSC 4402 Homework 2 — a few clarifications',
        body:
            'A few of you asked about problem 3, so here is the short version: '
            'normalize to 3NF, not BCNF, and show the functional dependencies '
            'you used. Everything is due this Friday at 11:59 PM through the '
            'course portal, and there is no late window this time. Office '
            'hours run 2 to 4 PM in Coates 218 if you want me to look at your '
            'schema first.',
      ),
      // 2 — LMS notification with a quiz deadline tomorrow.
      at(
        120,
        id: 'demo-02',
        fromName: 'Canvas Notifications',
        fromEmail: 'notifications@canvas.statecollege.edu',
        subject: 'Quiz 1 for CSC 4402 is now available',
        body:
            'Quiz 1 is open in the course portal. You get one attempt and 30 '
            'minutes once you start, and the questions are drawn from the '
            'first two chapters. The quiz closes tomorrow at 5:00 PM and the '
            'portal will not accept late attempts.',
      ),
      // 3 — manager, schedule change, no due date.
      at(
        210,
        id: 'demo-03',
        fromName: 'Marcus Webb (Store Manager)',
        fromEmail: 'marcus.webb@brightsidecoffee.example.com',
        subject: 'Team meeting moved to 9 AM + weekend coverage',
        body:
            'Quick heads up: I moved our team meeting from 8 AM to 9 AM on '
            'Monday so it stops colliding with your lecture. Priya asked to '
            'swap her Saturday shift, so if you can take the morning block '
            'instead, reply here and I will update the schedule. Nothing '
            'formal needed either way.',
      ),
      // 4 — adversarial: promo-styled ALL-CAPS subject, real .edu deadline.
      at(
        300,
        id: 'demo-04',
        fromName: 'Academic Advising',
        fromEmail: 'advising@statecollege.edu',
        subject: 'LAST CHANCE TO REGISTER FOR SPRING — ACT NOW',
        body:
            'Your priority registration window is open. You must register by '
            'September 3 to keep your seat in the capstone sequence; after '
            'that, remaining seats open to the general population. If an '
            'advising hold is still on your account, reply to this message '
            'and we will clear it.',
      ),
      // 5 — weather service alert.
      at(
        360,
        id: 'demo-05',
        fromName: 'National Weather Service Alerts',
        fromEmail: 'alerts@nws-weather.example.com',
        subject: 'Flash Flood Watch for your area until 10 PM',
        body:
            'A Flash Flood Watch is in effect for your parish until 10:00 PM '
            'tonight. Two to four inches of rain are possible, with locally '
            'higher amounts near the river. Avoid low-water crossings and do '
            'not drive around barricades.',
      ),
      // 6 — campus closure notice.
      at(
        420,
        id: 'demo-06',
        fromName: 'StateCollege Campus Alerts',
        fromEmail: 'alerts@campusready.example.com',
        subject: 'Campus Alert: Middleton Hall closed for the rest of today',
        body:
            'Facilities has closed Middleton Hall after a water main break on '
            'the first floor. Classes scheduled in the building are canceled '
            'or moving online for the rest of the day, and your instructor '
            'will email specifics. Water service to the building is expected '
            'to be restored overnight.',
      ),
      // 7 — bank fraud alert.
      at(
        510,
        id: 'demo-07',
        fromName: 'North Harbor Bank Security',
        fromEmail: 'security@northharbor-bank.example.com',
        subject: 'Did you just sign in from a new device?',
        body:
            'We noticed a sign-in to your checking account from a device we do '
            'not recognize. We flagged it as suspicious activity and paused '
            'new transfers until you confirm it was you. If it was, '
            'open the app and approve the device; if it was not, call the '
            'number on the back of your card.',
      ),
      // 8 — delivery notice.
      at(
        600,
        id: 'demo-08',
        fromName: 'ParcelPath Tracking',
        fromEmail: 'notifications@parcelpath.example.com',
        subject: 'Your package is out for delivery',
        body:
            'Order PP-4471 is on the truck and should arrive today between 2 '
            'and 6 PM. No signature is required, so the driver will leave it '
            'at your door. You can follow the driver in the app if you want a '
            'tighter window.',
      ),
      // 9 — utility bill: life-update flavored, but it carries a real due date.
      at(
        720,
        id: 'demo-09',
        fromName: 'Parish Power Cooperative',
        fromEmail: 'billing@parishpowercoop.example.com',
        subject: 'Your August statement is ready',
        body:
            'Your August statement is available in your account. The balance '
            'of \$84.19 is due September 8, and autopay is currently off for '
            'this account. Usage ran about 12 percent higher than July, mostly '
            'from the heat wave.',
      ),
      // 10 — crypto giveaway scam.
      at(
        780,
        id: 'demo-10',
        fromName: 'CoinVault Rewards',
        fromEmail: 'rewards@coinvaultpro.xyz',
        subject: '🚀 DOUBLE YOUR BITCOIN IN 24 HOURS 🚀💰',
        body:
            'Our exclusive deal for verified wallets is live. Send any amount '
            'of BTC to the wallet address below and our automated matching '
            'engine returns double the amount within 24 hours. This offer is '
            'limited time only. Claim your slot now — no obligation, '
            'risk-free.',
      ),
      // 11 — retail blast, labeled by Gmail as a promotion.
      at(
        900,
        id: 'demo-11',
        fromName: 'ShopFront Deals',
        fromEmail: 'deals@shopfront.example.com',
        subject: 'FLASH SALE: 70% off everything — 48 hours only',
        body:
            'Our biggest flash sale of the season is live: 70% off everything '
            'site-wide, plus free shipping on orders over \$50. Limited time '
            'only, and the best sizes go first. Buy now and we will throw in '
            'a tote with any order over three items.',
        labelIds: const ['INBOX', 'CATEGORY_PROMOTIONS'],
      ),
      // 12 — gift-card prize scam from a throwaway TLD.
      at(
        1020,
        id: 'demo-12',
        fromName: 'Prize Central Claims',
        fromEmail: 'claims@prize-central.xyz',
        subject: 'Congratulations! You have won a \$500 gift card',
        body:
            'You were randomly selected as this week\'s winner in our shopper '
            'appreciation drawing. Claim your \$500 gift card within 24 hours '
            'by completing a short verification survey. Winners who do not '
            'respond forfeit the prize to the next entry on the list.',
      ),
      // 13 — generic marketing blast, no Gmail label to help.
      at(
        1140,
        id: 'demo-13',
        fromName: 'UrbanFit',
        fromEmail: 'marketing@urbanfit.example.com',
        subject: 'New drops just landed — free shipping this week',
        body:
            'The fall capsule is live and moving fast. Members get an '
            'exclusive deal on the layering kit, and free shipping applies to '
            'every order this week. Last chance on the cropped windbreaker in '
            'olive — we are not restocking that colorway.',
      ),
      // 14 — legitimate newsletter.
      at(
        1260,
        id: 'demo-14',
        fromName: 'Byte-Size Weekly',
        fromEmail: 'hello@bytesizeweekly.example.com',
        subject: 'Byte-Size Weekly #142: what is new in async Dart',
        body:
            'This week we walk through the new async primitives, three small '
            'packages worth a look, and a reader question about isolates that '
            'turned into a whole section. There is also a short benchmark '
            'comparing two JSON parsers on a mid-range phone. As always, '
            'replies land in a real inbox.',
        isUnread: false,
      ),
      // 15 — service notification.
      at(
        1380,
        id: 'demo-15',
        fromName: 'GitForge',
        fromEmail: 'notifications@gitforge.example.com',
        subject: '[gitforge] fable/email-triage: 3 checks passed on main',
        body:
            'All checks have passed on commit 8f21c04. The build finished in 2 '
            'minutes 41 seconds and the artifact was uploaded to the run. You '
            'are receiving this because you are watching this repository.',
        isUnread: false,
      ),
    ];
  }

  static String _snippet(String body) {
    final flat = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.length <= 120) return flat;
    return '${flat.substring(0, 117)}...';
  }
}
