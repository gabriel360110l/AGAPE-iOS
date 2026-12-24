# Status of the iOS port against the plan

The plan is `docs/IOS_PORT.md` in AGAPE-Android3 (27-11-2026, branch `v3/round15`). This file keeps track of what the
iOS app (SwiftUI, iOS 18+, Liquid Glass on iOS 26) already has and what still has to come over from Android.
Route: **A, native Swift/SwiftUI**, as Gabriel asked.

Legend: ✅ done · 🟡 partly · ❌ not yet · ➖ different on iOS on purpose

## Choices that differ from the plan

| Plan | iOS app | Why |
|---|---|---|
| Minimum iOS 17 | iOS 18 | Already chosen in October; iOS 18 runs on the same iPhones (XS/XR and newer). |
| iOS project in the Android repo, folder reference to `app/src/main/assets` | Own repo, `tools/sync_content.py` copies the assets unchanged | Pushing into the Android repo was refused earlier. The content stays one source: never edit `Content/` by hand, always sync. `tools/check_content_schema.py` and the CI job check the synced JSON against the Swift models. |
| GRDB.swift for bible.db and user data | SQLite C API (read-only from the bundle) + JSON in Application Support | No external packages needed so far; can switch later. |
| supabase-swift, GoogleSignIn-iOS | Plain REST + Keychain, Google via the Supabase authorize page | Works without SPM packages. Keys in git-ignored `AGAPE/Supabase.plist` (see `Supabase.example.plist`), same idea as `Secrets.xcconfig`. |
| String Catalog | `Content/strings/{en,nl}.json` converted from strings.xml, plus `ios_{en,nl}.json` for texts only iOS still uses | The language is switched inside the app without a restart, as on Android. |

## Phase 0 and the checklist (plan §9)

| Item | Status |
|---|---|
| Xcode project with app, widget and tests | ✅ |
| Content shared with Android | ✅ via sync (last on 23-12-2026, from PR #303, 465e3c5) |
| Supabase keys out of git, example file committed | ✅ `Supabase.example.plist` |
| All JSON decodes in a Swift test | ✅ `AGAPETests/ContentDecodeTests.swift` (+ `tools/check_content_schema.py` without Xcode) |
| Build and tests in the cloud on a Mac | ✅ `.github/workflows/ios.yml` (GitHub Actions, on iOS 26 with `macos-26` and on iOS 27 with `xcode-27`, both with screenshots of the main pages; `macos-26-intel` runs the tests that need no screens) |
| Info.plist: 120 Hz, export compliance, en/nl | ✅ no ATS exception: every address the app calls is https |
| Privacy manifest | ✅ `AGAPE/PrivacyInfo.xcprivacy` (to re-check once location and more SDKs come in) |
| Location text in Info.plist | ✅ NSLocationWhenInUseUsageDescription, for the sun times |
| Logic tests taken over (calendar, fasting, rosary, sun, timelines) | ✅ calendar, fasting, Coptic readings, sun times, reminder budget, prayer count, rope and Rosary, palette contrast and all four animation timelines |
| Snapshot JSON identical to Android (shared test) | ❌ |
| Sign in with Apple, Google (iOS client), e-mail, delete account | 🟡 code present; Gabriel sets up the Apple capability, the Google iOS client and, for the codes by e-mail, an own mail service and the two templates from `supabase/templates` in the Android repo |
| Notifications within 64, bell as `.caf`, sun times planned ahead | ✅ the 64 budget (ReminderBudgetTests), hours by the sun planned three days ahead; every call goes to the system from a background queue, so the first screen never waits for its notification service; the bell stays a .wav, which iOS accepts |
| Widget via App Group | 🟡 widget exists; App Group optional, added in Xcode by Gabriel |
| Quiet mode rewritten (no Do Not Disturb) | ✅ QuietCounter: dimmed full screen, no status bar, screen on, haptics only (iOS lets no app turn on Focus) |
| `build_sacred_art.py` writes Swift | ✅ tools/sync_sacred_art.py copies the generated art mark for mark into Swift |
| App icon 1024, screenshots, privacy/support URL, TestFlight | 🟡 icon done, the rest needs Gabriel |

## New on Android since the iOS port (October), still to do on iOS

| Android (PR / date) | iOS |
|---|---|
| Quizzes per book in `quizzes/`, `saints.json`, local councils (`local`), calendar articles (`GUIDE`) | ✅ loaders fixed in this round (they would have broken the Church section and the quizzes) |
| Calendar: 15 articles below the days (80cadd2) | ✅ this round |
| Chapter Info: short/long summary, patterns, liturgy (5d534e0, 537f260) | ✅ TextBlocks with its tests |
| Saints section: 458 verified saints, sources (a333a15, 3f0abd0, 3e7aa17) | ✅ |
| Local councils and 12 new Father bios, council→Father links (fa370f4) | ✅ local councils below the ecumenical ones |
| Prayer phases 1–3: Creed per tradition, shared prayer counter, quiet mode, compact Rosary with meditations, configurable prayer rope per tradition (f950d05 … 2a0a774) | ✅ Rosary with meditations, PrayerCount everywhere (rope, Rosary, the counters of the hours, kept for the day), quiet mode for rope and Rosary; Creed per tradition comes with the content |
| Design phase 4: tokens, WCAG AA contrast, real black for prayer, Home day header with three actions (2f5894c) | ✅ contrast (accentInk, PaletteContrastTests), real black, Home day header and three actions; spacing tokens kept as plain values |
| New AGAPE logo and single black opening screen (6d8c557) | ✅ app icon from the new logo; the black opening has since made way for the parchment one below |
| OO: the day's Coptic readings on Home and in the calendar (f00293b) | ✅ with CopticReadingsTests |
| Fade between traditions and languages, text-size slider (353a885) | ✅ text-size slider in Settings; a language change fades the app in, a church change plays its transition |
| Church transitions: Holy Door (CA), double-headed eagle (EO), Staff of Moses (OO) (round 13) | ✅ the shared engraving, light and clock, the art of all three (tools/sync_sacred_art.py), the Holy Door, the eagle and the Staff of Moses, each with its timeline tests |
| Medallion opening per Church, calmer Church transitions, one fold for the reader's bars, a quiz under every chapter (Android a6a99a3) | ✅ EmblemTimeline + AgapeOpening (replaces the dove and the greeting intro), Holy Door keys by the collar, BarGeometry + ReaderBottomBar with the tabs, OpeningTests and BarsTests; screenshots in CI (tools/ci_screenshots.sh) |
| Painted cards of the hours, short Agpeya, 3D rope and Rosary, parchment opening (Android d905dc4) | ✅ HourPager + PrayerArtScene (Content/prayer_art), HourBanner and a reading line that follows the page, ShortHourRule with its notice (`hide_short_prayer_notice`), RopeRing and the wooden Rosary beads, ParchmentArt with a parchment launch screen (replaces the medallion), PrayerHoursTests |
| Starts at once from the logo and where the app was closed, an account only if you want one, painted Church buttons and councils, the Fathers with a gold ring and "In short", "What are you struggling with?" (Android 703005f, PR #301) | ✅ SplashView over a parchment LaunchScreen.storyboard with the same mark, one AgapeOpening on the first launch only, HomeDay (Home whole before the logo goes), Places (open pages and the verse at the top of the chapter), AccountForm `onWithoutAccount` + "Sign in" in Settings, Content/church_art, GoldGlow, LessonText, StrugglesView (struggles.json), the search index built once (SearchIndex); OpeningTests, PlacesTests, LessonPagesTests, StrugglesTests, StartupTests |
| "About AGAPE" in Settings with a page per subject, credits off the pages, the day card with the large icon, "Meaning & Church Fathers" as a page of three parts, ropes and services as cards to swipe, Dutch verse numbers for cross-references and Fathers (Android 0a3ccb7, PR #302) | ✅ AboutViews (Content/about), DayStatusViews, ChapterMeaningView (a route: a reference opens on top of it), PrayerPagers, VerseMap; AboutTests, VerseMapTests, PagesTests (every page opened in a window for each Church, and a chapter at its verse) |
| Accounts ready for the store: a code from the e-mail to confirm an account or choose a new password, consent before one is made, signing out and deleting that never lose progress unasked, prayer texts in the public domain, "no medical advice" with the struggles (Android 1847d34, PR #303) | ✅ AccountForm (AccountStep: create, sign in, confirm, reset), AuthProblem, AccountExit, SyncService (reads and merges the account's copy before it writes), content synced; AuthStoreTests, AccountFormTests, AccountExitTests, SyncServiceTests. On the first launch the hint under "Continue without an account" scrolls with the page: at the foot, as on Android, it would hide Apple's button |
| Both apps laid side by side once more, screen by screen (Android 465e3c5) | ✅ TextSizeControl and `theme.room` (letters follow the app's and the phone's size), `ProgressStore` counts from the log as Activity does on Android, BookMatch (books and passages without accents, other spellings), BookChapterPicker as BookPickerSheet, plan texts and locks, the running plan's cover on Home, `PlanReminder.rings` (quiet on a day already read), links to the Prayer tab; TextSizeTests, ProgressStoreTests, BookMatchTests, SearchTests, BookGridTests, PlanReminderTests |
| "Software" under About AGAPE: the libraries in the Android app with their licences (Android 72d6d2b, PR #303) | ➖ left out: the iPhone app is built on Apple's frameworks alone. The day a package comes in, its licence needs a row and a text here too (the sync skips Android's `legal/software_*.md`) |
| Sun times for the hours (`SunTimes`, `SunSchedule`, location) | ✅ with SunTimesTests; city list or rough location; reminders set three days ahead when they follow the sun |
| Keep the screen on while praying, Core Haptics patterns, Reduce Motion | ✅ screen on and haptics on the rope, Rosary and quiet mode; Reduce Motion in the intro, the dove and the church switch |
| Reading plans: active plan on top, daily pace, quiz badge, Up next with progress ring and pace, weeks with book headings, canon/council line per Church, All plans on Home (round 18, 5a24e9e, 6059659) | ✅ plans.json and strings synced from `v3/round18`; PlanEngine (pace, weeks, bookStarts, bookCount, plan covers) with PlanEngineTests; paused plans shown and can be picked up again |
| Plans through the church year: `psalms-30`, `proverbs-31` and seven seasonal plans with `seasons`, "Recommended for this season" in the catalogue and on Home (round 19, e65ab90) | ✅ plans.json and strings synced from `v3/round19`; `Seasons.swift` works out the period per tradition from ChurchCalendar, `Fasting.period` and the Coptic months (no dates written out); `SeasonalPlans.recommend`; `PlanEngine.inCanon` leaves Psalm 151 out for Catholics; SeasonsTests, references checked in EN and NL with Android's `tools/verify_plans.py` (295 readings, 0 errors) |
| Chronological plan woven with Psalms, wisdom and prophets (SEQUENCE); bible-1y/2y with OT and NT side by side (PAIRED) and "Why this combination?"; daily reading-plan reminder (round 20, 7e2ebf0) | ✅ plans.json and strings synced from `v3/round20`; PlanEngine.sequence/paired/share as on Android, PlanEngineTests check 365 days and every canon chapter once for EO, OO and CA in EN and NL, plus Android's days per Church and language (from `tools/verify_plans.py`); pairing note above the readings while a pairing runs; switch + DatePicker (08:00) on the plan page, permission asked only when switched on, `agape://plan/<id>`, cancelled when the plan is paused, finished or stopped (PlanReminderTests) |
| Each Church its own reading of the commentary and the Fathers (Android #264, c2299b5) | ✅ `tradition_filters.json`, church.json, commentary and bible.db (30 father_meta rows, DB 6) synced; `TraditionView.swift` as TraditionView.kt (Fathers by tradition, hidden sentences and notes, unsourced quotes hidden, Catena Aurea label); chapter, verse sheet and search filtered per Church; "How do other churches see this?" card and the neutral line; TraditionViewTests |

## Order from here

1. Data and logic that changed: Info sheet summaries/patterns, Coptic readings, prayer texts per tradition, rosary meditations, rope per tradition, saints section, sun times — each with the Android tests taken over.
2. Screens and design phase 4, new logo and opening screen.
3. System: quiet mode without Do Not Disturb, haptics, location (the 64-notification budget is in; the bell stays a WAV, which iOS plays as a notification sound).
4. Animations: the three Church transitions and the dove, generated from the same HTML prototypes.
5. App Store: icon, screenshots, privacy and support pages, TestFlight. `Content/legal/privacy_*.md` is Android's text: before the
   App Store it needs the iPhone's own lines (Sign in with Apple, iCloud backup instead of Google's, App Store instead of Google Play).
