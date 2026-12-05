begin;

-- The hosted schema already requires email for Auth-backed profiles. Do not
-- rewrite existing rows here; the app now supplies email on every signup.
create unique index if not exists lost_and_found_unique_username on public.users (username);

-- Remove the phone-only trigger from the earlier local experiment. The hosted
-- project already owns the email/profile synchronization trigger.
drop trigger if exists zz_lost_and_found_phone_profile on auth.users;
drop function if exists public.lost_and_found_phone_profile();

commit;
