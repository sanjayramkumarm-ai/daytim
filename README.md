# DayTim (Flutter + Supabase, Android)

A smart, beautiful calendar app: events, tasks, habits, countdowns, insights, reminders list,
and image upload (profile photo + event photos) stored in Supabase Storage.

## 1. Supabase setup (5 minutes)
1. Create a project at https://supabase.com.
2. Open **SQL Editor**, paste all of `supabase/schema.sql`, and run it.
   This creates the tables, row-level security, and a public `media` storage bucket.
3. **Authentication -> Providers -> Email**: for quick testing turn OFF "Confirm email".
4. **Project Settings -> API**: copy the Project URL and the `anon` public key.
5. Paste them into `lib/config.dart` (or pass with `--dart-define`).

## 2. Generate the Android folder (once)
This zip contains the Dart code only. Create the native Android project in-place:

    cd daytim
    flutter create . --platforms=android --org com.daytim --project-name daytim
    flutter pub get

Then open `android/app/src/main/AndroidManifest.xml` and add, above `<application>`:

    <uses-permission android:name="android.permission.INTERNET"/>

(Needed for release builds. Debug builds already have it.)

## 3. Run
    flutter run
    # or
    flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=xxxx

Build an APK: `flutter build apk --release`

## Features
- Email sign up / sign in (Supabase Auth)
- Today dashboard: up next, habits progress, next countdown, today's schedule
- Calendar month grid with event dots, selected-day list
- Create sheet: Event (color, notes, photo), Task (priority, due), Habit, Countdown (repeat yearly)
- Tasks with All/Open/Done filter, Habits with daily check and streak
- Countdowns (yearly ones roll over; past dates show "Passed", never "-1 days")
- Insights: tasks by priority, habit momentum, events this month
- Profile: avatar upload, display name, dark/light theme
- Notifications sheet (open tasks, countdowns, today's events)
- Pull to refresh

## Project layout
    lib/main.dart            app entry, auth gate, theming
    lib/config.dart          Supabase URL + anon key
    lib/theme.dart           dark/light palette, fonts
    lib/models/              Event, Task, Habit, Countdown
    lib/services/            Supabase data + storage calls
    lib/state/app_state.dart Provider state
    lib/screens/             all pages
    lib/widgets/             create sheet, shared widgets
    supabase/schema.sql      database + storage + RLS

## Next steps (not in this version)
- Real push/local reminders (flutter_local_notifications)
- Shared calendars with invites (needs a members table)
- Recurring events, widgets, export
