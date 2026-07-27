# 13. Infrastructure Architecture Diagram

Every node and edge below is verified against a file in this repository. Nodes
marked `(console)` exist only as external platform state — nothing in the repo
proves their production configuration, per the evidence discipline in
`docs/final-certification/`.

## Current topology (as shipped)

```mermaid
flowchart TB
    subgraph Client["Mobile Client"]
        App["Suraksha app\nExpo SDK 54 / RN 0.81\napp.config.ts, eas.json"]
    end

    subgraph Auth["Authentication"]
        FB["Firebase Auth\nEmail/Password, Google, Apple, OTP\nrepositories/firebase/"]
    end

    subgraph Data["Data Plane — ONE project today"]
        SB["Supabase Postgres\nRLS on 8 tables, 9 migrations\npg_cron cleanup jobs"]
        Storage["Supabase Storage\nincident-report photos"]
    end

    subgraph Backend["Backend — Replit-hosted"]
        API["api-server (Express)\nauth, sos-alert, email-otp,\ncommunity-reports, revenuecat,\nsakhi, nearby-places, health"]
    end

    subgraph Third["Third-party services"]
        Maps["Google Maps / Places\nAndroid + iOS SDK keys"]
        RC["RevenueCat\nApp Store Connect + Play Console linkage (console)"]
        Twilio["Twilio\nSMS fallback"]
        Resend["Resend\nEmail OTP"]
        OpenAI["OpenAI\n/sakhi/chat"]
        Sentry["Sentry\ncrash + telemetry, tracesSampleRate 0"]
    end

    subgraph Stores["Distribution (console)"]
        EAS["EAS Build/Update\neasProjectId: TODO — inert"]
        ASC["App Store Connect\nascAppId/appleTeamId: TODO"]
        Play["Google Play Console\nNo Play Store readiness doc existed before this phase"]
    end

    App -->|ID token| FB
    App -->|anon key + Firebase JWT, RLS-scoped| SB
    App --> Storage
    App -->|no service-role key ever| API
    API -->|service role, admin SDK| SB
    API --> Twilio
    API --> Resend
    API --> OpenAI
    API -->|webhook| RC
    App --> Maps
    App --> RC
    App -->|beforeSend-scrubbed| Sentry
    API -->|structured logs| Sentry
    EAS -.->|builds, OTA — inert until eas init| App
    EAS -.-> ASC
    EAS -.-> Play

    style EAS fill:#5a2020,stroke:#f66
    style ASC fill:#5a2020,stroke:#f66
    style Play fill:#5a2020,stroke:#f66
```

Red nodes are the three distribution-layer items still blocked on external
console setup — `eas init` (Condition 2), the App Store Connect record
(Conditions 9–11), and the Google Play Console record (new finding, see
`16-Play-Store-Readiness.md`).

## The one fact that matters most on this diagram

**There is exactly one Supabase project and one backend deployment.** Every
box under "Data Plane" and "Backend" is shared across whatever a developer
calls "development," "staging," and "production" — because only one of each
exists. See `14-Environment-Matrix.md` for the row-by-row consequence and
`docs/final-certification/04-Go-NoGo.md` Condition 1.

## What EAS Update actually touches

```mermaid
flowchart LR
    Dev["development profile\nno channel, dev client"] -.-> Local["Local packager only"]
    Prev["preview profile\nchannel: preview"] -->|OTA| PreviewChannel["preview channel"]
    Prod["production profile\nchannel: production, autoIncrement"] -->|OTA, once eas init runs| ProdChannel["production channel"]
    ProdChannel -.->|currently inert:\neasProjectId = TODO_EAS_PROJECT_ID| Users["Installed binaries"]
```

Verified in `app.config.ts`: `runtimeVersion: { policy: "appVersion" }` — OTA
updates are gated to binaries with a matching marketing version, which is
correct and was not changed. Full reasoning in `02-EAS.md`.

## Backend routes (verified from `artifacts/api-server/src/routes/`)

`auth.ts` · `sos-alert.ts` · `email-otp.ts` · `community-reports.ts` ·
`revenuecat.ts` · `sakhi.ts` · `nearby-places.ts` · `health.ts` — 8 route
modules, no others. No Supabase Edge Functions directory exists in the repo;
the "journey-deadline-check" scheduled check referenced in the roadmap is a
`pg_cron` SQL job (see migrations `003` and `009`), not a deployed Edge
Function — worth correcting if any prior document implied otherwise.

## Database migrations (verified — `artifacts/api-server/migrations/`)

Nine ordered SQL files, `001` through `009`, plus
`tests/verify_backend_hardening.sql`. Matches the count cited throughout
`docs/backend-hardening/` and `docs/final-certification/`.
