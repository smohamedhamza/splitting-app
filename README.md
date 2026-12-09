# Splitty

An aesthetic, dark-themed, local-first money splitting Flutter app (matching HabitForge's dark obsidian + indigo/cyan design).

## Features
- **Local-First Storage**: All groups, expenses, friends, and budgets are cached locally on your phone (`SharedPreferences`) so your data stays private.
- **2-Way Sync Across Friends' Phones**:
  - **Instant Offline Sync Code (`SPL1:...`)**: Copy & share via WhatsApp/text with 1 tap.
  - **Optional Live Cloud Sync (Supabase)**: Paste your free Supabase URL + Anon Key in **Profile & Sync** for automatic group updates.
- **Handles Real-World Trip Scenarios**:
  - Multi-payer expenses (e.g., Arivoli ₹5,000 + Hamza ₹3,750 to Room Guy)
  - Peer-to-peer transfers/advances (e.g., Hamza ₹1,000 → Prashant)
  - Partial/unfinished bills (track ₹8,750 paid so far out of ₹15,000 total, and add the rest later)
  - Equal, Proportional (`2x`, `1x`), Exact Amount, and Percentage splits
  - **Expenses So Far**, **Estimated Budget**, and **Settle Up (Who Pays Whom)** tabs inside every group

## Running & Building APK
If you haven't generated the native `android/` or `web/` folders yet, run:
```bash
flutter create . --platforms=android,web
flutter pub get
flutter test
flutter build apk --release
```
Or push to GitHub and run the included `.github/workflows/build_apk.yml` action to download `app-release.apk`.
