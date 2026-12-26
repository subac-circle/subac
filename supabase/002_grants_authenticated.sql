-- Subac v1.6.1 — ogolaanshaha table-yada (mashruuc cusub ma siiyo default).
revoke all on table
  public.rooms, public.room_members, public.categories, public.sessions, public.session_members,
  public.session_categories, public.score_events, public.audio_recordings, public.user_settings
from anon, authenticated;

grant select, insert, update, delete on table
  public.rooms, public.room_members, public.categories, public.sessions, public.session_members,
  public.session_categories, public.score_events, public.audio_recordings, public.user_settings
to authenticated;
