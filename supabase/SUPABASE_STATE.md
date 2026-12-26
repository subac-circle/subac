# Supabase state (v1.6.0)

- Project: **subac** — ref `hwqovrqbwwdymjepjwih`, region eu-central-1, Postgres 17. (Mashruucii hore `xvzjdimiybealhrjcgwv` hadda lama isticmaalo.)
- API URL: `https://hwqovrqbwwdymjepjwih.supabase.co`
- Publishable (client) key: `sb_publishable_vcpHWW6p3KszUiLnGy4DqQ_9TKZaxyg` (public-by-design; RLS ayaa ilaaliya xogta; marnaba ha geliyin `service_role`).
- Migration `subac_schema_rls_storage` (= `001_subac_schema.sql`) waa la dabaqay 2026-11-23: 9 table (RLS shid, 1 policy mid kasta: `<table>_own`), bucket gaar ah `subac-audio` + 4 storage policies. Dhammaan tables = 0 rows (bilow cusub).
- Migration `subac_grants_authenticated` (= `002_grants_authenticated.sql`) waa la dabaqay: `authenticated` = SELECT/INSERT/UPDATE/DELETE ee 9-ka table; `anon` = waxba.
- **Auth (Dashboard, gacan):** Google provider = ENABLED (Client ID/Secret ee mashruuca Google Cloud `subac`, client "subac web", redirect `https://hwqovrqbwwdymjepjwih.supabase.co/auth/v1/callback`). URL Configuration: Site URL = `subac://auth`; Redirect URLs = `subac://auth`. Google Audience: Testing + test users (ama Published).
- Security advisor: 2 digniin oo ku saabsan `public.rls_auto_enable()` (SECURITY DEFINER, platform helper, ma aha Subac) — waa la daayay.
- **Aan la hubin karin (adiga ayaa hubi):** Dashboard → Authentication → Providers → Email = shid; go'aami **Confirm email** (xirnaan = gelitaan degdeg ah).
- DDL cusub = migration cusub (`002_…`), additive, oo lagu muujiyo `SyncSpecs.kt` + `Schema.kt` + tests.
