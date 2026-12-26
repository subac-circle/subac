-- Subac v1.6.0 — Supabase schema (Postgres 17) + RLS + Storage.
-- Mid kasta oo user ah waxa uu arkaa xogtiisa oo kaliya: user_id = auth.uid().
-- Wakhtiyada = epoch milliseconds (bigint), sida SQLite-ka app-ka.

create table if not exists public.rooms (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  description text not null default '',
  theme text not null default '',
  created_at bigint not null,
  updated_at bigint not null,
  deleted_at bigint
);

create table if not exists public.room_members (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  room_id uuid not null references public.rooms (id) on delete cascade,
  name text not null,
  active boolean not null default true,
  default_target double precision,
  created_at bigint not null,
  updated_at bigint not null,
  deleted_at bigint
);

create table if not exists public.categories (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  deduction double precision not null,
  deleted boolean not null default false,
  updated_at bigint not null
);

create table if not exists public.sessions (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  room_id uuid not null references public.rooms (id) on delete cascade,
  name text not null,
  type text not null,
  day text not null default '',
  date text not null default '',
  start_time bigint,
  end_time bigint,
  status text not null default 'draft',
  elapsed_seconds double precision not null default 0,
  running_since bigint,
  audio_enabled boolean not null default false,
  quran_type text not null default '',
  quran_selections text not null default '[]',
  turn_duration_s integer not null default 300,
  questions_per_member integer not null default 3,
  current_turn_index integer not null default 0,
  turn_started_at bigint,
  paused_at bigint,
  questions_asked integer not null default 0,
  created_at bigint not null,
  updated_at bigint not null,
  deleted_at bigint
);

create table if not exists public.session_members (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  session_id uuid not null references public.sessions (id) on delete cascade,
  source_member_id uuid,
  name_snapshot text not null,
  target double precision,
  sort integer not null default 0,
  removed_reason text,
  removed_at bigint
);

create table if not exists public.session_categories (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  session_id uuid not null references public.sessions (id) on delete cascade,
  category_id uuid not null,
  name text not null,
  deduction double precision not null,
  primary key (session_id, category_id)
);

create table if not exists public.score_events (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  session_id uuid not null references public.sessions (id) on delete cascade,
  session_member_id uuid not null references public.session_members (id) on delete cascade,
  category_id uuid not null,
  delta integer not null,
  audio_offset_s double precision,
  created_at bigint not null
);

create table if not exists public.audio_recordings (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  session_id uuid not null references public.sessions (id) on delete cascade,
  file_path text not null,
  name text not null default '',
  duration_s double precision not null default 0,
  size_bytes bigint not null default 0,
  created_at bigint not null,
  deleted_at bigint
);

create table if not exists public.user_settings (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  data jsonb not null default '{}'::jsonb,
  updated_at bigint not null
);

-- Indexes (user_id + updated_at loogu isticmaalo sync-ga; FK indexes)
create index if not exists rooms_user_updated_idx on public.rooms (user_id, updated_at);
create index if not exists room_members_user_updated_idx on public.room_members (user_id, updated_at);
create index if not exists room_members_room_idx on public.room_members (room_id);
create index if not exists categories_user_updated_idx on public.categories (user_id, updated_at);
create index if not exists sessions_user_updated_idx on public.sessions (user_id, updated_at);
create index if not exists sessions_room_idx on public.sessions (room_id);
create index if not exists session_members_user_idx on public.session_members (user_id);
create index if not exists session_members_session_idx on public.session_members (session_id);
create index if not exists session_categories_user_idx on public.session_categories (user_id);
create index if not exists score_events_user_idx on public.score_events (user_id);
create index if not exists score_events_session_idx on public.score_events (session_id, created_at);
create index if not exists score_events_member_idx on public.score_events (session_member_id);
create index if not exists audio_recordings_user_idx on public.audio_recordings (user_id);
create index if not exists audio_recordings_session_idx on public.audio_recordings (session_id);

-- Row Level Security: user kasta wuxuu arkaa/qoraa xogtiisa oo keliya.
do $$
declare t text;
begin
  foreach t in array array[
    'rooms','room_members','categories','sessions','session_members',
    'session_categories','score_events','audio_recordings','user_settings'
  ] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_own', t);
    execute format(
      'create policy %I on public.%I for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id)',
      t || '_own', t
    );
  end loop;
end $$;

-- Storage: bucket gaar ah oo codka session-yada; folder = user id.
insert into storage.buckets (id, name, public)
values ('subac-audio', 'subac-audio', false)
on conflict (id) do nothing;

drop policy if exists "subac_audio_select_own" on storage.objects;
drop policy if exists "subac_audio_insert_own" on storage.objects;
drop policy if exists "subac_audio_update_own" on storage.objects;
drop policy if exists "subac_audio_delete_own" on storage.objects;

create policy "subac_audio_select_own" on storage.objects for select to authenticated
  using (bucket_id = 'subac-audio' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "subac_audio_insert_own" on storage.objects for insert to authenticated
  with check (bucket_id = 'subac-audio' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "subac_audio_update_own" on storage.objects for update to authenticated
  using (bucket_id = 'subac-audio' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'subac-audio' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "subac_audio_delete_own" on storage.objects for delete to authenticated
  using (bucket_id = 'subac-audio' and (storage.foldername(name))[1] = (select auth.uid())::text);
