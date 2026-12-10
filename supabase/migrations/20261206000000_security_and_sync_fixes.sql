-- ============================================================================
-- TripBuddy — Migration 20261206000000: security, permissions & sync fixes
--
-- Run this AFTER 20261022000000_initial_schema.sql (Supabase → SQL Editor →
-- paste → Run). It is safe to run more than once.
-- ============================================================================

-- ─── 1. Profiles ────────────────────────────────────────────────────────────

-- New users get a profile row; tolerate missing email / metadata.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name, email, avatar_url)
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
      nullif(trim(new.raw_user_meta_data->>'name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Traveler'
    ),
    coalesce(new.email, ''),
    new.raw_user_meta_data->>'avatar_url'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Keep the profile name/email in sync when the user edits their account.
create or replace function public.handle_user_updated()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.profiles
  set display_name = coalesce(
        nullif(trim(new.raw_user_meta_data->>'full_name'), ''),
        nullif(trim(new.raw_user_meta_data->>'name'), ''),
        display_name
      ),
      email = coalesce(new.email, email)
  where id = new.id;
  return new;
end;
$$;

drop trigger if exists on_auth_user_updated on auth.users;
create trigger on_auth_user_updated
  after update of raw_user_meta_data, email on auth.users
  for each row execute procedure public.handle_user_updated();

-- Backfill profiles for any accounts created before the trigger existed.
insert into public.profiles (id, display_name, email)
select
  u.id,
  coalesce(
    nullif(trim(u.raw_user_meta_data->>'full_name'), ''),
    nullif(trim(u.raw_user_meta_data->>'name'), ''),
    nullif(split_part(coalesce(u.email, ''), '@', 1), ''),
    'Traveler'
  ),
  coalesce(u.email, '')
from auth.users u
on conflict (id) do nothing;

-- ─── 2. Helper functions (pinned search_path, cacheable) ────────────────────

create or replace function public.is_trip_member(lookup_trip_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.trip_members
    where trip_id = lookup_trip_id and user_id = auth.uid()
  );
$$;

create or replace function public.is_trip_admin(lookup_trip_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.trip_members
    where trip_id = lookup_trip_id and user_id = auth.uid() and role = 'admin'
  );
$$;

-- True when the signed-in user shares at least one trip with [other].
create or replace function public.shares_trip_with(other uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.trip_members mine
    join public.trip_members theirs on theirs.trip_id = mine.trip_id
    where mine.user_id = auth.uid() and theirs.user_id = other
  );
$$;

-- ─── 3. Profile policies: only you and your trip-mates see your profile ─────

drop policy if exists "Profiles are viewable by authenticated users" on public.profiles;
drop policy if exists "Profiles visible to self and trip-mates" on public.profiles;
create policy "Profiles visible to self and trip-mates" on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.shares_trip_with(id));

drop policy if exists "Users can insert their own profile" on public.profiles;
create policy "Users can insert their own profile" on public.profiles
  for insert to authenticated
  with check (id = auth.uid());

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile" on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- ─── 4. Trip membership ─────────────────────────────────────────────────────

-- People join through join_trip_by_code(); direct inserts are only for a
-- creator adding themselves (create_trip_atomic does this already).
drop policy if exists "Trip creators or joining members can insert membership" on public.trip_members;
drop policy if exists "Trip creators can add themselves" on public.trip_members;
create policy "Trip creators can add themselves" on public.trip_members
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.trips t where t.id = trip_id and t.created_by = auth.uid())
  );

-- Members can leave; admins can remove others, but never the organiser.
drop policy if exists "Members can leave or admins can remove members" on public.trip_members;
create policy "Members can leave or admins can remove members" on public.trip_members
  for delete to authenticated
  using (
    user_id = auth.uid()
    or (
      public.is_trip_admin(trip_id)
      and user_id <> (select t.created_by from public.trips t where t.id = trip_id)
    )
  );

drop policy if exists "Trip admins can update trips" on public.trips;
create policy "Trip admins can update trips" on public.trips
  for update to authenticated
  using (created_by = auth.uid() or public.is_trip_admin(id))
  with check (created_by = auth.uid() or public.is_trip_admin(id));

-- ─── 5. Create / join RPCs ──────────────────────────────────────────────────

create or replace function public.create_trip_atomic(
  p_name text,
  p_destination text,
  p_description text,
  p_start_date date,
  p_end_date date,
  p_invite_code text
)
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_trip public.trips;
begin
  if v_uid is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  if coalesce(trim(p_name), '') = '' or coalesce(trim(p_destination), '') = '' then
    raise exception 'Trip name and destination are required' using errcode = '22023';
  end if;

  insert into public.trips (name, destination, description, start_date, end_date, invite_code, created_by)
  values (
    trim(p_name),
    trim(p_destination),
    nullif(trim(coalesce(p_description, '')), ''),
    p_start_date,
    p_end_date,
    upper(trim(p_invite_code)),
    v_uid
  )
  returning * into v_trip;

  insert into public.trip_members (trip_id, user_id, role)
  values (v_trip.id, v_uid, 'admin');

  return row_to_json(v_trip);
end;
$$;

create or replace function public.join_trip_by_code(p_invite_code text)
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_code text := upper(trim(coalesce(p_invite_code, '')));
  v_trip public.trips;
begin
  if v_uid is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;

  select * into v_trip from public.trips where invite_code = v_code;
  if v_trip.id is null then
    raise exception 'No trip found with code %', v_code using errcode = 'P0002';
  end if;

  insert into public.trip_members (trip_id, user_id, role)
  values (v_trip.id, v_uid, 'member')
  on conflict (trip_id, user_id) do nothing;

  return row_to_json(v_trip);
end;
$$;

revoke all on function public.create_trip_atomic(text, text, text, date, date, text) from public, anon;
grant execute on function public.create_trip_atomic(text, text, text, date, date, text) to authenticated;
revoke all on function public.join_trip_by_code(text) from public, anon;
grant execute on function public.join_trip_by_code(text) to authenticated;

-- ─── 6. Expenses ────────────────────────────────────────────────────────────

alter table public.expenses
  add column if not exists created_by uuid references auth.users(id) on delete set null default auth.uid();

-- The payer must be someone in the trip.
drop policy if exists "Members can insert expenses" on public.expenses;
create policy "Members can insert expenses" on public.expenses
  for insert to authenticated
  with check (
    public.is_trip_member(trip_id)
    and exists (select 1 from public.trip_members m where m.trip_id = expenses.trip_id and m.user_id = paid_by)
  );

-- Whoever logged it, whoever paid, a trip admin, or (for a settlement) the
-- person who was paid back can delete it.
drop policy if exists "Members can delete expenses" on public.expenses;
create policy "Members can delete expenses" on public.expenses
  for delete to authenticated
  using (
    public.is_trip_member(trip_id)
    and (
      created_by = auth.uid()
      or paid_by = auth.uid()
      or public.is_trip_admin(trip_id)
      or (
        split_type = 'settlement'
        and exists (select 1 from public.expense_splits s where s.expense_id = expenses.id and s.user_id = auth.uid())
      )
    )
  );

-- ─── 7. Polls ───────────────────────────────────────────────────────────────

drop policy if exists "Members can insert polls" on public.polls;
create policy "Members can insert polls" on public.polls
  for insert to authenticated
  with check (public.is_trip_member(trip_id) and created_by = auth.uid());

drop policy if exists "Poll creators or admins can update polls" on public.polls;
create policy "Poll creators or admins can update polls" on public.polls
  for update to authenticated
  using (created_by = auth.uid() or public.is_trip_admin(trip_id))
  with check (public.is_trip_member(trip_id));

drop policy if exists "Poll creators or admins can delete polls" on public.polls;
create policy "Poll creators or admins can delete polls" on public.polls
  for delete to authenticated
  using (created_by = auth.uid() or public.is_trip_admin(trip_id));

-- Only the poll's creator adds its options.
drop policy if exists "Members can insert poll options" on public.poll_options;
create policy "Members can insert poll options" on public.poll_options
  for insert to authenticated
  with check (
    exists (
      select 1 from public.polls
      where polls.id = poll_options.poll_id
        and polls.created_by = auth.uid()
        and public.is_trip_member(polls.trip_id)
    )
  );

-- Votes only on open polls.
drop policy if exists "Members can vote" on public.poll_votes;
create policy "Members can vote" on public.poll_votes
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.poll_options
      join public.polls on polls.id = poll_options.poll_id
      where poll_options.id = poll_votes.option_id
        and polls.is_active
        and public.is_trip_member(polls.trip_id)
    )
  );

create index if not exists idx_poll_votes_user on public.poll_votes(user_id);

-- ─── 8. Chat: you can only post as yourself ────────────────────────────────

drop policy if exists "Members can post messages" on public.messages;
create policy "Members can post messages" on public.messages
  for insert to authenticated
  with check (public.is_trip_member(trip_id) and sender_id = auth.uid()::text);

-- ─── 9. Realtime for every shared table ────────────────────────────────────

do $$
declare
  t text;
begin
  foreach t in array array[
    'trips', 'trip_members', 'itinerary_items', 'expenses', 'expense_splits',
    'packing_items', 'notes', 'polls', 'poll_options', 'poll_votes', 'messages'
  ] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end
$$;
