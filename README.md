# 📅 DayTim

A smart and beautiful calendar app to manage daily events, tasks, habits, reminders and important moments, all in one place. Stay organised, stay productive, and never miss what matters.

Built with **Flutter** and **Supabase**.

## ✨ Features
.Email sign up and login with Supabase Auth
.Today dashboard: up next, habit progress, next countdown, today's schedule
.Month calendar with event dots and a daily event list
.Quick-create sheet for events, tasks, habits and countdowns
.Task priorities and due dates, with All / Open / Done filters
.Habit tracking with daily check-ins and streaks
.Countdowns for important dates, including yearly repeats such as birthdays
.Insights: tasks by priority, habit momentum, events this month
.Image upload for profile pictures and event photos (Supabase Storage)
.Dark and light themes

## 🛠 Tech stack
Flutter · Dart · Supabase (Auth, Postgres with Row Level Security, Storage) · Provider

## v2 updates
- Edit events, tasks, habits and countdowns (tap a card), with delete confirmation
- Search across events, tasks, habits and countdowns
- Repeating events: daily, weekly, monthly, yearly
- Real phone reminders for events, tasks and countdowns
- Alert style per event: message only, message + call alert, or call only (full-screen, rings, snooze)
- Task due time (reminder fires at the time you pick, or 9:00 AM by default)
- Saved settings: theme and reminders toggle
- Reminder tools in Profile: test reminder, test call alert, permission check

Database changes for v2 are in `supabase/migration_v2.sql`.

## v3: Settings
- Account & Profile: change name, photo and password, sign out
- Appearance: system, light or dark theme
- Notifications & Reminders: default alert style and reminder time, snooze length, default task time, test buttons, permission check
- Calendar Preferences: 12h/24h time and date format, applied across the app
- Data & Backup: export and import as JSON, delete all data
- Privacy & Security: app lock with fingerprint, face or phone PIN
- Language & Region: time zone display (more languages coming)
- Help & Support: FAQs, contact support, report a problem
- About: version, terms, privacy policy, licenses

## Settings (v3)
Open Profile and tap Settings:
- Account & Profile: name, profile photo, change password, sign out
- Appearance: system, light or dark theme
- Notifications & Reminders: master switch, default alert style, default reminder time, snooze length, default task time, test buttons, permission check
- Calendar Preferences: 12h/24h time and date format, used across the app
- Data & Backup: export to clipboard, import from clipboard, delete all data
- Privacy & Security: app lock with fingerprint, face or phone PIN
- Language & Region: English (more languages planned), time zone
- Help & Support: FAQs, contact support, report a problem
- About: version, terms, privacy policy, licenses
