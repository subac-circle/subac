-- Subac v2.1.0 — jadwalka qolka (xusuusin). La dabaqay: migration "room_schedules_v1".
create table if not exists public.room_schedules (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  room_id uuid not null references public.rooms (id) on delete cascade,
  label text not null default '',
  days integer not null default 127,
  minute_of_day integer not null,
  tz text not null default 'UTC',
  enabled boolean not null default true,
  created_at bigint not null,
  updated_at bigint not null,
  deleted_at bigint,
  constraint room_schedules_days_range check (days between 0 and 127),
  constraint room_schedules_minute_range check (minute_of_day between 0 and 1439)
);
create index if not exists room_schedules_room_idx on public.room_schedules (room_id);
create index if not exists room_schedules_user_updated_idx on public.room_schedules (user_id, updated_at);

alter table public.room_schedules enable row level security;

create policy room_schedules_select on public.room_schedules for select to authenticated
  using (user_id = (select auth.uid()) or public.can_read_room(room_id));
create policy room_schedules_insert on public.room_schedules for insert to authenticated
  with check (user_id = (select auth.uid()) and public.is_room_owner(room_id));
create policy room_schedules_update on public.room_schedules for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and public.is_room_owner(room_id));
create policy room_schedules_delete on public.room_schedules for delete to authenticated
  using (user_id = (select auth.uid()));

revoke all on table public.room_schedules from anon, authenticated;
grant select, insert, update, delete on table public.room_schedules to authenticated;
