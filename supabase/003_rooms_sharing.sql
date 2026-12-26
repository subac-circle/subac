-- Subac v2.0.0 — qolal la wadaago (Room code), username, xubno arki-oo-keliya.
-- Waxaa la dabaqay mashruuca hwqovrqbwwdymjepjwih (migration "rooms_sharing_v1"). Additive; RLS oo la beddelay.

-- ===================== usernames =====================
create table if not exists public.user_profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  username text not null,
  display_name text not null default '',
  updated_at bigint not null default (extract(epoch from now()) * 1000)::bigint,
  constraint user_profiles_username_format check (username ~ '^[a-z0-9_]{3,20}$')
);
create unique index if not exists user_profiles_username_key on public.user_profiles (username);

-- ===================== room code + member username =====================
alter table public.rooms add column if not exists code text;
alter table public.rooms add constraint rooms_code_format
  check (code is null or code ~ '^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{8}$');
create unique index if not exists rooms_code_key on public.rooms (code) where code is not null;

alter table public.room_members add column if not exists username text;
alter table public.room_members add constraint room_members_username_format
  check (username is null or username ~ '^[a-z0-9_]{3,20}$');

-- ===================== memberships =====================
create table if not exists public.room_memberships (
  room_id uuid not null references public.rooms (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  can_write boolean not null default false,
  joined_at bigint not null default (extract(epoch from now()) * 1000)::bigint,
  primary key (room_id, user_id)
);
create index if not exists room_memberships_user_idx on public.room_memberships (user_id);

create table if not exists public.room_join_attempts (
  user_id uuid not null,
  at timestamptz not null default now()
);
create index if not exists room_join_attempts_idx on public.room_join_attempts (user_id, at);

-- ===================== helper functions (security definer) =====================
create or replace function public.is_room_owner(p_room uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.rooms where id = p_room and user_id = auth.uid());
$$;

create or replace function public.can_read_room(p_room uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.rooms where id = p_room and user_id = auth.uid())
      or exists (select 1 from public.room_memberships where room_id = p_room and user_id = auth.uid());
$$;

create or replace function public.can_read_session(p_session uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.sessions s
    where s.id = p_session
      and (s.user_id = auth.uid() or public.can_read_room(s.room_id))
  );
$$;

create or replace function public.is_session_owner(p_session uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.sessions s join public.rooms r on r.id = s.room_id
    where s.id = p_session and r.user_id = auth.uid()
  );
$$;

create or replace function public.shares_room_with(p_other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.rooms r join public.room_memberships m on m.room_id = r.id
                 where r.user_id = auth.uid() and m.user_id = p_other)
      or exists (select 1 from public.rooms r join public.room_memberships m on m.room_id = r.id
                 where m.user_id = auth.uid() and r.user_id = p_other)
      or exists (select 1 from public.room_memberships a join public.room_memberships b on a.room_id = b.room_id
                 where a.user_id = auth.uid() and b.user_id = p_other);
$$;

-- ===================== RLS: akhris = sameeyaha + xubnaha qolka; qorid = sameeyaha qolka kaliya =====================
do $$
declare t text;
begin
  foreach t in array array['rooms','room_members','sessions','session_members','session_categories','score_events','audio_recordings'] loop
    execute format('drop policy if exists %I on public.%I', t || '_own', t);
  end loop;
end $$;

create policy rooms_select on public.rooms for select to authenticated
  using (user_id = (select auth.uid()) or public.can_read_room(id));
create policy rooms_insert on public.rooms for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy rooms_update on public.rooms for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy rooms_delete on public.rooms for delete to authenticated
  using (user_id = (select auth.uid()));

create policy room_members_select on public.room_members for select to authenticated
  using (user_id = (select auth.uid()) or public.can_read_room(room_id));
create policy room_members_insert on public.room_members for insert to authenticated
  with check (user_id = (select auth.uid()) and public.is_room_owner(room_id));
create policy room_members_update on public.room_members for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and public.is_room_owner(room_id));
create policy room_members_delete on public.room_members for delete to authenticated
  using (user_id = (select auth.uid()));

create policy sessions_select on public.sessions for select to authenticated
  using (user_id = (select auth.uid()) or public.can_read_room(room_id));
create policy sessions_insert on public.sessions for insert to authenticated
  with check (user_id = (select auth.uid()) and public.is_room_owner(room_id));
create policy sessions_update on public.sessions for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and public.is_room_owner(room_id));
create policy sessions_delete on public.sessions for delete to authenticated
  using (user_id = (select auth.uid()));

do $$
declare t text;
begin
  foreach t in array array['session_members','session_categories','score_events','audio_recordings'] loop
    execute format('create policy %I on public.%I for select to authenticated using (user_id = (select auth.uid()) or public.can_read_session(session_id))', t || '_select', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (user_id = (select auth.uid()) and public.is_session_owner(session_id))', t || '_insert', t);
    execute format('create policy %I on public.%I for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()) and public.is_session_owner(session_id))', t || '_update', t);
    execute format('create policy %I on public.%I for delete to authenticated using (user_id = (select auth.uid()))', t || '_delete', t);
  end loop;
end $$;

alter table public.room_memberships enable row level security;
create policy room_memberships_select on public.room_memberships for select to authenticated
  using (user_id = (select auth.uid()) or public.is_room_owner(room_id));
create policy room_memberships_update on public.room_memberships for update to authenticated
  using (public.is_room_owner(room_id)) with check (public.is_room_owner(room_id));
create policy room_memberships_delete on public.room_memberships for delete to authenticated
  using (user_id = (select auth.uid()) or public.is_room_owner(room_id));

alter table public.user_profiles enable row level security;
create policy user_profiles_select on public.user_profiles for select to authenticated
  using (user_id = (select auth.uid()) or public.shares_room_with(user_id));

alter table public.room_join_attempts enable row level security;  -- policy la'aan = qof ma gaadho (ula jeedo)

-- ===================== grants =====================
revoke all on table public.room_memberships, public.user_profiles, public.room_join_attempts from anon, authenticated;
grant select, delete on table public.room_memberships to authenticated;
grant update (can_write) on table public.room_memberships to authenticated;
grant select on table public.user_profiles to authenticated;

-- ===================== RPC =====================
create or replace function public.username_available(p_username text) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.user_profiles where username = lower(trim(p_username)));
$$;

create or replace function public.claim_username(p_username text) returns text
language plpgsql security definer set search_path = public as $$
declare u text := lower(trim(p_username));
begin
  if auth.uid() is null then return 'not_authenticated'; end if;
  if u !~ '^[a-z0-9_]{3,20}$' then return 'invalid'; end if;
  begin
    insert into public.user_profiles (user_id, username) values (auth.uid(), u)
    on conflict (user_id) do update
      set username = excluded.username, updated_at = (extract(epoch from now()) * 1000)::bigint;
  exception when unique_violation then
    return 'taken';
  end;
  return 'ok';
end $$;

create or replace function public._gen_room_code() returns text
language plpgsql volatile security definer set search_path = public, extensions as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  b bytea; c text; i int;
begin
  loop
    b := gen_random_bytes(8);
    c := '';
    for i in 0..7 loop
      c := c || substr(alphabet, (get_byte(b, i) % 31) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.rooms where code = c);
  end loop;
  return c;
end $$;

create or replace function public.room_code(p_room uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not exists (select 1 from public.rooms where id = p_room and user_id = auth.uid()) then return null; end if;
  select code into c from public.rooms where id = p_room;
  if c is null then
    c := public._gen_room_code();
    update public.rooms set code = c, updated_at = (extract(epoch from now()) * 1000)::bigint where id = p_room;
  end if;
  return c;
end $$;

create or replace function public.rotate_room_code(p_room uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not exists (select 1 from public.rooms where id = p_room and user_id = auth.uid()) then return null; end if;
  c := public._gen_room_code();
  update public.rooms set code = c, updated_at = (extract(epoch from now()) * 1000)::bigint where id = p_room;
  return c;
end $$;

create or replace function public.join_room(p_name text, p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); rid uuid; recent int;
begin
  if uid is null then return jsonb_build_object('ok', false, 'error', 'not_authenticated'); end if;
  delete from public.room_join_attempts where at < now() - interval '1 day';
  select count(*) into recent from public.room_join_attempts where user_id = uid and at > now() - interval '1 hour';
  if recent >= 10 then return jsonb_build_object('ok', false, 'error', 'too_many_attempts'); end if;
  select id into rid from public.rooms
   where code = upper(trim(p_code)) and lower(trim(name)) = lower(trim(p_name)) and deleted_at is null;
  if rid is null then
    insert into public.room_join_attempts (user_id) values (uid);
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  insert into public.room_memberships (room_id, user_id)
  select rid, uid where not exists (select 1 from public.rooms where id = rid and user_id = uid)
  on conflict do nothing;
  return jsonb_build_object('ok', true, 'room_id', rid);
end $$;

create or replace function public.room_people(p_room uuid)
returns table (user_id uuid, username text, display_name text, can_write boolean, joined_at bigint, is_owner boolean)
language sql stable security definer set search_path = public as $$
  select r.user_id, p.username, p.display_name, true, 0::bigint, true
    from public.rooms r left join public.user_profiles p on p.user_id = r.user_id
   where r.id = p_room and public.can_read_room(p_room)
  union all
  select m.user_id, p.username, p.display_name, m.can_write, m.joined_at, false
    from public.room_memberships m left join public.user_profiles p on p.user_id = m.user_id
   where m.room_id = p_room and public.can_read_room(p_room);
$$;

revoke all on function
  public.is_room_owner(uuid), public.can_read_room(uuid), public.can_read_session(uuid), public.is_session_owner(uuid),
  public.shares_room_with(uuid), public.username_available(text), public.claim_username(text), public._gen_room_code(),
  public.room_code(uuid), public.rotate_room_code(uuid), public.join_room(text, text), public.room_people(uuid)
from public, anon, authenticated;
grant execute on function
  public.is_room_owner(uuid), public.can_read_room(uuid), public.can_read_session(uuid), public.is_session_owner(uuid),
  public.shares_room_with(uuid), public.username_available(text), public.claim_username(text),
  public.room_code(uuid), public.rotate_room_code(uuid), public.join_room(text, text), public.room_people(uuid)
to authenticated;

-- ===================== codka: xubnaha qolka waxay dhegaysan karaan =====================
drop policy if exists "subac_audio_select_own" on storage.objects;
create policy "subac_audio_select" on storage.objects for select to authenticated
  using (
    bucket_id = 'subac-audio' and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or exists (
        select 1 from public.sessions s
        join public.room_memberships m on m.room_id = s.room_id
        where m.user_id = (select auth.uid())
          and s.id::text = split_part(storage.filename(name), '.', 1)
          and s.user_id::text = (storage.foldername(name))[1]
      )
    )
  );
