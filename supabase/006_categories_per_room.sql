alter table public.categories add column if not exists room_id uuid references public.rooms(id) on delete cascade;
