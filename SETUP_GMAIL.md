# Connecting Email Triage to your Gmail

You only have to do this once. Until it is done, **Connect Gmail** shows:

> Gmail OAuth isn't configured yet — follow SETUP_GMAIL.md, then paste your Web
> client ID into lib/config/oauth_config.dart.

The sample inbox works the whole time and needs none of this.

The app only ever asks for `gmail.readonly`. It cannot send, delete, or
change anything in your mailbox.

---

## 1. Create a Google Cloud project

1. Go to <https://console.cloud.google.com/>.
2. Sign in with the Google account whose mail you want to triage.
3. Click the project dropdown in the top bar → **New Project**.
4. Name it `Email Triage` → **Create**.
5. Make sure the project dropdown now shows **Email Triage** before continuing.

## 2. Enable the Gmail API

1. **APIs & Services** → **Library**.
2. Search for `Gmail API`.
3. Open it → **Enable**.

## 3. Configure the OAuth consent screen

1. **APIs & Services** → **OAuth consent screen**.
2. User type: **External** → **Create**.
3. Fill in the required fields:
   - App name: `Email Triage`
   - User support email: your own address
   - Developer contact email: your own address
4. **Save and Continue**.
5. On the **Scopes** step → **Add or Remove Scopes** → paste
   `https://www.googleapis.com/auth/gmail.readonly` into the filter, tick it,
   then **Update** → **Save and Continue**.
6. On the **Test users** step → **Add Users** → add your own Google address →
   **Save and Continue**.
7. Leave publishing status on **Testing**. (See the troubleshooting table for
   what that costs you.)

## 4. Create the Android OAuth client

**APIs & Services** → **Credentials** → **Create Credentials** →
**OAuth client ID** → Application type **Android**.

- Name: `Email Triage Android`
- Package name: `com.josephseverino.email_triage_app`
- SHA-1 certificate fingerprint: the fingerprint of your debug keystore.

### Getting the SHA-1

> **Not yet available in this repo.** The debug keystore
> (`%USERPROFILE%\.android\debug.keystore`) is created by Android's build
> tooling the *first time an Android build succeeds*. At the time this document
> was written, `flutter build apk --debug` was failing before it got that far
> (see the NDK note in [README.md](README.md#user-action-items)), so no
> keystore exists yet and there is no real fingerprint to paste in here.

Once an Android build has succeeded once, run this in PowerShell and copy the
line that starts with `SHA1:`:

```powershell
& 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe' -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
```

The output contains a block like:

```
Certificate fingerprints:
         SHA1: AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD
         SHA256: ...
```

Paste that `SHA1:` value (colons included) into the Google Cloud form, then
click **Create**. You do not need to copy the Android client ID anywhere — the
app never references it directly; Google matches it by package name + SHA-1.

## 5. Create the Web OAuth client and paste it into the app

`google_sign_in` v7 on Android needs a **Web** client ID as its
`serverClientId`, in addition to the Android client from step 4. Both are
required; neither replaces the other.

1. **Credentials** → **Create Credentials** → **OAuth client ID**.
2. Application type: **Web application**.
3. Name: `Email Triage Web client`.
4. Leave **Authorized JavaScript origins** and **Authorized redirect URIs**
   empty — the app does not use them.
5. **Create**, then copy the **Client ID** (it ends in
   `.apps.googleusercontent.com`).
6. Open `lib/config/oauth_config.dart` and paste it in:

```dart
const String? kServerClientId =
    '1234567890-abc123def456.apps.googleusercontent.com';
```

## 6. Run it

1. Start an Android device or emulator (the `Pixel_10a` AVD on this machine
   works).
2. `flutter run`
3. Tap **Connect Gmail**, pick your account, and approve the read-only
   request.
4. Tap **Email Triage**.

---

## Troubleshooting

| What you see | What it means | Fix |
| --- | --- | --- |
| `ApiException: 10` / `DEVELOPER_ERROR` | Google could not match your app to the Android OAuth client. | The package name must be exactly `com.josephseverino.email_triage_app` and the SHA-1 must be the fingerprint of the keystore that actually signed the build. Every new keystore needs its own SHA-1 added — a release keystore, or a rebuilt debug keystore, will not work under the debug one's fingerprint. Add a second Android client rather than editing the first. |
| `serverClientId must be provided` | Step 5 was skipped, or the value was pasted somewhere other than `kServerClientId`. | Create the **Web** client and paste its ID into `lib/config/oauth_config.dart`. |
| `Gmail OAuth isn't configured yet …` | `kServerClientId` is still `null`. | Same as above — step 5. |
| `Sign-in was canceled.` | The account picker or consent sheet was dismissed. | Tap **Connect Gmail** again and finish the flow. |
| `Gmail session expired — tap Connect Gmail to sign in again.` | The OAuth refresh token expired. While the consent screen is in **Testing**, Google expires refresh tokens after **7 days**. | Tap **Connect Gmail** and reconnect. To stop it recurring, set the consent screen's publishing status to **In production** (which for a `gmail.readonly` app means going through Google's verification review). |
| `Gmail sign-in works in the Android app.` | You ran the app on Windows/desktop. | Use an Android device or emulator; use the sample inbox on desktop. |
| `Gmail refused the request …` | The Gmail API is not enabled on the project, or the read-only scope was not granted. | Redo steps 2 and 3. |
