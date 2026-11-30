# HariOm deployment guide

| Part | Host | Config in repo |
|---|---|---|
| Web app (`frontend/`, React) | Vercel | `frontend/vercel.json` |
| API (`backend/`, FastAPI) | Render | `render.yaml` |
| Database | MongoDB Atlas | connection string in Render env |
| Login + push notifications | Firebase Auth + FCM (unchanged) | keys in env vars only |

No secrets live in git. Copy `backend/.env.example` and `frontend/.env.example` for local dev.

## 1. MongoDB Atlas

1. Create a cluster (M0 free is fine to start). Pick region **Mumbai (ap-south-1)**.
2. Database Access → add a database user with a strong password.
3. Network Access → allow `0.0.0.0/0` (Render has no fixed outbound IP on lower plans).
4. Connect → Drivers → copy the `mongodb+srv://...` string. This is `MONGO_URL`.

## 2. Backend on Render

1. Render dashboard → **New → Blueprint** → connect the `Manoore/HariOm` GitHub repo.
2. Render reads `render.yaml` and creates `hariom-backend` (Docker, Singapore region, **free** plan). Uploaded photos, documents and videos are stored in MongoDB (GridFS), so nothing is lost when the free server restarts.
3. It asks for every value marked `sync: false`. Fill in at least:
   - `MONGO_URL`: from step 1
   - `CORS_ORIGINS`: your Vercel URL, e.g. `https://hariom.vercel.app` (add your custom domain later, comma-separated)
   - `CORS_ORIGIN_REGEX`: optional, `https://hariom-.*\.vercel\.app` to allow preview deploys
   - `FRONTEND_URL`: your Vercel URL
   - `BACKEND_URL`: `https://hariom-backend.onrender.com` (shown after the first deploy)
   - `FIREBASE_SERVICE_ACCOUNT_JSON`: Firebase console → Project settings → Service accounts → Generate new private key; paste the file contents
   - `FIREBASE_PROJECT_ID`, `FIREBASE_WEB_API_KEY`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `HMS_ACCESS_KEY`, `HMS_SECRET`, `PROKERALA_*`, `GOOGLE_*`
   - `JWT_SECRET` is generated automatically.
4. Deploy. Check `https://<your-service>.onrender.com/api/health` returns `{"status":"healthy"}`.

> **About the free plan**
> - The server sleeps after 15 minutes without traffic; the next request takes about a minute to wake it. Class reminders and other scheduled jobs don't run while it sleeps.
> - To keep it awake for free, point a free uptime monitor (e.g. UptimeRobot or cron-job.org) at `https://<your-service>.onrender.com/api/health` every 10 minutes. Render's free plan includes 750 hours a month, enough for one service running all month.
> - Storage: the free Atlas cluster holds 512 MB in total, shared by app data and uploads. Videos are capped at `MAX_VIDEO_MB` (20 MB). Watch usage in Atlas; when it gets close, move uploads to Cloudinary or upgrade Atlas.
> - Upgrading later: set `plan: starter` (about $7/month) to stop the sleeping. No code changes needed.

## 3. Web app on Vercel

1. Vercel → **Add New → Project** → import `Manoore/HariOm`.
2. **Root Directory: `frontend`**. The framework is detected as Create React App (also set in `vercel.json`).
3. Environment Variables (Production + Preview): everything in `frontend/.env.example`. `REACT_APP_BACKEND_URL` is the Render URL with no trailing slash.
4. Deploy. Then put the Vercel URL into Render's `CORS_ORIGINS` and `FRONTEND_URL` and redeploy the backend.

## 4. Firebase settings to update

- Authentication → Settings → **Authorized domains**: add `hariom.vercel.app` (and your custom domain). Without this, Google sign-in fails on the new domain.
- Firebase Hosting is no longer used. You can disable it in the console.

## 5. Razorpay / Stripe webhooks

If you use webhooks, point them at `https://<render-url>/api/...` and set `STRIPE_WEBHOOK_SECRET` (and the Razorpay webhook secret) in Render.

## Local development

```bash
cd backend && cp .env.example .env && pip install -r requirements.txt && python start.py   # http://localhost:8080
cd frontend && cp .env.example .env.local && npm install && npm start                     # http://localhost:3000
```
