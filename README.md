# Binny

An AI-powered mobile app for waste segregation, built with Flutter, Firebase, and Google Gemini to help Philippine households sort solid waste accurately in compliance with **Republic Act No. 9003** (Ecological Solid Waste Management Act of 2000).

Originally developed in 2026 as an Applications Development and Emerging Technologies (COMP 019) project at Polytechnic University of the Philippines (Quezon City Campus). The app is not released to the public.

## Screenshots

<p>
  <img src="docs/screenshots/home.webp" width="180" alt="Home screen with a level card, a Scan Waste button, and recent scans">
  <img src="docs/screenshots/scan-result.webp" width="180" alt="Scan result for a plastic bottle, marked as recyclable">
  <img src="docs/screenshots/scan-history.webp" width="180" alt="Scan History with a search box, filters, and three past scans">
  <img src="docs/screenshots/sorting-guide.webp" width="180" alt="Sorting Guide with one card for each type of waste">
  <img src="docs/screenshots/recyclable-guide.webp" width="180" alt="Recyclable guide with common examples and steps to dispose of them">
  <img src="docs/screenshots/profile.webp" width="180" alt="Profile screen with eco points and badges to unlock">
</p>

Screens from a test account. The scanned photos are from [TrashNet](https://github.com/garythung/trashnet).

## Key Features

- **AI Waste Classification (Gemini 2.5 Flash):** Point your camera or upload from your photo gallery to classify items into the four RA 9003 waste streams: **Biodegradable**, **Recyclable**, **Non-Biodegradable**, and **Hazardous**.
- **Pre-Scan Quality Checks:** On-device Laplacian variance blur detection and automatic center-crop/compression on background isolates keep scans fast and accurate.
- **Actionable Disposal Guidance:** Displays step-by-step preparation instructions, environmental impact notes, and tailored Republic Act No. 9003 references for every classified item.
- **Eco-Impact Dashboard & Gamification:** Earn category-weighted XP, maintain daily streak multipliers (`1.2x` at 3+ days, `1.5x` at 6+ days), level up across 4 Eco-Ranks, and unlock 7 achievement badges.
- **Searchable Scan History:** Filter past scans by category or keyword, tap any record to revisit full disposal tips, share watermarked results, or manage/clear local logs.
- **Interactive Sorting Guide:** Browse all four waste categories with common examples, Do/Avoid checklists, and legal references.
- **Account Management & Privacy Controls:** Firebase Authentication, Firestore profile syncing, privacy consent onboarding, and full account deletion with credential re-authentication.

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Framework** | Flutter (Material 3), Dart 3 |
| **AI / Vision** | Google Generative AI (`gemini-2.5-flash`), `image` (Laplacian blur check, watermarking, compression) |
| **Backend & Auth** | Firebase Authentication, Cloud Firestore, Firebase Storage |
| **Local Storage** | `shared_preferences` (user-scoped history & progress cache), `path_provider` |
| **Media & Sharing** | `camera`, `image_picker`, `image_cropper`, `permission_handler`, `share_plus` |
| **Typography & UI** | `google_fonts` (Plus Jakarta Sans & Manrope), custom glassmorphic navigation & bento dashboard |

## Project Structure

```text
lib/
├── main.dart                     # App bootstrap, Material 3 theme, named route transitions
├── firebase_options.example.dart # Template FlutterFire platform configuration
├── models/
│   └── scan_result.dart          # Classified waste item data model
├── services/
│   ├── gemini_service.dart       # Gemini 2.5 Flash multimodal prompt & JSON parser
│   ├── history_service.dart      # User-scoped scan persistence & reactive change notifier
│   └── gamification_service.dart # XP, streak multipliers, levels, and 7-badge engine
├── theme/
│   └── app_theme.dart            # Mint-white palette, gradients, and category design tokens
├── utils/
│   ├── image_utils.dart          # Background isolate blur detector & share watermarker
│   └── privacy_dialog.dart       # Privacy Policy & Terms of Service modal bottom sheet
├── widgets/
│   ├── binny_top_bar.dart        # Frosted top navigation bar
│   ├── binny_bottom_nav.dart     # Floating pill bottom navigation bar
│   └── responsive_layout.dart    # Centered max-width container for tablets & wide screens
└── screens/
    ├── splash_screen.dart
    ├── privacy_consent_screen.dart
    ├── login_screen.dart
    ├── registration_screen.dart
    ├── forgot_password_screen.dart
    ├── success_screen.dart
    ├── main_hub_screen.dart      # IndexedStack tab host with shared navigation state
    ├── home_screen.dart          # Eco-impact dashboard, recent scans, and daily eco-tips
    ├── scanner_screen.dart       # Live camera viewfinder, gallery fallback, and AI overlay
    ├── gallery_upload_screen.dart
    ├── gallery_error_screen.dart
    ├── scan_result_screen.dart   # Classification details, XP/badges, feedback, watermark share
    ├── disposal_tips_screen.dart # Preparation steps & unified RA 9003 guidance
    ├── history_screen.dart       # Searchable & filterable scan history
    ├── sorting_guide_screen.dart
    ├── category_detail_screen.dart
    ├── profile_screen.dart       # Rank progress, trophy cabinet, account controls
    └── about_screen.dart
```

## Getting Started

### Prerequisites

- Flutter SDK (`^3.11.4` Dart SDK)
- A Google AI Studio API key for Gemini
- A Firebase project configured via `flutterfire configure` (Authentication, Firestore, Storage)

### Installation & Local Run

1. **Clone the repository:**
   ```bash
   git clone https://github.com/Iya-tech/binny.git
   cd binny
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Configure Firebase:**
   Connect your Firebase project using the FlutterFire CLI (or copy `lib/firebase_options.example.dart` to `lib/firebase_options.dart` and add your `google-services.json`):
   ```bash
   flutterfire configure
   ```

4. **Configure environment variables:**
   Copy `.env.example` to `.env` and add your Gemini API key:
   ```bash
   cp .env.example .env
   ```
   ```env
   GEMINI_API_KEY=your_gemini_api_key_here
   ```

5. **Run the app:**
   ```bash
   flutter run
   ```

   For a public release, remove `- .env` from `pubspec.yaml` assets and inject the API key at compile time (or route Gemini calls through a backend proxy such as Firebase Cloud Functions with App Check):
   ```bash
   flutter build apk --release --dart-define=GEMINI_API_KEY=your_gemini_api_key_here
   ```

### Running Tests & Static Analysis

```bash
dart analyze lib test
flutter test
```

## Security Practices

- API keys (`.env`) and platform Firebase config files (`lib/firebase_options.dart`, `google-services.json`) are excluded from version control via `.gitignore`, with template files provided for local setup.
- Release builds support compile-time secret injection via `--dart-define=GEMINI_API_KEY=...` (remove `- .env` from `pubspec.yaml` assets before shipping production artifacts so local keys are never bundled).
- Account deletion requires password re-authentication and cleans up Firestore user profiles, feedback records, Firebase Storage uploads, and local cache.
- Local scan history and badge progress are scoped per authenticated user UID to prevent cross-account data leakage on shared devices.
- Password reset flows avoid leaking account existence to mitigate user enumeration.

## License

This project was created for academic and portfolio demonstration purposes.
