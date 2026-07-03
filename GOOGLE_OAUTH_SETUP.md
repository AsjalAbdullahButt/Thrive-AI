# Google Sign-In setup (no Firebase)

Thrive AI uses **Google Identity Services** directly via the `google_sign_in`
Flutter plugin + server-side ID-token verification (`google-auth`). There is **no
Firebase**. Follow these one-time steps in the [Google Cloud Console](https://console.cloud.google.com/).

You will produce **one value the app + backend share**: the **Web client ID**
(`GOOGLE_WEB_CLIENT_ID`). The app uses it as `serverClientId`; the backend verifies
the ID token's audience against it.

---

## 1. OAuth consent screen
**APIs & Services → OAuth consent screen**
- User type: **External**.
- App name: `Thrive AI`, support email, developer email.
- While unpublished it's in **Testing** mode → add every Google account that will
  sign in under **Test users** (otherwise sign-in is blocked).

## 2. Web OAuth client → `GOOGLE_WEB_CLIENT_ID` (the important one)
**APIs & Services → Credentials → Create credentials → OAuth client ID**
- Application type: **Web application**.
- Name: `Thrive AI Web`.
- Create, then copy the **Client ID** (looks like
  `1234567890-abcdef.apps.googleusercontent.com`).

This single ID is the **server/audience** ID used by **both** the backend and the
Flutter app.

## 3. Android OAuth client (binds the app + signing key)
**Create credentials → OAuth client ID → Android**
- Package name: **`com.thriveai.app`** (renamed from `com.example.frontend` in
  the Phase-1 app-identity pass — any Android OAuth client created for the old
  package id must be re-created for `com.thriveai.app`).
- SHA-1: get it for the keystore you run with. For the debug/demo build:
  ```bash
  cd "Thrive AI/android"
  ./gradlew signingReport        # use the SHA1 under Variant: debug
  ```
  (or `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey
  -storepass android -keypass android`)
- Paste the SHA-1, create. No file download is needed — Android sign-in works once
  this client exists for the package + SHA-1, and the app passes the **Web** client
  id as `serverClientId`.

> For a **release** build signed with `android/key.properties`, add another
> Android client with `com.thriveai.app` + the **release** keystore's SHA-1
> (`./gradlew signingReport`, Variant: release).

## 4. (Optional) iOS OAuth client
Only if you build for iOS: create an **iOS** client for the bundle id, then add the
`GIDClientID` and the reversed-client-id `CFBundleURLSchemes` to `ios/Runner/Info.plist`.
Not required for the Android demo.

---

## 5. Wire the value into the project

**Backend** — add to `backend/.env`:
```
GOOGLE_WEB_CLIENT_ID=1234567890-abcdef.apps.googleusercontent.com
```
Then install the new dep and run:
```bash
cd backend
pip install -r requirements.txt          # adds google-auth
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

**Flutter app** — pass the same Web client id at run time (no secret in source):
```bash
cd "Thrive AI"
flutter run \
  --dart-define=GOOGLE_WEB_CLIENT_ID=1234567890-abcdef.apps.googleusercontent.com \
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```
- `10.0.2.2` = the host machine's localhost as seen from the Android emulator. For a
  physical device use your machine's LAN IP (and ensure the phone can reach it).

---

## How verification works (defense note)
1. App: `google_sign_in` returns a Google **ID token** whose `aud` = the Web client id.
2. App: `POST /auth/google { id_token }`.
3. Backend: `id_token.verify_oauth2_token(token, Request(), GOOGLE_WEB_CLIENT_ID)`
   checks Google's signature, expiry, **audience**, and issuer. An unverified token
   is never trusted.
4. Backend: upserts the user by verified email and issues the app's **own JWT**
   (the same JWT used everywhere else — no parallel auth system).
