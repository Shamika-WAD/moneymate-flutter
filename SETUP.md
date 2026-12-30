# MoneyMate — Flutter edition

The whole app rebuilt in **Flutter**, screen for screen from your six templates:
Home · History · Analytics · Add Expense/Income · Settings · Widget.

```
moneymate_flutter/
├── lib/
│   ├── main.dart                 app entry + theme switching
│   ├── theme.dart                colours, gradients, light & dark themes
│   ├── data/
│   │   ├── models.dart           ExpenseCategory + Txn (+ JSON)
│   │   └── store.dart            reactive store, persistence, demo seed
│   ├── util/format.dart          LKR formatting, dates, percentages
│   ├── widgets/
│   │   ├── common.dart           cards, budget bar, transaction tile, buttons
│   │   └── charts.dart           bar chart + donut chart (CustomPainter, no deps)
│   ├── sheets/
│   │   ├── add_sheet.dart        keypad, categories, date, note, payment method
│   │   └── widget_sheet.dart     widget designer + live preview
│   └── screens/
│       ├── root.dart             bottom nav + centre FAB + startup flow
│       ├── home.dart  history.dart  analytics.dart  settings.dart
│       └── dialogs.dart          budget, categories, currency, PIN, backup, help…
├── web/                          PWA shell, manifest, icons
├── firebase.json                 hosting config (public = build/web)
├── firestore.rules / storage.rules
└── pubspec.yaml                  deps: shared_preferences only
```

## 1. Run it

Requires Flutter 3.24+ (`flutter --version`).

```bash
cd moneymate_flutter
flutter pub get
flutter run -d chrome          # web preview
# or: flutter run              # pick a connected phone / emulator
```

Android/iOS folders are not included yet — generate them once with:

```bash
flutter create . --platforms=android,ios      # keeps lib/ and web/ untouched
```

## 2. Build for the web

```bash
flutter build web --release
# output: build/web  (~23 MB including CanvasKit; gzip ≈ 6 MB)
```

## 3. Deploy on Firebase Hosting (free Spark plan)

```bash
npm install -g firebase-tools
firebase login
cd moneymate_flutter
firebase use --add            # pick your project, alias it "default"
flutter build web --release
firebase deploy --only hosting
```

`firebase.json` already points at `build/web`, adds the SPA rewrite and sane cache headers
(`flutter_service_worker.js` and `index.html` are never cached, so updates land immediately).

> **Already built for you:** `moneymate-web-build.zip` in this workspace contains the compiled
> `build/web`. Unzip it, `firebase init hosting` → choose it as the public directory →
> `firebase deploy`. No Flutter install needed.

## 4. Create the Firebase project (if you haven't)

1. <https://console.firebase.google.com> → **Create a project** → name it `moneymate`.
2. Stay on the **Spark (free)** plan — no card required.
3. Hosting on Spark: 10 GB storage, 360 MB/day transfer, free SSL, one custom domain.
4. Optional: **Hosting → Add custom domain** → add the two DNS records at your registrar.

## 5. What's inside the app

| Screen | Behaviour |
|---|---|
| **Home** | greeting, gradient budget card (spent / remaining / progress / days left), 4 quick actions, top 4 categories, Today & Yesterday lists (tap any row to edit) |
| **History** | month dropdown, live search, All/Expenses/Income chips, income + expense totals, day-grouped list |
| **Analytics** | Week/Month toggle, spending trend bar chart, donut + legend, top categories with bars, month-on-month insight |
| **Add sheet** | keypad entry, 8 expense + 4 income categories, date & time picker, note, Cash/Card/Bank, edit + delete |
| **Settings** | profile, budget, manage categories (add/remove custom), widget, currency, notifications, dark mode, PIN lock, backup/restore, language, help, about |
| **Widget sheet** | live preview + switches for spent / remaining / progress / days left / today / top category / last transaction / balance |

Data model tip: the whole state is one JSON object in `shared_preferences` under `moneymate.v1`.
`Backup & Restore` copies it to/from the clipboard, so you can move a device's data by hand.

Demo data mirrors your template: LKR 48,750 of LKR 100,000 (48%), Food 18,200 (37%),
Transport 8,450 (17%), Groceries 7,900 (16%), Bills 6,800 (14%), income 150,000.

## 6. Optional next steps

**Cloud sync (still free-ish):** add `firebase_core`, `firebase_auth`, `cloud_firestore`, run
`flutterfire configure`, then in `lib/data/store.dart` replace the `load()` / `save()` bodies with
reads/writes to `users/{uid}/state/app`. Everything else already reacts to the `Store`.

**Real home-screen widget:** the Widget screen currently designs the layout. To make it an actual
OS widget add the `home_widget` plugin, write a small Android `AppWidgetProvider` / iOS WidgetKit
extension, and push the same numbers into it. That's the only part that needs native code.

**App icons / name:** replace `web/icons/*.png` and `android/app/src/main/res/mipmap-*` after
running `flutter create .`, and edit `android/app/src/main/AndroidManifest.xml` for the app label.

## 7. Troubleshooting

| Symptom | Fix |
|---|---|
| `Waiting for another flutter command…` | an old process holds the lock; `killall flutter` |
| Blank white page on Firebase | deploy from `moneymate_flutter/` (firebase.json lives there), and make sure `build/web` exists |
| Old version still served | Flutter's service worker caches; hard-refresh once (Ctrl/Cmd+Shift+R) |
| `MissingPluginException` on desktop | `shared_preferences` needs a real device/emulator or web — run with `-d chrome` |
| Want a clean slate | Settings → Backup & Restore → Reset to demo data |
