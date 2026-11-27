# AmarGhor — আমারঘর

AmarGhor is a Bangladesh rental marketplace with one Flutter app for Android and responsive web, a versioned FastAPI service, and PostgreSQL storage. The tenant, landlord, agent, and administrator workflows use the same backend and authorization rules.

The supplied product document ends at the property details map requirement. This implementation covers all requirements in the supplied text through that point.

## Start the API

1. Configure the root `.env` from `.env.example`. Keep real credentials outside source control.
2. The configured `DATABASE_URL` points to the connected Neon PostgreSQL database. A local SQLite default is available only when no database URL is set.
3. From `backend/`, install the requirements and apply migrations:

   ```bash
   python -m venv ../.venv
   ../.venv/bin/pip install -r requirements.txt
   ../.venv/bin/alembic upgrade head
   ../.venv/bin/uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
   ```

4. Check `http://localhost:8000/health/ready` and open `http://localhost:8000/docs`.

The pre-migration database had the original `users`, `listings`, and `favorites` tables. For that exact existing schema, record its baseline once before upgrading:

```bash
cd backend
../.venv/bin/alembic stamp 0001_initial
../.venv/bin/alembic upgrade head
```

The configured Neon database is migrated through `0005_business_profiles`. Migration `0003_integrity_constraints` adds database checks for listing amounts and dimensions, media types, message content, session expiry, OTP attempts, and visit status; migrations `0004_google_identity` and `0005_business_profiles` add Google identity linking and owner/company profiles. Apply `alembic upgrade head` to other databases before deploying the matching backend. Do not stamp a database whose initial schema does not match `migrations/versions/0001_initial.py`.

Create the first administrator interactively with `cd backend && ../.venv/bin/python -m app.create_admin`. Public account registration only allows tenant, landlord, and agent roles.

## Start the Flutter app

From `frontend/`:

```bash
export FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
"$FLUTTER_BIN" pub get
API_BASE_URL=http://localhost:8000 tooling/run_web.sh
```

If Flutter is not on `PATH`, set `FLUTTER_BIN` to the Flutter executable before these commands. The client uses Material 3, Riverpod, GoRouter, Dio, typed API models, secure mobile refresh-token storage, an HttpOnly web refresh cookie, and English/Bangla localization. The web runner and builder inject Maps, Google OAuth, and Firebase values supplied through environment variables. For a web release build, set `API_BASE_URL=https://YOUR_API_HOST tooling/build_web.sh`.

Build Android with `"$FLUTTER_BIN" build apk --dart-define=API_BASE_URL=https://YOUR_API_HOST --dart-define=GOOGLE_OAUTH_CLIENT_ID=YOUR_WEB_CLIENT_ID` after configuring the Android SDK. Set `GOOGLE_MAPS_API_KEY` in the build environment for Android Maps. Release builds must use your private app signing key before distribution.

## Production deployment

The Vercel project is `amarghor`, with the production app at [amarghor-brown.vercel.app](https://amarghor-brown.vercel.app). The shorter `amarghor.vercel.app` hostname is already in use. The Flutter bundle is configured to call the FastAPI service on the same production origin; Vercel stores the database URL and signing secrets as production environment variables.

To rebuild and deploy the web app, build Flutter with `API_BASE_URL=https://amarghor-brown.vercel.app`, copy `frontend/build/web/` into the root `public/` directory, then run `vercel --prod`. Do not upload `.env` files; production configuration belongs in Vercel environment variables.

## Optional integrations

The marketplace works without third-party media, SMS, push, or map credentials. Those integrations activate when configured:

- **SMS and OTP:** Set Twilio credentials in the API environment. Development OTP output requires `APP_ENV=development` and the explicit `DEV_OTP_MODE=true` switch. Production rejects development OTP mode.
- **Property photos and avatars:** Set the S3-compatible endpoint, bucket, access key, secret, region, and public base URL. Cloudflare R2 and AWS S3 are supported. Configure bucket CORS to permit browser `PUT` requests from the web app origin with the signed `Content-Type` header.
- **Maps:** Provide `GOOGLE_MAPS_API_KEY` to Flutter with `--dart-define` or as an environment variable for the web scripts, and configure the corresponding Android manifest key. Enable Maps JavaScript API for web and Maps SDK for Android for Android builds. Search has a map/list view, and owners can tap or drag a pin while publishing. Listings without coordinates still provide an external map search for their public area.
- **Google sign-in:** Create a Google OAuth web client and set its client ID as `GOOGLE_OAUTH_CLIENT_ID` in the API environment and the Flutter build environment. The backend verifies the ID token and links accounts only by its verified email; new accounts must provide a Bangladesh phone number. For web, authorize the development origin (for example `http://localhost:8080`) and each deployed site origin. For Android, register the app's package name and signing SHA-1 in Google Cloud, and use the web client ID as the server client ID. Apply migration `0004_google_identity` before enabling the endpoint. OAuth client IDs are public identifiers, not client secrets.
- **Push notifications:** Provide Firebase client values through environment variables (`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`, and optional related values) and the Firebase Admin service account to the API. For web push, copy `frontend/web/firebase-config.js.example` to `frontend/web/firebase-config.js`, add the Firebase web config, and set `FIREBASE_VAPID_KEY`. In-app notifications work without Firebase.

Provider secrets belong in environment variables or secret stores. Never commit the root `.env`, Firebase service-account files, or storage credentials.

## Docker Compose

The default Compose file runs the API against the configured `DATABASE_URL` (Neon when using the project environment):

```bash
docker compose run --rm api alembic upgrade head
docker compose up --build
```

For a local PostgreSQL container, set a strong `POSTGRES_PASSWORD` and include the local override:

```bash
export POSTGRES_PASSWORD='use-a-local-password'
docker compose -f docker-compose.yml -f docker-compose.local.yml run --rm api alembic upgrade head
docker compose -f docker-compose.yml -f docker-compose.local.yml up --build
```

The local override stores PostgreSQL data in a named volume. Run the migration command before starting the API against a new database.

## Backend checks

```bash
cd backend
../.venv/bin/pytest
../.venv/bin/alembic check
```

Tests use isolated SQLite databases and do not create fixture accounts or listings in Neon.

## Implemented product areas

- Bangladesh phone normalization, phone/email and Google login, Argon2 password hashes, OTP verification/reset, rate limits, rotating/revocable sessions, account roles, profile and identity verification.
- Public listing search with server-side filters, sorting and pagination; preferences-based recommendations; popular locations; featured, recent, and recently viewed listings.
- Listing cards/details with itemized costs, facilities, public location, image gallery, map fallback, availability, and owner verification.
- Responsive Material 3 web/mobile layouts with a shared light theme and property-first discovery cards.
- Tenant favorites, property inquiries, WebSocket live message delivery, visit requests, in-app notifications, and device-token registration.
- Landlord workspace and public owner contact profile; editable agent company profiles with a searchable public directory and company listing pages.
- Landlord listing creation/editing, signed media uploads, availability management, agent authorization, and appointment handling.
- Admin listing moderation, featuring, reports, account status, identity verification, and marketplace statistics.

The supplied spec requests optional payment providers but does not define a payment workflow. The submitted product text ends at the map section, so no payment flow was invented.
