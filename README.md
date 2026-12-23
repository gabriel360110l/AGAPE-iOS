# AGAPE — iOS

A tradition-aware Bible and prayer app for **Eastern Orthodox**, **Oriental Orthodox** and **Catholic** Christians.
Native iOS, Swift + SwiftUI, with Liquid Glass on iOS 26. English by default, Dutch available.

This is the iPhone version of [AGAPE-Android3](https://github.com/gabriel360110l/AGAPE-Android3). The content is not
rewritten: the Bible database, the JSON content, the icons, backgrounds, fonts and the English and Dutch texts are
copied unchanged from the Android repository, which stays the single source of truth.

## Build and run

1. Xcode 26 or later (for the Liquid Glass APIs). The app runs on iOS 18 and later; on iOS 18 the glass falls back to
   a frosted material with a gold hairline.
2. Open `AGAPE.xcodeproj`, choose an iPhone simulator or your iPhone, and run. For a device, pick your team under
   *Signing & Capabilities* first.
3. Accounts: copy `Supabase.example.plist` to `AGAPE/Supabase.plist` (git-ignored) and fill in the same Supabase
   project as the Android app. Without it the app uses a **local test account**, so every screen still works.
   - **E-mail**: a new account and a forgotten password are confirmed with a code. For that Supabase needs a mail
     service of its own (*Authentication → Emails → SMTP Settings*) and the two templates from `supabase/templates` in
     the Android repository.
   - **Google**: in Supabase, *Authentication → URL Configuration → Redirect URLs*, add `agape://auth-callback`.
     The Google provider the Android app uses is enough; no Google SDK is needed on iOS.
   - **Apple**: in Xcode, *Signing & Capabilities → + Capability → Sign in with Apple* (needs a paid developer
     account, so it is not switched on in the project by default). In Supabase, enable the Apple provider and add
     the bundle id `agape.app` as a client id.
4. If the project file ever gets out of shape: `brew install xcodegen && xcodegen` rebuilds it from `project.yml`.

5. Tests: *Product → Test* (⌘U) runs `AGAPETests`: Pascha and Easter, the Coptic calendar, the fasting rules of
   each Church, that the bundled content and Bible open, and that every page fills for each Church. GitHub Actions
   runs them on iOS 26 and iOS 27 for every pull request and keeps pictures of the pages.

### Widgets

The app carries a widget extension, `AGAPEWidgets` (bundle id `agape.app.widgets`), with two widgets for the Home
Screen and the Lock Screen: **Verse of the day** and **Today in the Church** (the saint or feast and today's fast).
They read the content straight from the app, so they work offline. For a device, pick the same team for the
`AGAPEWidgets` target under *Signing & Capabilities*.

By default a widget shows Eastern Orthodox in the phone's language; long press › *Edit widget* to pick the Church and
the language. To make the widgets follow the app on their own, add the App Group `group.agape.app` to both the
`AGAPE` and the `AGAPEWidgets` target (*+ Capability → App Groups*, needs a paid developer account).

The project uses a synchronised folder: every file you add under `AGAPE/` is part of the app without touching the
project file. `Content/` is a folder reference, copied into the app with its sub-folders intact.

## Updating the content

```sh
python3 tools/sync_content.py ../AGAPE-Android3
```

copies `app/src/main/assets/*` to `Content/`, the fonts to `AGAPE/Fonts/`, and converts the Android `strings.xml`
(English and Dutch) to `Content/strings/{en,nl}.json`. Edit content in the Android repository, then sync.

## Structure

```
AGAPE/
  App/          entry point, AppModel (the container), RootView (style, theme, language)
  Core/         models (Tradition, VisualStyle, Passage…), strings, settings (UserDefaults)
  Data/         Bible database (SQLite, read-only), bundled JSON, saints calendar, Pascha and Coptic dates, progress
  UI/Theme/     6 styles × light/dark (the Android palette, value for value), fonts, Liquid Glass helpers
  UI/Main/      the five tabs (Home · Bible · Prayer · Calendar · Search), routes / deep links, the place where the app was closed
  UI/Sacred/    the logo at the start, the opening of the first launch, and the three transitions between Churches
  UI/Home/      verse of the day over the picture of the day, reading, progress, readings, saint of the day
  UI/Onboarding/ Welcome, Terms, Church, Style (with live preview), account
  UI/Bible/     books per canon, the reader, Meaning & Church Fathers, the verse sheet
  UI/Prayer/    the hours, prayers, prayer rope, Rosary, the Fasting page, and "What are you struggling with?"
  UI/Church/    councils, Church Fathers, saints, patriarchs and popes, articles
  UI/About/     About AGAPE: sources, pictures and translations
AGAPEWidgets/   the Home and Lock Screen widgets (they share Core and Data files with the app)
AGAPETests/     unit tests
Content/        bible/bible.db, content/*.json, about/, icons/, backgrounds/, paintings, legal/, strings/ (from AGAPE-Android3)
tools/          sync_content.py, check_content_schema.py, ci_screenshots.sh
```

## Liquid Glass

All glass goes through `UI/Theme/Glass.swift`: `agapeGlass(_:in:interactive:)` for cards and floating controls,
`GlassGroup` so neighbouring glass blends, `agapeGlassButton()` for buttons and `agapeSheetBackground()` for sheets.
The tab bar is the system Liquid Glass tab bar and folds away while you scroll. Cards are tinted with the style's own
surface colour, so they stay calm and words stay readable. Settings → Style has a switch for people who would rather have
plain surfaces: with it off, all of these draw solid colours instead.

## Status

| Feature | iOS |
|---|---|
| Project, content, 3 Churches, 6 styles × light/dark, Liquid Glass on or off, English/Dutch | done |
| Tabs: Home · Bible · Prayer · Calendar · Search, with Prayer in the middle | done |
| Start: the logo gives way within a second to the page where the app was closed; an opening on the first launch only, and a transition of its own for each Church when you switch | done |
| Bible reader with paintings, Meaning & Church Fathers (explanation, Fathers, cross-references), verse sheet, text size | done |
| Home: Church badge, feast or fast of the day (with what it means), verse of the day over the Church's own backgrounds, progress, readings of the day (offline), saint of the day with an icon on every day | done |
| Onboarding (Welcome → Terms → Church → Style → Sign in), live style preview | done |
| Accounts: e-mail sign-up and password reset with a code, sign-in, sign-out, delete (Supabase REST, Keychain) | done |
| Prayer: the hours as painted cards, full and short Agpeya, all services per Church, prayers, Kyrie counter, favourites, Amen counts the hour | done |
| "What are you struggling with?": the seven capital sins and eight other struggles | done |
| Prayer reminders per hour at a time of your own, own daily reminders with a label, the church bell with a test button, and an invitation after 3 days away (local notifications, open the hour on tap) | done |
| Prayer rope (Chotki: 33, 50 or 100 knots, haptics, the Jesus Prayer in English, Dutch and Greek), Rosary bead by bead (Catholic), names and intentions remembered in every hour | done |
| Search, offline: references (John 3:16, joh 3), books, verses, hours and prayers, Fathers' commentary, saints, plans; filters and recent searches | done |
| Calendar: month with feasts and your active days, the day in Gregorian, Julian and Coptic, saints with icons and lives, readings (bundled; Byzantine from orthocal.info when online) | done |
| Church: councils as a timeline (story, decisions, canons, texts, quiz), Church Fathers with their commentary, patriarchs and popes, articles on the tradition and history; all of it in search | done |
| Reading plans (17, per Church's canon, councils and the season of the year), plan days locked behind quizzes, plan card on Home | done |
| Quizzes: written ones, and generated from the text for every chapter and book; chapter and book quiz at the end of the reader | done |
| Streak card (current, longest, chapters, hours, quizzes) in the profile sheet | done |
| Reader: select several verses, highlight in four colours, bookmarks, notes, copy and share, verse card image, quick book and chapter picker | done |
| Profile: medals and achievements, activity by day, saved verses, prayers and plans, help | done |
| Sign in with Google and with Apple, guided tour on first visit (Home, Bible, Prayer, profile) | done |
| Progress sync with the account (Supabase `user_snapshots`, the same JSON as Android, merged on sign-in, pushed after changes) | done |
| Fasting page in Prayer: today's rule with what may be eaten, the next two weeks, the seasons of the year with a countdown, why we fast, and mercy and exceptions; per Church | done |
| Widgets: verse of the day (small, medium, large, Lock Screen) and today in the Church (saint or feast, fast) | done |
| Notifications: the verse of the day each morning, and an evening reminder to keep the streak | done |
| Tests for the calendar, fasting, content, counters, plans, animations and every page | done |

Deep links: `agape://bible/JHN/3?verse=16`, `agape://home`, `agape://prayer`, `agape://prayer/<hour id>`, `agape://fasting`.

## Content

Same sources and licences as the Android app (see its README): World English Bible and Statenvertaling (public
domain), OpenBible.info cross-references (CC BY), icons and backgrounds from Wikimedia Commons (public domain / CC0).
