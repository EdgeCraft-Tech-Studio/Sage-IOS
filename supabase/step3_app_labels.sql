-- ============================================================================================
-- SAGE Step 3: the names ("labels") the user gave to the apps they picked.
--
-- HOW TO RUN: Supabase Dashboard › SQL Editor › New query › paste this whole file › Run.
-- Safe to run again: it only creates or replaces its own objects. Existing tables, including the
-- profile table and save_profile / get_my_profile, are NOT touched.
--
-- What is stored: only the names the user typed (e.g. "TikTok") and which ones are starred.
-- Never Apple's app tokens (they only work on the phone that made them), never usage times.
-- Each user can read and change only their own row (row level security).
-- The row is deleted automatically when the user's account (auth.users) is deleted.
--
-- The name rules here match the app (ios/Runner/Shared/AppLabels.swift and
-- lib/core/native/models/app_selection.dart). Change all three together.
-- ============================================================================================

-- 1. One name ------------------------------------------------------------------------------------
-- 2 to 30 characters (Apple's App Store name rule), no spaces at the ends, no double spaces,
-- no control or invisible characters, no emoji, no symbols except . + & ' - ! ,
-- and it must start with a letter or digit.
create or replace function public.sage_app_label_ok(p text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p is not null
     and char_length(p) between 2 and 30
     and p = btrim(p)
     and position('  ' in p) = 0
     and p !~ '[[:cntrl:]]'
     and p !~ '[]"#$%()*,/:;<=>?@[\\^_`{|}~]'
     and p !~ '[\u00A0\u2000-\u206F\u20D0-\u20FF\u2190-\u2BFF\uFE00-\uFE0F\uFEFF\U0001F000-\U0001FAFF]'
     and p !~ '^[ .+&''!-]'
$$;

-- 2. The whole list ------------------------------------------------------------------------------
-- At most 80 names and 3 stars, no empty entries, no name twice (ignoring capitals),
-- and every starred name must be one of the names.
create or replace function public.sage_app_labels_ok(p_labels text[], p_starred text[])
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_labels is not null
     and p_starred is not null
     and coalesce(array_ndims(p_labels), 1) = 1
     and coalesce(array_ndims(p_starred), 1) = 1
     and coalesce(array_length(p_labels, 1), 0) <= 80
     and coalesce(array_length(p_starred, 1), 0) <= 3
     and array_position(p_labels, null) is null
     and array_position(p_starred, null) is null
     and not exists (select 1 from unnest(p_labels) as l where not public.sage_app_label_ok(l))
     and (select count(distinct lower(l)) from unnest(p_labels) as l) = coalesce(array_length(p_labels, 1), 0)
     and (select count(distinct lower(s)) from unnest(p_starred) as s) = coalesce(array_length(p_starred, 1), 0)
     and p_starred <@ p_labels
$$;

-- 3. The table -----------------------------------------------------------------------------------
create table if not exists public.user_app_labels (
  user_id    uuid primary key references auth.users (id) on delete cascade,
  labels     text[] not null default '{}',
  starred    text[] not null default '{}',
  updated_at timestamptz not null default now()
);

-- The check also protects direct table writes, not only the function below.
alter table public.user_app_labels drop constraint if exists user_app_labels_valid;
alter table public.user_app_labels
  add constraint user_app_labels_valid check (public.sage_app_labels_ok(labels, starred));

alter table public.user_app_labels enable row level security;

drop policy if exists "user_app_labels: own row read"   on public.user_app_labels;
drop policy if exists "user_app_labels: own row insert" on public.user_app_labels;
drop policy if exists "user_app_labels: own row update" on public.user_app_labels;
drop policy if exists "user_app_labels: own row delete" on public.user_app_labels;

create policy "user_app_labels: own row read" on public.user_app_labels
  for select to authenticated using (user_id = (select auth.uid()));
create policy "user_app_labels: own row insert" on public.user_app_labels
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "user_app_labels: own row update" on public.user_app_labels
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "user_app_labels: own row delete" on public.user_app_labels
  for delete to authenticated using (user_id = (select auth.uid()));

revoke all on public.user_app_labels from anon, public;
grant select, insert, update, delete on public.user_app_labels to authenticated;

-- 4. Read: {"labels": [...], "starred": [...], "updated_at": "..."} or {} when nothing is saved ---
create or replace function public.get_my_app_labels()
returns json
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(
    (select json_build_object('labels', t.labels, 'starred', t.starred, 'updated_at', t.updated_at)
       from public.user_app_labels as t
      where t.user_id = (select auth.uid())),
    '{}'::json)
$$;

-- 5. Save (replaces the whole list; an empty list clears it) -------------------------------------
create or replace function public.save_my_app_labels(p_labels text[], p_starred text[])
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if not public.sage_app_labels_ok(coalesce(p_labels, '{}'), coalesce(p_starred, '{}')) then
    raise exception 'invalid app names' using errcode = '22023';
  end if;
  insert into public.user_app_labels as t (user_id, labels, starred, updated_at)
  values (uid, coalesce(p_labels, '{}'), coalesce(p_starred, '{}'), now())
  on conflict (user_id) do update
    set labels = excluded.labels, starred = excluded.starred, updated_at = now();
end
$$;

revoke all on function public.sage_app_label_ok(text) from public, anon;
revoke all on function public.sage_app_labels_ok(text[], text[]) from public, anon;
revoke all on function public.get_my_app_labels() from public, anon;
revoke all on function public.save_my_app_labels(text[], text[]) from public, anon;
grant execute on function public.sage_app_label_ok(text) to authenticated;
grant execute on function public.sage_app_labels_ok(text[], text[]) to authenticated;
grant execute on function public.get_my_app_labels() to authenticated;
grant execute on function public.save_my_app_labels(text[], text[]) to authenticated;

-- 6. Quick self-test (optional): every line must say true.
-- select public.sage_app_label_ok('TikTok'), public.sage_app_label_ok('Disney+'),
--        public.sage_app_label_ok('ቴሌብር'), not public.sage_app_label_ok('Tik$Tok'),
--        not public.sage_app_label_ok('a'), not public.sage_app_label_ok(repeat('a', 31)),
--        not public.sage_app_labels_ok(array['TikTok','tiktok'], '{}'),
--        not public.sage_app_labels_ok(array['TikTok'], array['YouTube']);
