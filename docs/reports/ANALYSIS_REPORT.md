# AM/PM Project Analysis Report

> **Audit Date:** 2026-11-28
> **Repository State:** Audited at commit `1bd06cc` (`snapshot before cleanup`), directly following commit `a978be4` (`strip to offline android base`) by a previous coding tool and baseline commit `eb0994a` (`baseline: skeen as cloned`).

---

## Previous Tool Changes Audit (`eb0994a` → `a978be4`)

Commit `a978be4` ("strip to offline android base") removed major features (`auth`, `chat_bot`, `home`, `medical_history`, `onboarding`, `scan_products`, `settings`), deleted `ios/`, `.env`, `.fvmrc`, `firebase.json`, `firepit-log.txt`, `android/app/google-services.json`, `lib/firebase_options.dart`, and `assets/ss/`, and upgraded Android build files. However, many changes were **incomplete, inconsistent, or problematic**:

- **Half-finished rename:** `MainActivity.kt` was moved to `com.example.am_pm` and `android/app/build.gradle` updated `namespace` and `applicationId` to `com.example.am_pm`, while `pubspec.yaml` (`name: skeen`), all 43 Dart files (`package:skeen/...`), `SkeenApp`, `SkeenTheme`, `SplashView` (`'Skeen'`), `AppIconService` (`com.skeen.hack/app_icon`), and `android/app/proguard-rules.pro` (`com.skeen.hack.BuildConfig`) were left behind.
- **Wrong Android app label:** `android/app/src/main/AndroidManifest.xml` set `android:label="AM-PM"` (hyphen) instead of `"AM/PM"`.
- **Hardcoded local JDK path & legacy Gradle flags:** `android/gradle.properties` added a machine-specific `org.gradle.java.home=C:/src/jdk-17`, plus `android.builtInKotlin=false` and `android.newDsl=false`, causing a Flutter build deprecation warning for the Kotlin Gradle plugin.
- **Leftover dead code & assets:** Did not delete 20 unused PNGs, 17–21 unused SVGs, 9 undeclared italic font files, dead `Assets` constants, `AppIconService`, `splash.dart` (entirely commented out), empty barrel files (`providers.dart`, `application.dart`, `presentation.dart`), `medicalHistoryKey` / medical history methods in `SessionManager`, password validation in `TextFieldWidget` / `extensions.dart`, Cloudinary/network image logic in `ImageWidget`, unused `track_product` stubs, or unused error/state helpers.
- **Duplicate/broken code left in place:**
  - `lib/features/nav_bar/nav_bar_view.dart` has a duplicate import (`daily_log_view.dart` is already exported by `features.dart`) and a commented-out `RecommendationService`.
  - `lib/cores/utils/svg_precache.dart` has an empty `svgs = []` list and an unused `preCacheAssetImages()` that calls `AssetImage` on `.svg` files (which would fail at runtime) and references deleted onboarding/medical history assets.
  - `lib/features/track_product/presentation/ui/views/track_product_view.dart` still uses `static const String route = 'scan_product'` and renders `CustomAppBar` with a back button even though it is a root bottom-nav tab.
  - `.vscode/settings.json` still points `"dart.flutterSdkPath"` to the deleted `.fvm/versions/3.24.0`.
  - Notification permissions, manifest receivers, and timezone/scheduling bugs were left untouched.

---

## 1. Folder Structure and Purpose of Each Main File

```text
AM-PM/
├── analysis_options.yaml                 # Dart analyzer config (flutter_lints v5, excludes build/ and android/)
├── pubspec.yaml                          # Flutter package manifest, dependencies, assets, and fonts
├── pubspec.lock                          # Locked dependency versions
├── .gitignore                            # Git ignore rules
├── .metadata                             # Flutter project metadata (still lists removed platforms)
├── .vscode/settings.json                 # VS Code settings (stale FVM SDK path)
├── android/
│   ├── build.gradle                      # Root Gradle config & build directory redirection
│   ├── settings.gradle                   # Plugin management (Flutter loader, AGP 9.3.1, Kotlin 2.4.20)
│   ├── gradle.properties                 # JVM args, AndroidX, hardcoded JDK path, migrator flags
│   ├── gradle/wrapper/gradle-wrapper.properties  # Gradle 9.5.0 distribution URL
│   └── app/
│       ├── build.gradle                  # App module config (namespace, applicationId, SDKs, desugaring)
│       ├── proguard-rules.pro            # R8/ProGuard keep rules (stale com.skeen.hack.BuildConfig)
│       └── src/
│           ├── main/
│           │   ├── AndroidManifest.xml   # Main app manifest (label, MainActivity, queries)
│           │   ├── kotlin/com/example/am_pm/MainActivity.kt  # FlutterActivity entry point
│           │   └── res/                  # Launch drawables, light/night styles, mipmap launcher icons
│           ├── debug/AndroidManifest.xml # Debug INTERNET permission for Flutter tooling
│           └── profile/AndroidManifest.xml # Profile INTERNET permission
├── assets/
│   ├── fonts/
│   │   ├── Poppins/                      # 18 TTF files (9 weights regular declared; 9 italic undeclared)
│   │   └── orelega_one/                  # 1 TTF file (Orelega display font for splash screen)
│   ├── pngs/                             # 20 PNG files (all unused: product recs, tips, alt icons)
│   └── svgs/                             # 24 SVG icons/illustrations (only 2-3 actively rendered)
└── lib/
    ├── main.dart                         # App entry point: runs Setup.run() and launches ProviderScope(SkeenApp)
    ├── app/
    │   ├── app.dart                      # Barrel export for skeen_app.dart
    │   └── skeen_app.dart                # Root ConsumerWidget (MaterialApp, themeMode, routes, MediaQuery clamp)
    ├── cores/
    │   ├── cores.dart                    # Central barrel exporting constants, errors, navigator, shared, utils, app
    │   ├── constants/
    │   │   ├── assets.dart               # Asset path constants (PNGs, SVGs, font family name)
    │   │   ├── constants.dart            # Barrel for constants
    │   │   ├── font_size.dart            # Size, padding, and Duration constants
    │   │   ├── palette.dart              # Color palette constants
    │   │   ├── theme.dart                # Riverpod ThemeModeNotifier + SkeenTheme (lightTheme, darkTheme, legacy theme)
    │   │   └── weights.dart              # FontWeight aliases (w100–w800)
    │   ├── errors/
    │   │   ├── error.dart                # Barrel for error types (unused)
    │   │   ├── failure.dart              # Abstract Failure base class (unused)
    │   │   ├── base_failures.dart        # BaseFailures & SocketFailures (unused)
    │   │   └── error_text.dart           # Network/server error strings (unused)
    │   ├── navigator/
    │   │   ├── navigator.dart            # Barrel for routing helpers
    │   │   ├── app_router.dart           # Global navigatorKey + goTo, go, goReplace, clearPath, goBack helpers
    │   │   ├── route_generator.dart      # Named route switch (SplashView, NavBarView, SkincareGoalsView, TrackProductView)
    │   │   └── error_route.dart          # Fallback 404 route widget
    │   ├── shared/
    │   │   ├── shared.dart               # Barrel for shared widgets (note: omits app_bar.dart)
    │   │   ├── app_bar.dart              # CustomAppBar widget with back button (used by TrackProductView)
    │   │   ├── app_bar_widget.dart       # AppBarWidget custom header (used by SkincareGoalsView)
    │   │   ├── app_state.dart            # Generic AppState<T> / StateStatus wrapper (unused)
    │   │   ├── buttons.dart              # Button widget with multiple named constructors
    │   │   ├── calendar_dropdown.dart    # Expandable CalendarDatePicker dropdown
    │   │   ├── dropdown_widget.dart      # Expandable string list dropdown
    │   │   ├── image_widget.dart         # Asset/network PNG & SVG image renderer
    │   │   ├── loading_widget.dart       # Double-bounce loading dialog (only used by unused StateListener)
    │   │   ├── scaffold_widget.dart      # BaseScaffold wrapper with SafeArea & optional SingleChildScrollView
    │   │   ├── shimmer_effect.dart       # Shimmer animation widget (unused)
    │   │   ├── text_field_widget.dart    # TextFormField wrapper + dead password strength validator UI
    │   │   └── text_widget.dart          # TextWidget & RichTextWidget using Poppins + responsive sizer
    │   └── utils/
    │       ├── utils.dart                # Barrel for utils
    │       ├── app_icons_service.dart    # Unused MethodChannel ('com.skeen.hack/app_icon') for dynamic app icon
    │       ├── extensions.dart           # Widget list/padding extensions + unused string/auth validators
    │       ├── logger.dart               # Debug-only ANSI color logger (AppLogger)
    │       ├── notification_service.dart # LocalNotificationService wrapping flutter_local_notifications & timezone
    │       ├── notifier_helper.dart      # Riverpod Notifier mixin for AppState<T> (unused)
    │       ├── providers.dart            # Empty 0-byte file
    │       ├── session_manager.dart      # Hive box ('local_cache') persistence + dead medical history methods
    │       ├── setup.dart                # App startup initialization (Hive, notifications, SVG precache, portrait lock)
    │       ├── sizer.dart                # Responsive .h/.w/.sp/verticalSpace/horizontalSpace extensions
    │       ├── state_listener.dart       # Riverpod listener for AppState<T> (unused)
    │       ├── svg_precache.dart         # Empty svgPrecacheImage() + broken/unused preCacheAssetImages()
    │       └── toast.dart                # Overlay-based Toast notifications
    └── features/
        ├── features.dart                 # Barrel exporting active features
        ├── splash/
        │   ├── splash_view.dart          # Animated typing splash screen ('Skeen') that navigates to NavBarView
        │   └── splash.dart               # Dead duplicate of SplashView (entirely commented out)
        ├── nav_bar/
        │   ├── nav_bar.dart              # Barrel for bottom nav bar
        │   ├── nav_bar_notifier.dart     # Riverpod Notifier<int> holding selected tab index
        │   └── nav_bar_view.dart         # Root 2-tab shell ("Today" -> DailyLogView, "Shelf" -> TrackProductView)
        ├── daily_log/
        │   └── presentation/daily_log_view.dart  # Placeholder "Today" tab screen
        ├── notifications/
        │   ├── notifications.dart        # Barrel for notification helpers
        │   ├── notification_id.dart      # NotificationIds.generate() helper for routine notifications
        │   └── notification_content.dart # NotificationContent title/body formatting
        ├── track_product/
        │   ├── track_product.dart        # Barrel for track_product presentation
        │   ├── domain/
        │   │   ├── entities/expiry_reminder.dart     # ExpiryReminder enum (1w, 2w, 1m before)
        │   │   ├── models/skincare_product.dart      # SkinCareProduct model + JSON serialization
        │   │   ├── models/product_state.dart         # Unused ProductState class
        │   │   ├── models/validation_result.dart     # Unused ValidationResult class
        │   │   └── repository/product_repo.dart      # Unused abstract ProductRepository
        │   ├── application/
        │   │   ├── application.dart                  # Empty 0-byte file
        │   │   └── services/
        │   │       ├── date_service.dart             # Unused DateService
        │   │       └── validation_service.dart       # Unused ValidationService
        │   └── presentation/
        │       ├── presentation.dart                 # Empty 0-byte file
        │       ├── notifiers/skin_product_notifier.dart  # ProductNotifier (Hive persistence + expiry notifications)
        │       └── ui/
        │           ├── views/track_product_view.dart # Shelf product list + FAB to add product
        │           └── components/add_product_bm.dart # Modal bottom sheet to add a product & expiry reminder
        └── skincare_goals/
            ├── skincare_goals.dart                   # Barrel for skincare_goals
            ├── data/model/
            │   ├── skin_goal.dart                    # Goal model
            │   └── skin_goals_state.dart             # Part of skin_goals_notifier.dart (SkinGoalsState)
            └── presentation/
                ├── notifier/
                │   ├── set_goal_tab_bar_position.dart # Animated pill tab bar offset state
                │   ├── set_skin_goal_notifier.dart    # Form state + routine notification scheduling
                │   ├── set_skin_goal_state.dart       # Part of set_skin_goal_notifier.dart (SkinGoalState)
                │   ├── skin_goal_bottom_sheet_notifier.dart # Page index for goal/reminder bottom sheet
                │   └── skin_goals_notifier.dart       # Persisted list of health goals & routines
                ├── views/
                │   ├── skincare_goals_view.dart       # Goals & routines list view
                │   ├── set_skin_goal.dart             # Goal/routine creation page in bottom sheet
                │   └── set_goal_reminder.dart         # Days & times reminder picker page
                └── widgets/
                    ├── category_button.dart           # Health / Routine toggle chip
                    ├── goal_content.dart              # Checklist of skin health goals
                    ├── goal_item.dart                 # Single checkbox goal item
                    ├── goal_tab_bar.dart              # Animated 2-segment tab bar
                    ├── routine_content.dart           # Routine name, frequency, start date, reminder fields
                    ├── set_your_goals_bs.dart         # 2-page bottom sheet container
                    └── skin_goal_list_item.dart       # Goal/routine card with delete menu
```

---

## 2. Build and Analyzer Errors

### `flutter pub get`
- **Status:** Succeeded (exit code `0`).
- **Notes:** 44 packages have newer versions incompatible with current constraints (e.g. `flutter_local_notifications 17.2.4` vs `23.0.4`, `flutter_riverpod 2.6.1` vs `3.5.0`, `permission_handler 11.3.1` vs `13.0.2`, `timezone 0.9.4` vs `0.11.2`, `flutter_lints 5.0.0` vs `6.0.0`).

### `flutter analyze`
- **Status:** Exit code `1` — **33 issues found** (**0 errors, 1 warning, 32 info**).

#### Warning (1)
1. `lib/cores/shared/dropdown_widget.dart:66:10` — `unused_element_parameter`:
   `warning - A value for optional parameter 'tapped' isn't ever given. Try removing the unused parameter`

#### Info (32)
- **Unnecessary import (1):**
  - `lib/features/nav_bar/nav_bar_view.dart:3:8` — `unnecessary_import`:
    `The import of 'package:skeen/features/daily_log/presentation/daily_log_view.dart' is unnecessary because all of the used elements are also provided by the import of 'package:skeen/features/features.dart'.`
- **Deprecated `androidAllowWhileIdle` (3):**
  - `lib/cores/utils/notification_service.dart:133:9` — `deprecated_member_use`: `'androidAllowWhileIdle' is deprecated and shouldn't be used. Deprecated in favor of the androidScheduleMode parameter.`
  - `lib/cores/utils/notification_service.dart:168:9` — `deprecated_member_use`: same
  - `lib/cores/utils/notification_service.dart:201:9` — `deprecated_member_use`: same
- **Deprecated `Color.withOpacity` (12):**
  - `lib/cores/constants/palette.dart:7:39`
  - `lib/cores/shared/dropdown_widget.dart:150:54`, `166:48`
  - `lib/cores/shared/loading_widget.dart:92:34`
  - `lib/cores/shared/text_field_widget.dart:263:36`, `264:27`
  - `lib/features/nav_bar/nav_bar_view.dart:34:43`
  - `lib/features/skincare_goals/presentation/widgets/category_button.dart:25:33`, `43:61`
  - `lib/features/skincare_goals/presentation/widgets/goal_tab_bar.dart:20:39`, `51:48`, `65:48`
- **Deprecated `ColorScheme.background` & `AppBarTheme.color` (4):**
  - `lib/cores/constants/theme.dart:49:7` (`'background' is deprecated... Use surface instead.`)
  - `lib/cores/constants/theme.dart:53:7` (`'color' is deprecated... Use backgroundColor instead.`)
  - `lib/cores/constants/theme.dart:102:7` (`'background' is deprecated... Use surface instead.`)
  - `lib/cores/constants/theme.dart:106:7` (`'color' is deprecated... Use backgroundColor instead.`)
- **Deprecated `package:flutter/material.dart` / `package:flutter/cupertino.dart` imports in Flutter 3.50.1 (12):**
  - `lib/cores/cores.dart:4:1` (`package:flutter/material.dart`)
  - `lib/cores/navigator/app_router.dart:3:1` (`package:flutter/cupertino.dart`)
  - `lib/cores/navigator/route_generator.dart:3:1` (`package:flutter/cupertino.dart`)
  - `lib/cores/shared/app_bar.dart:1:1` (`package:flutter/cupertino.dart`)
  - `lib/cores/shared/app_bar_widget.dart:1:1` (`package:flutter/cupertino.dart`)
  - `lib/cores/shared/shimmer_effect.dart:1:1` (`package:flutter/material.dart`)
  - `lib/cores/shared/text_widget.dart:2:1` (`package:flutter/material.dart`)
  - `lib/features/daily_log/presentation/daily_log_view.dart:1:1` (`package:flutter/cupertino.dart`)
  - `lib/features/skincare_goals/presentation/views/set_goal_reminder.dart:1:1` (`package:flutter/cupertino.dart`)
  - `lib/features/skincare_goals/presentation/widgets/skin_goal_list_item.dart:1:1` (`package:flutter/cupertino.dart`)
  - `lib/features/track_product/presentation/ui/views/track_product_view.dart:1:1` (`package:flutter/cupertino.dart`)
  - `lib/features/track_product/track_product.dart:4:1` (`package:flutter/material.dart`)

### `flutter build apk --debug`
- **Status:** Succeeded (exit code `0`) — built `build\app\outputs\flutter-apk\app-debug.apk` in 49.3s.
- **Build Warning (stderr):**
  ```text
  WARNING: Your Android app project: app located at: C:\Users\ameer\Projects\AM-PM\android\app\build.gradle
  applies the Kotlin Gradle Plugin, which will cause build failures in future versions of Flutter.
  Please migrate your app to Built-in Kotlin using this guide: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers
  ```

---

## 3. Leftover Code That Does Not Fit the App

While the previous tool (`a978be4`) deleted the bulk of `auth/`, `chat_bot/`, `home/`, `medical_history/`, `onboarding/`, `scan_products/`, `settings/`, `ios/`, `firebase_options.dart`, `google-services.json`, `firebase.json`, and `.env`, the following leftovers remain:

- **Firebase / Gemini / Google Sign-In / Hardcoded API keys:**
  - No active Firebase, Gemini, or Google Sign-In Dart packages or API keys remain in `lib/` or `pubspec.yaml`.
  - Leftover Google Sign-In asset & constant: `assets/svgs/google.svg` and `Assets.google` (`lib/cores/constants/assets.dart:35`).
- **Auth / Password validation remnants:**
  - `lib/cores/shared/text_field_widget.dart` (lines 13–16, 42–45, 65–190, 193–285): `isPassword`, `shouldShowPasswordValidator`, `onPasswordValidityChanged`, `_passwordValidator`, `suffixWidget`, `_PasswordValidatorWidget`, and `_ChipTile` (uses `Assets.eye`, `Assets.eyeClose`, `Assets.cancel`, `Assets.check`).
  - `lib/cores/utils/extensions.dart` (lines 103–183): `ValidatingExtensions` (`validateAnyField`, `validatePhoneNumber`, `validateFullName`, `validateEmail`, `validatePassword`) — never called anywhere.
  - `lib/cores/utils/extensions.dart` (lines 58–100): `NameInitials` (`initials`, `toTitleCase`) — leftover from user profile/avatar display, never called anywhere.
- **Medical history remnants:**
  - `lib/cores/utils/session_manager.dart`: `const medicalHistoryKey = "medical_history"` (line 8), `storeMedicalHistory()` (lines 100–108), and `getMedicalHistory()` (lines 110–121).
  - `assets/svgs/medical_history.svg` and `Assets.medicalHistory` (`lib/cores/constants/assets.dart:44`, referenced in `lib/cores/utils/svg_precache.dart:27`).
- **Onboarding remnants:**
  - `assets/svgs/onb_1.svg`, `assets/svgs/onb_2.svg`, `assets/svgs/onb_3.svg`, and `Assets.onboarding1` / `onboarding2` / `onboarding3` (`lib/cores/constants/assets.dart:37-39`, referenced in `lib/cores/utils/svg_precache.dart:24-26`).
- **Camera / Image scanner remnants:**
  - `assets/svgs/camera.svg`, `assets/svgs/gallery.svg`, `assets/svgs/scan_barcode.svg`, and `Assets.camera` / `gallery` / `scanBarcode` (`lib/cores/constants/assets.dart:50,55-56`).
  - `lib/features/track_product/presentation/ui/views/track_product_view.dart:15`: `static const String route = 'scan_product';` (leftover scanner route string).
- **AI / Chat bot remnants:**
  - `assets/svgs/chat_box.svg`, `assets/svgs/send_icon.svg`, and `Assets.chatBot` / `sendIcon` (`lib/cores/constants/assets.dart:47,61`).
- **Remote API / Network / Server remnants:**
  - `lib/cores/shared/image_widget.dart`: `_ImageType.svgNetwork`, `_ImageType.pngNetwork`, `Image.network`, `SvgPicture.network`, and `res.cloudinary.com` regex detection (lines 42–99).
  - `lib/cores/errors/error_text.dart`: network/server error strings (`noInternet`, `timeOutError`, `unableToConnect`, `somethingWentWrongFromOurEnd`).
  - `lib/cores/errors/base_failures.dart`: `SocketFailures` and `BaseFailures`.
  - `lib/features/nav_bar/nav_bar_view.dart` (lines 101–120): commented-out `RecommendationService` from deleted Home/Recommendations feature.
- **Removed Settings / Home feature remnants:**
  - `lib/cores/utils/app_icons_service.dart`: `AppIconService` using `MethodChannel('com.skeen.hack/app_icon')` for deleted Settings dynamic icon feature (not implemented on Android side).
  - `assets/pngs/ic_launcher.png`, `ic_launcher_black.png`, `ic_launcher_white.png`, all 17 product/tips PNGs, and `assets/svgs/home.svg`, `gear.svg`, `lotus.svg`.
- **iOS / Non-Android platform remnants:**
  - `ios/` directory was already removed in `a978be4`, but:
  - `.metadata` still lists `ios`, `linux`, `macos`, `web`, `windows` platforms and `ios/Runner.xcodeproj/project.pbxproj`.
  - `lib/cores/navigator/app_router.dart` & `route_generator.dart` check `Platform.isIOS` / `kIsWeb` and return `CupertinoPageRoute`.
  - `lib/cores/utils/notification_service.dart` includes `DarwinInitializationSettings`, `DarwinNotificationDetails`, and `_requestPermissionsOnIOS()` (kept as-is per Step 2 instruction not to rewrite notification logic).

---

## 4. Unused Files, Unused Packages, Unused Assets, and Stale Build Folders

### Unused Dart Files in `lib/`
| File | Reason Unused |
|---|---|
| `lib/features/splash/splash.dart` | 121 lines, 100% commented-out duplicate of `splash_view.dart`. |
| `lib/cores/utils/providers.dart` | Empty (0 bytes). |
| `lib/cores/utils/app_icons_service.dart` | Unexported, never referenced; dead dynamic app-icon MethodChannel. |
| `lib/cores/utils/notifier_helper.dart` | Mixin for `AppState<T>`; zero usages anywhere. |
| `lib/cores/utils/state_listener.dart` | Listener for `AppState<T>`; zero usages anywhere. |
| `lib/cores/utils/svg_precache.dart` | `svgPrecacheImage()` loops over empty `[]`; `preCacheAssetImages()` is uncalled and broken (passes `.svg` paths to `AssetImage`). |
| `lib/cores/shared/app_state.dart` | Only referenced by unused `notifier_helper.dart` and `state_listener.dart`. |
| `lib/cores/shared/loading_widget.dart` | Only referenced by unused `state_listener.dart`. |
| `lib/cores/shared/shimmer_effect.dart` | Zero usages anywhere. |
| `lib/cores/errors/error.dart`, `failure.dart`, `base_failures.dart`, `error_text.dart` | Only referenced by unused `app_state.dart` / `notifier_helper.dart`; network/server error types for offline app. |
| `lib/features/track_product/application/application.dart` | Empty (0 bytes). |
| `lib/features/track_product/presentation/presentation.dart` | Empty (0 bytes). |
| `lib/features/track_product/domain/repository/product_repo.dart` | Abstract class never implemented or referenced. |
| `lib/features/track_product/domain/models/product_state.dart` | Unused state class (`ProductNotifier` holds `List<SkinCareProduct>` directly). |
| `lib/features/track_product/domain/models/validation_result.dart` | Only used by unused `date_service.dart` and `validation_service.dart`. |
| `lib/features/track_product/application/services/date_service.dart` | Never instantiated or referenced (`add_product_bm.dart` has inline helpers). |
| `lib/features/track_product/application/services/validation_service.dart` | Never instantiated or referenced (`add_product_bm.dart` validates inline). |

### Unused / Notable Packages in `pubspec.yaml`
| Package | Status |
|---|---|
| `flutter_riverpod: ^2.6.1` | Used — **keep** |
| `hive_flutter: ^1.1.0` | Used — **keep** |
| `flutter_local_notifications: ^17.2.4` | Used — **keep** |
| `timezone: ^0.9.4` | Used — **keep** |
| `intl: ^0.20.2` | Used (`calendar_dropdown.dart`, `track_product_view.dart`) — **keep** |
| `flutter_svg: ^2.0.17` | Used (`image_widget.dart`) — **keep** |
| `permission_handler: ^11.3.1` | Currently **unimported** in `lib/`, but explicitly required to **keep** by project spec |
| `cupertino_icons: ^1.0.8` | Used (`CupertinoIcons.back`, `CupertinoIcons.clock`, `CupertinoIcons.delete` in 6 files) — **keep** (or replace icons with Material icons, keeping is safer) |

### Unused Assets in `assets/`
- **`assets/pngs/` (ALL 20 files unused):**
  - `beauty_sleep.png`, `bentonite_clay.png`, `exfoliation.png`, `hands_off.png`, `healthy_food.png`, `man_drinking.png`, `night_skincare.png`, `skincare_oil.png`, `woman_sun.png`
  - `CeraVe_Facial_ Moisturising_ Cream_with_ SPF.png`, `Cerave_Hydrating_ Cleanser.png`, `Cerave_SA_ Smoothing_ Cream.png`, `Crave_SA_ Smoothing_ cleanser.png`, `Dr. Rashel_3_in_1_ facial_serum _set.png`, `NIVEA_Perfect_ and_Radiant_ Luminous_360 Anti_Dark Mark.png`, `Nivea_Perfect _and_ Radiant_Body_ Lotion.png`, `Tiam_Snail& Azulene_Water_ Essence.png`
  - `ic_launcher.png`, `ic_launcher_black.png`, `ic_launcher_white.png`
- **`assets/svgs/` (21 of 24 files unused by active features):**
  - **Actively used (3):** `log.svg` (Today tab), `flower.svg` (Shelf tab), `bell.svg` (used in `AppBarWidget` spacer in `SkincareGoalsView`).
  - **Unused / leftover feature SVGs (21):** `onb_1.svg`, `onb_2.svg`, `onb_3.svg`, `medical_history.svg`, `google.svg`, `camera.svg`, `gallery.svg`, `scan_barcode.svg`, `chat_box.svg`, `send_icon.svg`, `home.svg`, `gear.svg`, `lotus.svg`, `arrow_left.svg`, `add.svg`, `check_selected.svg`, `check_unselected.svg`, plus `eye.svg`, `eye_close.svg`, `cancel.svg`, `check.svg` (only referenced by unused password UI in `TextFieldWidget`).
- **`assets/fonts/Poppins/` (9 undeclared italic TTFs):**
  - `Poppins-ThinItalic.ttf`, `Poppins-ExtraLightItalic.ttf`, `Poppins-LightItalic.ttf`, `Poppins-Italic.ttf`, `Poppins-MediumItalic.ttf`, `Poppins-SemiBoldItalic.ttf`, `Poppins-BoldItalic.ttf`, `Poppins-ExtraBoldItalic.ttf`, `Poppins-BlackItalic.ttf` are present on disk but not listed in `pubspec.yaml`.

### Stale Build / Tooling Folders
- `build/` (untracked build outputs — cleaned via `flutter clean`)
- `.dart_tool/` (generated cache — refreshed via `flutter clean && flutter pub get`)
- `android/.gradle/` and `android/.kotlin/sessions/` (Gradle/Kotlin build caches)
- `android/app/src/main/java/io/flutter/plugins/` (generated `GeneratedPluginRegistrant.java`, gitignored)
- `.vscode/settings.json` points to non-existent `.fvm/versions/3.24.0`

---

## 5. Version and Configuration Problems

| Component | Current Value | Issue / Notes |
|---|---|---|
| **Flutter / Dart SDK** | Installed: Flutter `3.50.1` / Dart `3.14.0`; `pubspec.yaml`: `sdk: ">=3.5.0 <4.0.0"` | Constraint works, though `.vscode/settings.json` still pins `.fvm/versions/3.24.0` and Flutter 3.50.1 flags `flutter/material.dart` & `flutter/cupertino.dart` imports as deprecated infos. |
| **Gradle Wrapper** | `gradle-9.5.0-all.zip` (`android/gradle/wrapper/gradle-wrapper.properties`) | Works with AGP 9.3.1, modern version. |
| **Android Gradle Plugin (AGP)** | `9.3.1` (`android/settings.gradle`) | Builds cleanly, but `android/gradle.properties` disables `android.builtInKotlin=false` and `android.newDsl=false` as legacy migrator flags. |
| **Kotlin Gradle Plugin** | `2.4.20` (`android/settings.gradle`) + `id "kotlin-android"` in `android/app/build.gradle` | Triggers Flutter build warning: *"applies the Kotlin Gradle Plugin, which will cause build failures in future versions of Flutter. Please migrate your app to Built-in Kotlin."* |
| **Java / JDK** | `JavaVersion.VERSION_17`, `jvmTarget = '17'`, plus `org.gradle.java.home=C:/src/jdk-17` in `android/gradle.properties` | **Problem:** Hardcoding `org.gradle.java.home=C:/src/jdk-17` in tracked `android/gradle.properties` makes builds non-portable across machines/CI (though present on this machine). |
| **Core Library Desugaring** | Enabled (`coreLibraryDesugaringEnabled true` + `com.android.tools:desugar_jdk_libs:2.1.4`) | Properly configured and required by `flutter_local_notifications`. |
| **Android ProGuard rules** | `android/app/proguard-rules.pro` | References obsolete `com.skeen.hack.BuildConfig` instead of `com.example.am_pm.BuildConfig`. |
| **Android `minSdkVersion` / `compileSdk`** | `flutter.minSdkVersion`, `flutter.compileSdkVersion`, `flutter.targetSdkVersion` | Uses deprecated Groovy property name `minSdkVersion = ...` instead of `minSdk = ...`. |
| **Android Manifest Permissions** | Only `INTERNET` in `debug/` and `profile/`; **none** in `main/AndroidManifest.xml` | Missing notification permissions (`POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`) and `flutter_local_notifications` broadcast receivers (detailed in Section 6). |
| **App Label** | `android:label="AM-PM"` in `AndroidManifest.xml` | Should be `"AM/PM"`. |
| **Dependencies** | `flutter_local_notifications: ^17.2.4`, `timezone: ^0.9.4`, `permission_handler: ^11.3.1`, `flutter_riverpod: ^2.6.1`, `flutter_lints: ^5.0.0` | Older major versions relative to Flutter 3.50.1 ecosystem, causing `androidAllowWhileIdle` deprecation infos (kept as-is for now; notification rewrite deferred). |

---

## 6. Bugs in the Notification Code

*(Per instructions, notification logic is NOT rewritten in this task — all bugs are documented here for a dedicated fix later.)*

1. **Device timezone is never resolved (`lib/cores/utils/notification_service.dart:23-24`):**
   - `initializeNotifications()` executes:
     ```dart
     tz.initializeTimeZones();
     tz.setLocalLocation(tz.local);
     ```
   - Passing `tz.local` back to `tz.setLocalLocation(...)` is a complete no-op; `tz.local` remains `UTC`. Every `tz.TZDateTime.from(scheduledTime, tz.local)` schedules reminders in UTC rather than the phone's local timezone (off by the user's UTC offset, e.g., +8 hours). Requires resolving the IANA timezone (e.g., via `flutter_timezone`) and calling `tz.setLocalLocation(tz.getLocation(tzName))`.

2. **`cancelAllNotifications()` wipes all other reminders (`lib/features/skincare_goals/presentation/notifier/set_skin_goal_notifier.dart:152`):**
   - `_scheduleNotifications()` starts by calling `await _notificationService.cancelAllNotifications();`.
   - Saving a single skincare routine deletes **every** scheduled notification in the entire app — wiping out all other saved routines AND all product expiry reminders from `ProductNotifier`.

3. **Cancelling and scheduling product reminders by list index (`lib/features/track_product/presentation/notifiers/skin_product_notifier.dart:51,99`):**
   - `addProduct()` schedules the expiry notification using `state.length - 1` (the item's transient list index) as its notification ID.
   - `deleteProduct(int index)` cancels `cancelNotificationById(index)`.
   - After deleting an earlier item, all subsequent products shift down by 1 index, so future deletions cancel the **wrong** notification ID (leaving orphaned reminders firing forever), and newly added products reuse an existing index and silently **overwrite** another product's notification.
   - Furthermore, product IDs (`0, 1, 2, ...`) collide with `NotificationIds.generate(category: SkinGoalCategory.health, timeIndex: 0..)` (`0, 1, 2, ...`).

4. **Deprecated scheduling flag `androidAllowWhileIdle` (`lib/cores/utils/notification_service.dart:133,168,201`):**
   - `scheduleDailyNotification`, `scheduleWeeklyNotification`, and `scheduleMonthlyNotification` pass the deprecated `androidAllowWhileIdle: true` instead of `androidScheduleMode`.
   - Meanwhile, `scheduleReminderBefore` (line 237) uses `AndroidScheduleMode.exactAllowWhileIdle`, which will throw `PlatformException(exact_alarms_not_permitted)` on Android 12+ (API 31+) without exact alarm permission.

5. **Missing Android manifest permissions and broadcast receivers (`android/app/src/main/AndroidManifest.xml`):**
   - Missing `<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>` (required on Android 13+ / API 33+).
   - Missing `<uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>` (or `USE_EXACT_ALARM` for Android 12+ exact alarms).
   - Missing `<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>` (needed to restore scheduled alarms after device reboot).
   - Missing required `flutter_local_notifications` receivers inside `<application>`:
     - `com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver`
     - `com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver` (with `BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`, and `QUICKBOOT_POWERON` intent filters).

6. **Additional notification bugs found:**
   - **Duplicate unawaited initialization:** `LocalNotificationService()` calls `initializeNotifications()` unawaited in its constructor (`notification_service.dart:19-21`), `Setup.run()` creates a throwaway instance to await it (`setup.dart:12`), and `notificationServiceProvider` constructs a second instance whose initialization can race with scheduling.
   - **Permissions never requested:** `LocalNotificationService.requestPermissions()` is defined but never called anywhere in the app.
   - **Weekly day-of-week off-by-one bug:** `set_goal_reminder.dart:6` indexes days as `0 = Sun, 1 = Mon, ..., 6 = Sat`, whereas `set_skin_goal_notifier.dart:186` uses `weekday + 1 - scheduledTime.weekday` assuming `1 = Mon .. 7 = Sun` — shifting every selected day by 1 day.
   - **Past-time daily schedule:** `set_skin_goal_notifier.dart:158-164` builds `scheduledTime` for today without advancing to tomorrow if the chosen `TimeOfDay` is already in the past.
   - **Routine ID collisions & leaked notifications on delete:** `NotificationIds.generate` (`notification_id.dart`) has no per-routine ID (multiple routines collide), and `SkinGoalsNotifier.deleteRoutine()` (`skin_goals_notifier.dart:91-114`) never cancels the deleted routine's notifications.
   - **Placeholder notification channel in `showSimpleNotification`:** `notification_service.dart:100-101` uses `'your channel id'`, `'your channel name'`, `'your channel description'`.

---

## 7. Every Place "skeen" or "Skeen" Appears

### File Names
- `lib/app/skeen_app.dart`

### Package Name (`pubspec.yaml`)
- `pubspec.yaml:1` — `name: skeen`

### Class Names
- `lib/app/skeen_app.dart:5,6` — `class SkeenApp`, `const SkeenApp({super.key});`
- `lib/main.dart:6` — `const SkeenApp()`
- `lib/cores/constants/theme.dart:41` — `class SkeenTheme`
- `lib/app/skeen_app.dart:18,19` — `SkeenTheme.lightTheme`, `SkeenTheme.darkTheme`

### Package Imports & Exports (44 files, 61 lines)
- `lib/app/app.dart:1` — `export 'skeen_app.dart';`
- `lib/app/skeen_app.dart:2,3`
- `lib/cores/constants/font_size.dart:1`
- `lib/cores/constants/palette.dart:1`
- `lib/cores/constants/theme.dart:2`
- `lib/cores/cores.dart:5` (`export 'package:skeen/app/app.dart';`)
- `lib/cores/errors/base_failures.dart:1`
- `lib/cores/errors/failure.dart:1`
- `lib/cores/navigator/app_router.dart:5`
- `lib/cores/navigator/error_route.dart:1`
- `lib/cores/navigator/route_generator.dart:5,7`
- `lib/cores/shared/app_bar_widget.dart:2`
- `lib/cores/shared/app_state.dart:1`
- `lib/cores/shared/buttons.dart:1`
- `lib/cores/shared/calendar_dropdown.dart:2`
- `lib/cores/shared/dropdown_widget.dart:1`
- `lib/cores/shared/image_widget.dart:2`
- `lib/cores/shared/loading_widget.dart:1`
- `lib/cores/shared/scaffold_widget.dart:1`
- `lib/cores/shared/text_field_widget.dart:2`
- `lib/cores/shared/text_widget.dart:3`
- `lib/cores/utils/app_icons_service.dart:2`
- `lib/cores/utils/extensions.dart:1`
- `lib/cores/utils/notification_service.dart:5,6`
- `lib/cores/utils/notifier_helper.dart:2`
- `lib/cores/utils/session_manager.dart:5`
- `lib/cores/utils/setup.dart:3`
- `lib/cores/utils/sizer.dart:3`
- `lib/cores/utils/state_listener.dart:2`
- `lib/cores/utils/svg_precache.dart:2`
- `lib/cores/utils/toast.dart:1`
- `lib/features/daily_log/presentation/daily_log_view.dart:3`
- `lib/features/nav_bar/nav_bar_view.dart:2,3,4`
- `lib/features/notifications/notification_id.dart:1`
- `lib/features/skincare_goals/presentation/notifier/set_goal_tab_bar_position.dart:2`
- `lib/features/skincare_goals/presentation/notifier/set_skin_goal_notifier.dart:4,5`
- `lib/features/skincare_goals/presentation/notifier/skin_goals_notifier.dart:2,3`
- `lib/features/skincare_goals/presentation/views/set_goal_reminder.dart:3,4`
- `lib/features/skincare_goals/presentation/views/set_skin_goal.dart:2,3`
- `lib/features/skincare_goals/presentation/views/skincare_goals_view.dart:2,3`
- `lib/features/skincare_goals/presentation/widgets/category_button.dart:2`
- `lib/features/skincare_goals/presentation/widgets/goal_content.dart:2,3`
- `lib/features/skincare_goals/presentation/widgets/goal_item.dart:1`
- `lib/features/skincare_goals/presentation/widgets/goal_tab_bar.dart:2`
- `lib/features/skincare_goals/presentation/widgets/routine_content.dart:2,3`
- `lib/features/skincare_goals/presentation/widgets/set_your_goals_bs.dart:1,2`
- `lib/features/skincare_goals/presentation/widgets/skin_goal_list_item.dart:3`
- `lib/features/splash/splash.dart:4` (commented out)
- `lib/features/splash/splash_view.dart:4,5`
- `lib/features/track_product/domain/repository/product_repo.dart:1`
- `lib/features/track_product/presentation/notifiers/skin_product_notifier.dart:2,3`
- `lib/features/track_product/presentation/ui/components/add_product_bm.dart:2,3,4`
- `lib/features/track_product/presentation/ui/views/track_product_view.dart:4,5,6,7`
- `lib/main.dart:2`

### Visible Strings, MethodChannels, and Android Config
- `lib/app/skeen_app.dart:13` — `title: 'Skeen',`
- `lib/features/splash/splash_view.dart:21` — `String traqa = 'Skeen';`
- `lib/cores/utils/app_icons_service.dart:5` — `MethodChannel('com.skeen.hack/app_icon')`
- `android/app/proguard-rules.pro:2,3` — `-keep class com.skeen.hack.BuildConfig`, `-keepclassmembers class com.skeen.hack.BuildConfig`

### Comments
- `lib/features/splash/splash.dart:4,20,29,42` — commented-out `package:skeen/...` and `String skeen = 'Skeen';`

### Notification Channels & Storage Keys (for Step 3 AM/PM alignment)
- None currently contain the word `skeen`, though generic/placeholder names exist to be namespaced to `am_pm` in Step 3:
  - Notification channels (`lib/cores/utils/notification_service.dart`):
    - `'skincare_routine_channel'` / `'Skincare Routines'` (lines 51–52)
    - `'your channel id'` / `'your channel name'` / `'your channel description'` (lines 100–101)
    - `'reminder_notification_channel'` / `'Reminder Notifications'` (lines 231–232)
  - Storage keys:
    - `localCacheBox = "local_cache"` (`lib/cores/utils/session_manager.dart:7`)
    - `themeStorageKey = 'app_theme_mode'` (`lib/cores/constants/theme.dart:4`)
    - `_listKey = 'skin_care_products_list'` (`lib/features/track_product/presentation/notifiers/skin_product_notifier.dart:24`)
    - `_key = "skin_goal_state"` (`lib/features/skincare_goals/presentation/notifier/set_skin_goal_notifier.dart:57`)
    - `_key = 'skin_goals_state'` (`lib/features/skincare_goals/presentation/notifier/skin_goals_notifier.dart:23`)
    - `key = "tab_bar_position"` (`lib/features/skincare_goals/presentation/notifier/set_goal_tab_bar_position.dart:12`)

### Assets, README, and Test Files
- **Assets:** No SVG or PNG asset file name or embedded text contains `"skeen"` or `"Skeen"` (inspected `ic_launcher.png` and Android `mipmap-*/ic_launcher.png` — white droplet on mauve with no text; grepped all SVGs for `skeen` and `<text` — zero matches).
- **README.md:** Does not currently exist in the repository (will be created in Step 3 with the AM/PM title and the credit line `"Started from the open-source project skeen by emeleonufavour."`).
- **Test files:** No `test/` directory exists in the repository.

---

## Result

### Commits Created
1. `1bd06cc` — `snapshot before cleanup` (Step 0 safety snapshot)
2. `a73be9e` — `remove unused code` (Step 2 cleanup + initial `ANALYSIS_REPORT.md`)
3. `52571be` — `rename to AM/PM` (Step 3 full rename + `README.md`)

### What Was Deleted (Step 2)
- **Unused Dart files (19 files):**
  - `lib/features/splash/splash.dart`
  - `lib/cores/utils/providers.dart`, `app_icons_service.dart`, `notifier_helper.dart`, `state_listener.dart`, `svg_precache.dart`
  - `lib/cores/shared/app_state.dart`, `loading_widget.dart`, `shimmer_effect.dart`
  - `lib/cores/errors/` (`error.dart`, `failure.dart`, `base_failures.dart`, `error_text.dart`)
  - `lib/features/track_product/application/` (`application.dart`, `services/date_service.dart`, `services/validation_service.dart`)
  - `lib/features/track_product/presentation/presentation.dart`
  - `lib/features/track_product/domain/repository/product_repo.dart`, `domain/models/product_state.dart`, `domain/models/validation_result.dart`
- **Unused assets (50 files):**
  - Entire `assets/pngs/` directory (20 unused PNG files) and removed `- assets/pngs/` from `pubspec.yaml`
  - 21 unused SVGs in `assets/svgs/` (`onb_1–3`, `medical_history`, `google`, `camera`, `gallery`, `scan_barcode`, `chat_box`, `send_icon`, `home`, `gear`, `lotus`, `arrow_left`, `add`, `check_selected`, `check_unselected`, `eye`, `eye_close`, `cancel`, `check`) — kept `log.svg`, `flower.svg`, `bell.svg`
  - 9 undeclared italic Poppins TTF files in `assets/fonts/Poppins/`
- **Leftover code removed from kept files:**
  - Medical history storage key and methods in `lib/cores/utils/session_manager.dart`
  - Network/Cloudinary image logic in `lib/cores/shared/image_widget.dart`
  - Auth password strength validator UI in `lib/cores/shared/text_field_widget.dart` and unused auth/name extensions in `lib/cores/utils/extensions.dart`
  - Unused `tapped` parameter in `lib/cores/shared/dropdown_widget.dart`
  - iOS/web `CupertinoPageRoute` branching in `lib/cores/navigator/app_router.dart` and `route_generator.dart`
  - Duplicate import and commented-out `RecommendationService` in `lib/features/nav_bar/nav_bar_view.dart`
  - Leftover `'scan_product'` route name in `lib/features/track_product/presentation/ui/views/track_product_view.dart` (changed to `'/track_product'`)
  - Stale FVM path `.fvm/versions/3.24.0` from `.vscode/settings.json`

### What Was Renamed (Step 3)
- **App display name:**
  - `android/app/src/main/AndroidManifest.xml`: `android:label="AM/PM"`
  - `lib/app/am_pm_app.dart`: `MaterialApp.title: 'AM/PM'`
  - `lib/features/splash/splash_view.dart`: splash animated text `'AM/PM'` (variable renamed from `traqa` to `appName`)
- **Package, files, classes, and Android config:**
  - `pubspec.yaml`: `name: am_pm`
  - Renamed `lib/app/skeen_app.dart` → `lib/app/am_pm_app.dart` (`SkeenApp` → `AmPmApp`)
  - `lib/cores/constants/theme.dart`: `SkeenTheme` → `AmPmTheme`
  - Updated all `package:skeen/...` imports/exports across `lib/` → `package:am_pm/...`
  - `android/app/proguard-rules.pro`: `com.skeen.hack.BuildConfig` → `com.example.am_pm.BuildConfig`
  - Verified `android/app/build.gradle` (`namespace` & `applicationId`: `com.example.am_pm`) and `android/app/src/main/kotlin/com/example/am_pm/MainActivity.kt` (`package com.example.am_pm`)
- **Notification channels & storage keys:**
  - `am_pm_routine_channel` (`AM/PM Routines`), `am_pm_general_channel` (`AM/PM Notifications`), `am_pm_expiry_reminder_channel` (`AM/PM Expiry Reminders`)
  - Hive box: `am_pm_local_cache`; keys: `am_pm_theme_mode`, `am_pm_products_list`, `am_pm_skin_goal_state`, `am_pm_skin_goals_state`, `am_pm_tab_bar_position`
- **Documentation:**
  - Created `README.md` titled `# AM/PM` with the attribution line `Started from the open-source project skeen by emeleonufavour.`
- **Assets containing "Skeen":** None found.

### Final Dependency List (`pubspec.yaml`)
- **Runtime (`dependencies`):**
  - `flutter` (SDK)
  - `cupertino_icons: ^1.0.8`
  - `flutter_riverpod: ^2.6.1`
  - `flutter_svg: ^2.0.17`
  - `hive_flutter: ^1.1.0`
  - `permission_handler: ^11.3.1`
  - `intl: ^0.20.2`
  - `flutter_local_notifications: ^17.2.4`
  - `timezone: ^0.9.4`
- **Dev (`dev_dependencies`):**
  - `flutter_test` (SDK)
  - `flutter_lints: ^5.0.0`

### Final Build Toolchain Versions
- **Flutter / Dart:** Flutter `3.50.1` (stable) / Dart `3.14.0` (`sdk: ">=3.5.0 <4.0.0"`)
- **Gradle Wrapper:** `9.5.0` (`gradle-9.5.0-all.zip`)
- **Android Gradle Plugin (AGP):** `9.3.1`
- **Kotlin Gradle Plugin:** `2.4.20` (with `android.builtInKotlin=false` and `android.newDsl=false`)
- **Java / Desugaring:** Java `17` (`jvmTarget = '17'`), `com.android.tools:desugar_jdk_libs:2.1.4`

### Verification Results (Step 4)
- **`flutter clean && flutter pub get`:** Succeeded (exit code `0`).
- **`flutter analyze`:** **0 errors, 0 warnings**, 25 `info` deprecation notices (`withOpacity`, `ColorScheme.background`, `AppBarTheme.color`, `androidAllowWhileIdle`, and Flutter 3.47+ `flutter/material.dart` / `flutter/cupertino.dart` import infos).
- **`flutter build apk --debug`:** Succeeded (`build\app\outputs\flutter-apk\app-debug.apk`).
- **Case-insensitive search (`skeen|firebase|gemini|google_generative_ai` excluding `build/`, `.dart_tool/`, `.git/`):** Only match in project source/docs is `README.md:5` (`Started from the open-source project skeen by emeleonufavour.`), aside from historical audit entries in `ANALYSIS_REPORT.md` itself.
- **Emulator run (`flutter run -d emulator-5554`, Pixel 10 Pro XL / Android 17 API 37):**
  - Installed and launched `com.example.am_pm/.MainActivity` cleanly.
  - Verified Pixel launcher displays the app name **`AM/PM`**.
  - Verified app opens past the splash screen into the two-tab bottom navigation (**`Today`** and **`Shelf`**).
  - Verified adding a test product on **`Shelf`** (name, December 25, 2026 expiry, 1 week before reminder, Save) works and displays the saved product card on the Shelf list.

### Anything Still Broken / Deferred
1. **Notification bugs (intentionally NOT rewritten in this task — see Section 6):**
   - Device timezone is never resolved (`tz.setLocalLocation(tz.local)` leaves timezone at UTC).
   - `SetSkinGoalNotifier._scheduleNotifications()` calls `cancelAllNotifications()`, wiping all other routines and product expiry reminders.
   - `ProductNotifier` schedules/cancels notifications by list index, causing ID drift/orphans on delete and ID collisions with routine notifications.
   - Deprecated `androidAllowWhileIdle: true` flags in `scheduleDailyNotification`, `scheduleWeeklyNotification`, `scheduleMonthlyNotification`.
   - Missing Android manifest notification permissions (`POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`) and `flutter_local_notifications` broadcast receivers (`ScheduledNotificationReceiver`, `ScheduledNotificationBootReceiver`).
   - `LocalNotificationService.requestPermissions()` is never called; duplicate service initialization between `Setup.run()` and `notificationServiceProvider`; weekly weekday off-by-one bug; routine deletion doesn't cancel notifications.
2. **Placeholder / unwired screens:**
   - `DailyLogView` ("Today" tab) is still a placeholder (`"Hold on we are still working on this ✋"`).
   - `SkincareGoalsView` is kept in routes (`RouteGenerator`) but has no navigation trigger from `NavBarView`.
   - `TrackProductView` ("Shelf" tab) renders `CustomAppBar` with a back button despite being a root bottom-nav tab.
3. **Android build/config warnings:**
   - Flutter warns that `android/app/build.gradle` still applies the legacy `kotlin-android` plugin instead of Built-in Kotlin (`android.builtInKotlin=false` / `android.newDsl=false`).
   - `android/gradle.properties` contains a hardcoded local JDK path (`org.gradle.java.home=C:/src/jdk-17`).
   - `.metadata` still lists removed non-Android platforms (`ios`, `linux`, `macos`, `web`, `windows`).
4. **Analyzer info-level deprecations:** 25 `deprecated_member_use` infos remain (mostly Flutter 3.47+ `material.dart`/`cupertino.dart` import infos, `withOpacity`, and `androidAllowWhileIdle`).

