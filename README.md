# Hazelwick Pantry Rewards (Flutter)

A stamp-card loyalty app for a small cafe, built as a portfolio piece. Customers hold a digital stamp card and a member code. Staff type the code at the till to credit stamps and redeem one-time codes. The owner sees the numbers.

Hazelwick Pantry is a fictional brand used for demos only. The name is an invented compound and should be checked for trademark conflicts before any public release. All people in the sample data are fake and all emails use `example.com`.

The app runs fully offline from a bundled `seed.json`. No account, server or network is needed.

## Stack

- Flutter (Dart), Material 3 with a custom brand theme (cream, bun brown, honey accent)
- State: `flutter_riverpod`
- Routing: `go_router` (role-aware redirects, customer tab shell, deep link `special/:id`)
- Fonts: `google_fonts` (Fraunces, Nunito Sans, JetBrains Mono)
- Storage: `shared_preferences` (whole local dataset plus session and settings)
- QR codes: `qr_flutter`; HTTP: `http`

## Architecture

```
lib/
  core/      theme tokens, formatting (time, member codes)
  domain/    models, PantryEngine (all business rules), Repository interface, shop time (America/Chicago)
  data/      LocalRepository (offline, default), RemoteRepository (API), DemoStore, seed loader
  state/     Riverpod providers (session, server config, data)
  ui/        screens and shared widgets
  router.dart, app.dart, main.dart
```

- Screens depend only on the `Repository` interface.
- `LocalRepository` applies the rules in `PantryEngine` to data held in `DemoStore`, and persists after every change.
- `RemoteRepository` calls the endpoints in the API contract (`/api/session`, `/api/me/*`, `/api/till/*`, `/api/owner/numbers`, and so on) with a bearer token.
- On load, every seed timestamp is shifted by (now minus the seed anchor, 2026-12-06) so specials stay live, and members flagged `birthdayThisMonth` get the current month (shop timezone) in their date of birth.

## Demo settings

The sliders icon in each header opens Demo settings:

- Reset demo data: restores the seed, rebased to now, and signs out.
- Use server: off by default. When off, the app never makes a network call. When on, enter a base URL (default `http://10.0.2.2:3000`, the Android emulator's route to the host machine) and sign in again.
- Sign out.

## Screens (7 MVP)

1. Welcome: wordmark, headline from settings, "Join the club" and "I already have an account".
2. Sign in (demo role picker): customer (choose a seeded member, Ava Demo by default), staff, owner. No passwords.
3. Card: greeting, animated stamp card (unlocks when full), active specials carousel with Claim or View code, recent activity.
4. Rewards: stat tiles, Redeem reward, Birthday treat (birthday month only, once a year), Your codes, history, code sheet with large code and QR.
5. Special detail: image tile, availability, status, Claim or View my code. Works signed out ("Join to claim", then returns to the special).
6. Till (staff): look up a member by code (spaces optional) or a RDM-, BD-, SP- code, credit 1 to 10 stamps, duplicate guard with own-code confirmation, undo last stamp, mark a code as redeemed.
7. Owner Numbers: members, new this week, active in 30 days, stamps today, 7 days and 30 days, rewards, birthday treats and specials redeemed. Other owner tabs are shown disabled ("Skipped in demo").

Not built (stretch): member QR "Present" tab, Profile, owner Staff, Specials, Rewards settings, Activity and Customers tabs, camera scanning.

## Run

Needs Flutter 3.50 or later.

```sh
flutter pub get
flutter run                      # a connected device or emulator
flutter run -d chrome            # web
flutter analyze
flutter test
flutter build apk --release      # build/app/outputs/flutter-apk/app-release.apk (debug signing)
flutter build web                # build/web
```

Fonts load through `google_fonts` the first time they are needed and are then cached. With no network on the very first launch the app falls back to the system font, and everything else still works.

## Tests

`flutter test` covers the business rules (balances, redeem, specials, birthday treat, duplicate guard, undo, code redemption, owner numbers, time zone and seed rebasing), persistence and reset, the remote repository against a mock server, router redirects, and widget tests for Welcome, Sign in, Card, Rewards, Special detail, Till, Owner Numbers and Demo settings.
