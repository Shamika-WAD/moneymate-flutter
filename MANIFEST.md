# File-by-file: what your project should contain right now

Your `flutter analyze` output proves that **the 9 patch files in `lib\` are all
present and compiling (0 errors)**. Only cosmetic differences remain. Here is the
complete list, one line per file.

## The 9 auth-patch files in `lib\`

| # | File | Status in your project | Action |
|---|---|---|---|
| 1 | `lib\main.dart` | present, correct | none |
| 2 | `lib\data\store.dart` | present, correct | none |
| 3 | `lib\auth\auth_service.dart` | present, correct | none |
| 4 | `lib\auth\auth_gate.dart` | present, correct | none |
| 5 | `lib\auth\google_signin.dart` | present, works — only a **comment header** differs | replace (optional) |
| 6 | `lib\auth\login_screen.dart` | present, works — has **1 unused import** (line 4) | replace (optional) |
| 7 | `lib\screens\settings.dart` | present, works — has **1 unused import** (line 2) | replace (optional) |
| 8 | `lib\screens\root.dart` | present, correct | none |
| 9 | `lib\screens\dialogs.dart` | present, correct | none |

## Other files

| File | Status | Action |
|---|---|---|
| `lib\firebase_options.dart` | ✅ created by `flutterfire configure` | none — **commit it** |
| `firestore.rules` (project root) | ✅ you copied it successfully last run | none — paste contents into Firestore → Rules, or `firebase deploy --only firestore:rules` |
| `web\privacy.html` | ❌ **genuinely missing** (stale zip) | copy from this folder — optional, only needed for the store forms |
| `pubspec.yaml` | ✅ has the 4 Firebase packages | none |
| All other `lib\` files (`home`, `analytics`, `add`, `sheets\`, `widgets\`, `theme`, `models`, `format`) | untouched by the patch | none |

**Bottom line: you can run the app right now.** The 3 "replace (optional)" files only
change a comment and delete 2 unused imports — no behaviour, no logic, nothing that
affects login or sync.

---

## Copy these 4 files (PowerShell)

```powershell
# run from the folder that contains this MANIFEST.md
$dest = "C:\Users\hp202\Downloads\moneymate_flutter"
Copy-Item -Force .\lib\auth\google_signin.dart  "$dest\lib\auth\"
Copy-Item -Force .\lib\auth\login_screen.dart   "$dest\lib\auth\"
Copy-Item -Force .\lib\screens\settings.dart    "$dest\lib\screens\"
Copy-Item -Force .\web\privacy.html             "$dest\web\"
```

Then `flutter analyze lib` → **0 issues from the patch** (the only remaining messages
will be `withOpacity` / `activeColor` deprecation *infos* on the older screens, which
are cosmetic and safe to ignore on your Flutter version).

### Or, without copying anything — 2 manual edits

Open in VS Code and delete **one line** in each file:

- `lib\auth\login_screen.dart` → delete line 4: `import '../widgets/common.dart';`
- `lib\screens\settings.dart` → delete line 2: `import '../auth/auth_service.dart';`

That removes both warnings. `web\privacy.html` has no substitute — copy it from this
folder (or skip it; it is only needed before you submit to the stores).

---

## Fix your analyzer noise (the `lib_backup_20261228` half of the report)

`$env:USERPROFILE\Desktop` does not exist on your machine (OneDrive-redirected
Desktop), which is why `Move-Item` failed. Use one of these:

```powershell
# A. scope the analysis instead of moving anything  ← recommended
flutter analyze lib

# B. or move the backup one level up, out of the package root
Move-Item lib_backup_20261228 ..\lib_backup_20261228
```

---

## What is left, in order

1. `flutter analyze lib` → 0 errors
2. Firebase console: **Email/Password + Google enabled**, **Firestore created
   (asia-south1, production mode)**, **rules pasted + published**
3. `flutter run -d edge` → create account → Home is **empty** → add expense → refresh → it's there
4. `flutter build web --release` → `firebase deploy --only hosting`
5. Part B of `UPDATE-FROM-HERE.md` for the Android APK → App Distribution
