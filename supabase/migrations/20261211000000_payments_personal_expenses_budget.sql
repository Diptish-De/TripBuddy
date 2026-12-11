-- TripBuddy: UPI payments, personal expenses and trip budgets.
-- Safe to run more than once (Supabase → SQL Editor → paste → Run).

-- ─── 1. UPI ID on profiles, so trip-mates can pay each other back ───────────

alter table public.profiles add column if not exists upi_id text;

alter table public.profiles drop constraint if exists profiles_upi_id_format;
alter table public.profiles add constraint profiles_upi_id_format
  check (upi_id is null or upi_id ~ '^[A-Za-z0-9._-]{2,255}@[A-Za-z][A-Za-z0-9.-]{1,63}$');

-- ─── 2. Personal expenses: only the person who logged them can see them ─────

alter table public.expenses add column if not exists is_personal boolean not null default false;

drop policy if exists "Members can view expenses" on public.expenses;
create policy "Members can view expenses" on public.expenses
  for select to authenticated
  using (public.is_trip_member(trip_id) and (not is_personal or paid_by = auth.uid()));

-- The payer must be in the trip; a personal expense is always your own.
drop policy if exists "Members can insert expenses" on public.expenses;
create policy "Members can insert expenses" on public.expenses
  for insert to authenticated
  with check (
    public.is_trip_member(trip_id)
    and exists (select 1 from public.trip_members m where m.trip_id = expenses.trip_id and m.user_id = paid_by)
    and (not is_personal or paid_by = auth.uid())
  );

-- Group expenses: whoever logged or paid it, a trip admin, or (for a
-- settlement) the person who was paid back. Personal ones: only the owner.
drop policy if exists "Members can delete expenses" on public.expenses;
create policy "Members can delete expenses" on public.expenses
  for delete to authenticated
  using (
    public.is_trip_member(trip_id)
    and (
      (is_personal and paid_by = auth.uid())
      or (
        not is_personal
        and (
          created_by = auth.uid()
          or paid_by = auth.uid()
          or public.is_trip_admin(trip_id)
          or (
            split_type = 'settlement'
            and exists (select 1 from public.expense_splits s where s.expense_id = expenses.id and s.user_id = auth.uid())
          )
        )
      )
    )
  );

-- Splits follow their expense (the expenses policy above hides personal ones),
-- and a personal expense can only be split to its owner.
drop policy if exists "Members can insert splits" on public.expense_splits;
create policy "Members can insert splits" on public.expense_splits
  for insert to authenticated
  with check (
    exists (
      select 1 from public.expenses e
      where e.id = expense_splits.expense_id
        and public.is_trip_member(e.trip_id)
        and (not e.is_personal or expense_splits.user_id = e.paid_by)
    )
  );

-- ─── 3. Optional trip budget ────────────────────────────────────────────────

alter table public.trips add column if not exists budget numeric(12,2);

alter table public.trips drop constraint if exists trips_budget_positive;
alter table public.trips add constraint trips_budget_positive check (budget is null or budget > 0);

-- ─── 4. Live updates when a trip-mate adds their UPI ID ─────────────────────

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'profiles'
  ) then
    alter publication supabase_realtime add table public.profiles;
  end if;
end
$$;

-- Make the API see the new columns straight away.
notify pgrst, 'reload schema';
