-- Osobní mapy – výlety a trasy (zastávky v pořadí, odškrtávání)
-- Spusť v Supabase → SQL Editor (dá se spustit i opakovaně).

create table if not exists public.trips (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name        text not null,
  emoji       text not null default '🧭',
  mode        text not null default 'foot' check (mode in ('foot', 'bike', 'car')),
  created_at  timestamptz not null default now()
);

create table if not exists public.trip_stops (
  id          uuid primary key default gen_random_uuid(),
  trip_id     uuid not null references public.trips(id) on delete cascade,
  position    integer not null default 0,
  name        text not null,
  category    text not null default 'jine',
  note        text not null default '',
  address     text not null default '',
  lat         double precision not null,
  lng         double precision not null,
  done        boolean not null default false,
  done_at     timestamptz,
  created_at  timestamptz not null default now()
);
create index if not exists trip_stops_trip_idx on public.trip_stops (trip_id, position);

-- Výlety jsou soukromé – vidí a mění je jen vlastník
alter table public.trips      enable row level security;
alter table public.trip_stops enable row level security;

drop policy if exists trips_all on public.trips;
create policy trips_all on public.trips for all to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

drop policy if exists trip_stops_all on public.trip_stops;
create policy trip_stops_all on public.trip_stops for all to authenticated
  using (exists (select 1 from public.trips t where t.id = trip_id and t.owner_id = auth.uid()))
  with check (exists (select 1 from public.trips t where t.id = trip_id and t.owner_id = auth.uid()));

grant select, insert, update, delete on public.trips      to authenticated;
grant select, insert, update, delete on public.trip_stops to authenticated;

notify pgrst, 'reload schema';
