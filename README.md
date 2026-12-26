# Proteinix

This repository holds both parts of Proteinix:

| Folder | What it is |
|---|---|
| `/` (`app/`, `components/`, `lib/`) | The website and waitlist, built with Next.js and deployed on Vercel. |
| [`nutiai_flutter/`](nutiai_flutter/) | The Android app, built with Flutter, with its Supabase database migrations and edge functions. |

The website's TypeScript config excludes `nutiai_flutter/`, so the app's files never affect the website build.

## Running the app

```
cd nutiai_flutter
flutter pub get
flutter run
```

The app reads its keys from `nutiai_flutter/.env`, which is not committed. See
`nutiai_flutter/supabase/functions/billing/README.md` for the payment set-up and
`nutiai_flutter/tools/food_graph/README.md` for loading the food database.
