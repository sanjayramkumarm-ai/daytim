-- v3 to v6 changes: run once in the Supabase SQL Editor
create table if not exists public.moods (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  day date not null,
  mood int not null check (mood between 1 and 5),
  created_at timestamptz default now(),
  unique (user_id, day)
);
alter table public.moods enable row level security;
drop policy if exists "own moods" on public.moods;
create policy "own moods" on public.moods for all using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on public.moods to authenticated;

alter table public.tasks
  add column if not exists voice_mode text default 'tts',
  add column if not exists voice_file text;

-- The shared calendar tables (calendars, calendar_members, shared_events) were created
-- separately in the SQL Editor. Paste that SQL into this file to keep it in the repo too.

alter table public.habits
  add column if not exists description text default '',
  add column if not exists repeat_days text default '1,2,3,4,5,6,7',
  add column if not exists remind_time int;

alter table public.habits
  add column if not exists paused boolean default false,
  add column if not exists voice_mode text default 'none',
  add column if not exists voice_file text;

alter table public.habits
  add column if not exists paused boolean default false,
  add column if not exists voice_mode text default 'none',
  add column if not exists voice_file text;
