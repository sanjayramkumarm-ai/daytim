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

## Progress and shared calendars
- Progress page: streak, XP and levels, badges, mood tracker, habit heatmap, weekly report
- Shared calendars: invite by email, can-edit or can-view roles, accept or decline invitations

## Notifications
- One-time events remind only on their own date; only repeating events remind on several days
- Notification bell opens a popup of reminders that have rung; swipe one to delete it
- Completing a task cancels its pending reminder

## Voice call alerts for tasks
- At the task time the phone rings with the phone ringtone and a call screen opens
- Method 1: tap Answer and DayTim speaks "It's time to <task>", then the call ends
- Method 2: record your own voice in the task form; it plays when you answer, then the call ends

## DAYTIM call reminders
- At a task's time the phone rings like an incoming call from DAYTIM with the task name
- Respond: DayTim speaks (or plays your own recording), then the task is ticked as completed and a "Completed" entry is added to notification history
- Decline or no answer: DAYTIM calls again every 2 minutes (up to 6 calls) until you respond
- Stop reminders: cancels the remaining calls for that task

## Habits
- Add a habit with a name, description, repeat days (daily, Mon-Fri or custom) and a reminder time
- Each day has its own checkbox; yesterday's tick never completes today's habit
- Days a habit is not scheduled do not break its streak

## Habits page (v10)
- Today's date and progress bar, daily habit cards with Completed/Pending badges, streak, total habits and success rate
- Tap a habit for details: reminder, repeat days, voice reminder, streaks, 5-week completion history
- Edit, pause (stops reminders, keeps history) and delete
- Voice reminder: DayTim speaks or your own recording; answering the call ticks the habit

## Insights (v11)
- Overview, productivity graphs (daily and weekly), habit and task analytics
- Time analytics (when events are scheduled), streaks, activity heatmap
- DAYTIM suggestions generated from real recorded data only
- Monthly report (this month vs same days last month) and achievements

## Today page (v12)
- Greeting, progress ring for today's habits and tasks, streak and level strip
- One timeline for today's events, tasks and habits (tap a habit to tick it)
- Overdue banner, quick mood check-in and next countdown

## Today page (v12)
- Greeting, progress ring for today's habits and tasks, streak and level strip
- One timeline for today's events, tasks and habits (tap a habit to tick it)
- Overdue banner, quick mood check-in and next countdown

## App logo (v13)
- Custom launcher icon generated from assets/icon/logo.png with flutter_launcher_icons
- To change it: replace the image, then run `dart run flutter_launcher_icons`
