-- Subac v2.3.0 — xubin wax-qori kara (sameeyaha ayaa ogolaanshaha siiya). La dabaqay: migration "room_write_permission_v1".
-- Qorid: sameeyaha + xubnaha can_write = true (sessions, session_members, session_categories, score_events).
-- Sameeyaha keliya: rooms, room_members, room_schedules, room_memberships, audio_recordings.

create or replace function public.can_write_room(p_room uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.rooms where id = p_room and user_id = auth.uid())
      or exists (select 1 from public.room_memberships where room_id = p_room and user_id = auth.uid() and can_write);
$$;

create or replace function public.can_write_session(p_session uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.sessions s where s.id = p_session and public.can_write_room(s.room_id));
$$;

-- user_id = abuuraha safka; marnaba lama beddelo
create or replace function public.keep_row_creator() returns trigger
language plpgsql as $$
begin
  new.user_id := old.user_id;
  return new;
end $$;

drop trigger if exists sessions_keep_creator on public.sessions;
create trigger sessions_keep_creator before update on public.sessions for each row execute function public.keep_row_creator();
drop trigger if exists session_members_keep_creator on public.session_members;
create trigger session_members_keep_creator before update on public.session_members for each row execute function public.keep_row_creator();
drop trigger if exists session_categories_keep_creator on public.session_categories;
create trigger session_categories_keep_creator before update on public.session_categories for each row execute function public.keep_row_creator();
drop trigger if exists score_events_keep_creator on public.score_events;
create trigger score_events_keep_creator before update on public.score_events for each row execute function public.keep_row_creator();

drop policy if exists sessions_insert on public.sessions;
drop policy if exists sessions_update on public.sessions;
drop policy if exists sessions_delete on public.sessions;
create policy sessions_insert on public.sessions for insert to authenticated
  with check (user_id = (select auth.uid()) and public.can_write_room(room_id));
create policy sessions_update on public.sessions for update to authenticated
  using (public.can_write_room(room_id)) with check (public.can_write_room(room_id));
create policy sessions_delete on public.sessions for delete to authenticated
  using (user_id = (select auth.uid()) or public.is_room_owner(room_id));

do $$
declare t text;
begin
  foreach t in array array['session_members','session_categories','score_events'] loop
    execute format('drop policy if exists %I on public.%I', t || '_insert', t);
    execute format('drop policy if exists %I on public.%I', t || '_update', t);
    execute format('drop policy if exists %I on public.%I', t || '_delete', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (user_id = (select auth.uid()) and public.can_write_session(session_id))', t || '_insert', t);
    execute format('create policy %I on public.%I for update to authenticated using (public.can_write_session(session_id)) with check (public.can_write_session(session_id))', t || '_update', t);
    execute format('create policy %I on public.%I for delete to authenticated using (user_id = (select auth.uid()) or public.is_session_owner(session_id))', t || '_delete', t);
  end loop;
end $$;

create or replace function public.set_member_write(p_room uuid, p_user uuid, p_value boolean) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.rooms where id = p_room and user_id = auth.uid()) then
    return false;
  end if;
  update public.room_memberships set can_write = p_value where room_id = p_room and user_id = p_user;
  return found;
end $$;

revoke all on function public.can_write_room(uuid), public.can_write_session(uuid), public.set_member_write(uuid, uuid, boolean) from public, anon, authenticated;
grant execute on function public.can_write_room(uuid), public.can_write_session(uuid), public.set_member_write(uuid, uuid, boolean) to authenticated;
revoke all on function public.keep_row_creator() from public, anon, authenticated;

-- codka: select = sameeyaha qolka (folder = rooms.user_id). `objects.name` si cad loo qeexo
-- (nooca hore ee 003 wuxuu ku lahaa `name` oo la qeexi waayay → xubnaha codka ma dhegaysan karin; waa la saxay).
drop policy if exists "subac_audio_select" on storage.objects;
create policy "subac_audio_select" on storage.objects for select to authenticated
  using (
    bucket_id = 'subac-audio' and (
      (storage.foldername(objects.name))[1] = (select auth.uid())::text
      or exists (
        select 1 from public.sessions s
        join public.rooms r on r.id = s.room_id
        join public.room_memberships m on m.room_id = s.room_id
        where m.user_id = (select auth.uid())
          and s.id::text = split_part(storage.filename(objects.name), '.', 1)
          and r.user_id::text = (storage.foldername(objects.name))[1]
      )
    )
  );
