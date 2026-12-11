-- TripBuddy: fix the UPI ID check.
-- PostgreSQL regexes allow at most 255 repeats ({m,n} with n <= 255). The
-- previous migration used {2,256}, so saving any UPI ID failed with
-- "invalid regular expression: invalid repetition count(s)".
-- Safe to run more than once.

alter table public.profiles drop constraint if exists profiles_upi_id_format;
alter table public.profiles add constraint profiles_upi_id_format
  check (upi_id is null or upi_id ~ '^[A-Za-z0-9._-]{2,255}@[A-Za-z][A-Za-z0-9.-]{1,63}$');

notify pgrst, 'reload schema';
