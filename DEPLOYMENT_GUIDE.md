# HariOm deployment guide

| Part | Host | Config in repo |
|---|---|---|
| Web app (`frontend/`, React) | **Firebase Hosting** (project `divine-104d4`) | `frontend/firebase.json`, `frontend/.firebaserc` |
| Android / iOS app (`mobile/`, Flutter) | **Firebase App Distribution** for testers, then Google Play / App Store | `mobile/README.md` → "Releasing" |
| API (`backend/`, FastAPI) | Render | `render.yaml` |
| Database | MongoDB Atlas | connection string in Render env |
| Login + push notifications | Firebase Auth + FCM | keys in env vars only |

No secrets live in git. Copy `backend/.env.example` and `frontend/.env.example` for local dev.

The web URLs will be **`https://divine-104d4.web.app`** and
`https://divine-104d4.firebaseapp.com`. A custom domain can be added later
(Hosting → Add custom domain).

Order: Atlas → Render (gives the API URL) → build and deploy the web app with
that URL → put the web URLs back into Render's CORS settings.

## 1. MongoDB Atlas

1. Create a cluster (M0 free is fine to start). Pick region **Mumbai (ap-south-1)**.
2. Database Access → add a database user with a strong password.
3. Network Access → allow `0.0.0.0/0` (Render has no fixed outbound IP on lower plans).
4. Connect → Drivers → copy the `mongodb+srv://...` string. This is `MONGO_URL`.

## 2. Backend on Render

1. Render dashboard → **New → Blueprint** → connect the `Manoore/HariOm` GitHub repo.
2. Render reads `render.yaml` and creates `hariom-backend` (Docker, Singapore
   region, **free** plan). Uploaded photos, documents and videos are stored in
   MongoDB (GridFS), so nothing is lost when the free server restarts.
3. It asks for every value marked `sync: false`. Fill in at least:
   - `MONGO_URL`: from step 1.
   - `CORS_ORIGINS`: `https://divine-104d4.web.app,https://divine-104d4.firebaseapp.com`
     (add a custom domain later, comma-separated).
   - `CORS_ORIGIN_REGEX`: optional. To allow Firebase preview channels use
     `https://divine-104d4--[a-z0-9-]+\.web\.app`.
   - `FRONTEND_URL`: `https://divine-104d4.web.app`.
   - `BACKEND_URL`: `https://<your-service>.onrender.com` (shown after the first deploy).
   - `FIREBASE_SERVICE_ACCOUNT_JSON`: Firebase console → Project settings →
     Service accounts → Generate new private key; paste the file contents.
     The API needs it to verify login tokens.
   - `FIREBASE_PROJECT_ID` (`divine-104d4`), `FIREBASE_WEB_API_KEY`,
     `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `HMS_ACCESS_KEY`, `HMS_SECRET`,
     `PROKERALA_*`, `GOOGLE_*`.
   - `JWT_SECRET` is generated automatically.
4. Deploy> **About the free plan**
> - The server sleeps after 15 minutes without traffic; the next request takes about a minute to wake it. Class reminders and other scheduled jobs don't run while it sleeps.
> - To keep it awake for free, point a free uptime monitor (e.g. UptimeRobot or cron-job.org) at `https://<your-service>.onrender.com/api/health` every 10 minutes. Render's free plan includes 750 hours a month, enough for one service running all month.
> - Storage: the free Atlas cluster holds 512 MB in total, shared by app data and uploads. Videos are capped at `MAX_VIDEO_MB` (20 MB). Watch usage in Atlas; when it gets close, move uploads to Cloudinary or upgrade Atlas.
> - Upgrading later: set `plan: starter` (about $7/month) to stop the sleeping. No code changes needed.

## Retire the old Cloud Run backend

An older build of the API still runs on Google Cloud Run
(`divine-backend-…us-central1.run.app`) and the current live site uses it.
It predates the security fixes. Once Render is live and the web app is
redeployed against it, delete that Cloud Run service (or set its instances
to 0) in the Google Cloud console.

photos or documents, or move uploads to
> object storage (Cloudinary / S3 / Cloudflare R2).

## 3. Web app on Firebase Hosting

Firebase Hosting serves the built files only; environment variables are baked
in at build time, so build locally (or in CI) with a production env file.

1. One-time: `npm i -g firebase-tools`, then `firebase login` with the Google
   account that owns `divine-104d4`.
2. Create `frontend/.env.production.local` (git-ignored) from
   `frontend/.env.example`:
   - `REACT_APP_BACKEND_URL=https://<your-service>.onrender.com` (no trailing slash)
   - all `REACT_APP_FIREBASE_*` values from Firebase console → Project
     settings → Your apps → Web app config, plus `REACT_APP_FIREBASE_VAPID_KEY`
     (Cloud Messaging → Web Push certificates).
3. Build and deploy:
   ```bash
   cd frontend
   npm install
   npm run build
   firebase deploy --only hosting
   ```
   The site is live at `https://divine-104d4.web.app`.

   If the Firebase CLI is logged in with several Google accounts and the
   default one can't see `divine-104d4`, pick the owner account:
   `firebase login:use <owner-email>`, or add `--account <owner-email>` to
   the deploy command.
4. Optional preview before going live:
   `firebase hosting:channel:deploy preview` (gives a temporary
   `divine-104d4--preview-xxxx.web.app` URL; allowed by the CORS regex above).

Cost: Hosting is free up to ~10 GB storage and ~360 MB/day transfer
(Spark plan). Phone-OTP SMS needs the Blaze plan and is billed per SMS.

## 4. Android / iOS via Firebase App Distribution

See `mobile/README.md` → "Releasing" for the commands. Summary:

1. Firebase console → **App Distribution** → Get started; add tester emails
   or a tester group (e.g. `internal`).
2. Android: build an APK (`flutter build apk --release --dart-define=API_BASE_URL=https://<render-url>`)
   and run `firebase appdistribution:distribute ... --groups internal`.
   Testers get an email and install through the App Tester app.
3. iOS: needs a Mac, an Apple Developer account ($99/year), and an ad-hoc
   provisioning profile that lists the testers' device UDIDs; then
   distribute the `.ipa` the same way (or use TestFlight).
4. Public release still goes through **Google Play** ($25 one-time) and the
   **App Store** — App Distribution is for testers only.

## 5. Firebase settings to check

- Authentication → Sign-in method: Email/Password, Google, **Phone** enabled.
- Authentication → Settings → **Authorized domains**: `divine-104d4.web.app`
  and `divine-104d4.firebaseapp.com` are included by default; add any custom
  domain. `localhost` is there for local dev.
- Authentication → Settings → SMS region policy: allow India only, to avoid
  SMS abuse costs.

## 6. Razorpay / Stripe webhooks

If you use webhooks, point them at `https://<render-url>/api/...` and set
`STRIPE_WEBHOOK_SECRET` (and the Razorpay webhook secret) in Render.

## Local development

```bash
cd backend && cp .env.example .env && pip install -r requirements.txt && python start.py   # http://localhost:8080
cd frontend && cp .env.example .env.local && npm install && npm start                     # http://localhost:3000
```
