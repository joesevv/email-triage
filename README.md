# Email Triage

Sorts the last 24 hours of your inbox into what actually needs you.

Open the app and pick one of two inboxes:

- **Connect Gmail** — read-only access to your own mail (one-time setup:
  [SETUP_GMAIL.md](SETUP_GMAIL.md)).
- **Try with sample inbox** — a fabricated 15-message inbox. No account, no
  network, no setup.

Then press the big **Email Triage** button. You get a plain-English synopsis of
the day followed by five buckets:

| Bucket | What lands there |
| --- | --- |
| **Deadlines** | A real due date the app could resolve, sorted soonest-first, with the date on the card. |
| **Teachers & Work** | Professors, bosses, HR, advisors, course platforms. |
| **Life Updates** | Weather alerts, closures, fraud alerts, deliveries, appointments. |
| **Likely Spam** | Promos, prize scams, crypto pitches, and anything Gmail already flagged. |
| **Everything Else** | No strong signal either way. Collapsed by default. |

Every card says *why* it was filed where it was.

## Running it

```
flutter run
```

Pick an Android device or emulator (the `Pixel_10a` AVD on this machine). The
sample inbox works immediately on any target the app builds for — you do not
need a Google account, an OAuth client, or a network connection to try it.

**Connect Gmail only works on Android**, and only after you have done the
one-time OAuth setup in [SETUP_GMAIL.md](SETUP_GMAIL.md). Everywhere else it
declines with a message pointing you at the sample inbox.

Tests:

```
flutter test
flutter analyze
```

## User action items

These need a human — they involve settings this project deliberately does not
touch.

1. **The Android debug build currently fails on a missing NDK.**
   `flutter build apk --debug` stops during configuration with:

   ```
   Process 'command 'C:\Users\josep\AppData\Local\Android\sdk\cmdline-tools\latest\bin\sdkmanager.bat''
   finished with non-zero exit value -1073740791 (NTSTATUS 0xC0000409)
   ```

   The Flutter Gradle plugin insists on NDK `28.2.13676358` even though this app
   has no native code of its own, and neither SDK CLI can install it here:
   `sdkmanager.bat "ndk;28.2.13676358"` answers `Package ndk not found.`, and
   its replacement, `android sdk install ndk@28.2.13676358`, answers
   `No url for ndk. Ignoring.` Installing the NDK through **Android Studio →
   SDK Manager → SDK Tools → NDK (Side by side)** is the straightforward fix.

   Until that build succeeds there is no `%USERPROFILE%\.android\debug.keystore`,
   which is why [SETUP_GMAIL.md](SETUP_GMAIL.md) cannot yet give you a real
   SHA-1 to paste into Google Cloud.

2. **Android SDK licenses.** These have never been accepted on this machine, and
   the build has not yet run far enough to complain about them. If a build
   fails asking you to accept licenses, run:

   ```
   flutter doctor --android-licenses
   ```

   It is interactive, so it has to be you.

3. **Windows Developer Mode** — only if you want the desktop build.
   `flutter build windows` needs it for symlink support:

   ```
   start ms-settings:developers
   ```

   Android is the product; the desktop build is a convenience, and Connect Gmail
   does not work there regardless.

## Privacy

- The app requests exactly one scope: `gmail.readonly`. It cannot send, delete,
  label, or modify anything.
- All triage runs on the device. The heuristics are plain Dart in
  `lib/triage/`.
- Nothing is uploaded, logged, or transmitted anywhere. The only network calls
  the app makes are Google sign-in and reading your own messages back from
  Gmail.
- Nothing is stored between runs. Close the app and the analysis is gone.

## Known limitations

- **The engine is heuristics, not AI.** Keyword vocabularies, sender-domain
  rules, and regex date parsing — no model calls, by design. It is fast,
  free, offline, and deterministic; it is also fooled by anything phrased
  unusually.
- **The date extractor takes the *soonest* plausible date it finds** anywhere in
  the message, and resolves relative dates ("this Friday", "tomorrow", "EOD")
  against the moment you press the button — not against when the mail arrived.
  A message quoting several dates may be filed under the wrong one.
- **Gmail's own SPAM label is trusted absolutely.** If Gmail called it spam, it
  goes to Likely Spam even from a sender the app would otherwise trust.
- **Weekly re-consent.** While your OAuth consent screen is in *Testing*,
  Google expires refresh tokens after 7 days. You will periodically see *"Gmail
  session expired — tap Connect Gmail to sign in again."* That is expected;
  just reconnect.
- **Sender-domain heuristics are US-academic-flavored.** `.edu` and `.gov`
  carry weight; equivalents elsewhere do not.

## Architecture

Screens never name a concrete service. `lib/services/locator.dart` holds the
only wiring:

```dart
static AuthService auth = GmailAuthService();
static EmailSource demoSource = DemoEmailSource();
static EmailSource? gmailSource;               // set on successful sign-in
static TriageAnalyzer analyzer = const RuleBasedTriageEngine();
```

`TriageAnalyzer` is a one-method interface — `analyze(List<EmailMessage>,
{DateTime? now}) → TriageReport`. The rule engine is one implementation of it.
An LLM-backed analyzer that produced the same `TriageReport` could be dropped
into `Services.analyzer` and the entire UI would keep working untouched, which
is exactly how the widget tests swap in fakes today. The same is true of
`EmailSource`: the Gmail client and the demo inbox are interchangeable behind
one method.
