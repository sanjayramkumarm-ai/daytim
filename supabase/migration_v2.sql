-- v2 migration: run once in the Supabase SQL Editor
alter table public.events
  add column if not exists repeat_rule text default 'none',
  add column if not exists remind_minutes int,
  add column if not exists alert_type text default 'both';

alter table public.events alter column alert_type set default 'both';

alter table public.tasks
  add column if not exists due_minutes int;
