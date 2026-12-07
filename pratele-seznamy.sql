-- Osobní mapy – přátelé, reakce, pozvánky a společné seznamy
-- Spusť celé najednou v Supabase → SQL Editor. Dá se spustit i opakovaně.

------------------------------------------------------------------
-- 1) Schránka: kromě míst i reakce a pozvánky do seznamů
------------------------------------------------------------------
alter table public.shares add column if not exists kind    text not null default 'places';
alter table public.shares add column if not exists message text not null default '';
alter table public.shares alter column places set default '[]'::jsonb;
alter table public.shares drop constraint if exists shares_places_check;
alter table public.shares add constraint shares_places_check
  check (kind <> 'places' or jsonb_array_length(places) between 1 and 500);

------------------------------------------------------------------
-- 2) Přátelé
------------------------------------------------------------------
create table if not exists public.friendships (
  id               uuid primary key default gen_random_uuid(),
  requester_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  requester_email  text not null,
  requester_name   text not null default '',
  addressee_email  text not null,
  addressee_id     uuid references auth.users(id) on delete cascade,
  addressee_name   text not null default '',
  status           text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at       timestamptz not null default now(),
  unique (requester_id, addressee_email)
);
create index if not exists friendships_addressee_idx on public.friendships (lower(addressee_email));

alter table public.friendships enable row level security;
drop policy if exists friendships_select on public.friendships;
drop policy if exists friendships_insert on public.friendships;
drop policy if exists friendships_update on public.friendships;
drop policy if exists friendships_delete on public.friendships;

create policy friendships_select on public.friendships for select to authenticated
  using (requester_id = auth.uid() or addressee_id = auth.uid()
         or lower(addressee_email) = lower(auth.jwt() ->> 'email'));
create policy friendships_insert on public.friendships for insert to authenticated
  with check (requester_id = auth.uid() and status = 'pending' and addressee_id is null);
-- přijmout může jen ten, komu je žádost určená
create policy friendships_update on public.friendships for update to authenticated
  using (lower(addressee_email) = lower(auth.jwt() ->> 'email'))
  with check (addressee_id = auth.uid());
create policy friendships_delete on public.friendships for delete to authenticated
  using (requester_id = auth.uid() or addressee_id = auth.uid()
         or lower(addressee_email) = lower(auth.jwt() ->> 'email'));

grant select, insert, update, delete on public.friendships to authenticated;

-- (pomocná funkce, aktuálně nepoužitá)
create or replace function public.is_friend(other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester_id = auth.uid() and f.addressee_id = other)
        or (f.addressee_id = auth.uid() and f.requester_id = other))
  );
$$;

-- Přátelé NEvidí automaticky cizí místa – jen to, co jim kdo pošle přes Sdílet
drop policy if exists places_select_friends on public.places;

------------------------------------------------------------------
-- 3) Společné seznamy
------------------------------------------------------------------
create table if not exists public.lists (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name        text not null,
  emoji       text not null default '📍',
  created_at  timestamptz not null default now()
);

create table if not exists public.list_members (
  list_id   uuid not null references public.lists(id) on delete cascade,
  email     text not null,
  added_at  timestamptz not null default now(),
  primary key (list_id, email)
);

create table if not exists public.list_items (
  id             uuid primary key default gen_random_uuid(),
  list_id        uuid not null references public.lists(id) on delete cascade,
  added_by       uuid not null default auth.uid() references auth.users(id) on delete cascade,
  added_by_name  text not null default '',
  name           text not null,
  category       text not null default 'jine',
  note           text not null default '',
  address        text not null default '',
  lat            double precision not null,
  lng            double precision not null,
  created_at     timestamptz not null default now()
);
create index if not exists list_items_list_idx on public.list_items (list_id);

create or replace function public.is_list_owner(lid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.lists l where l.id = lid and l.owner_id = auth.uid());
$$;

create or replace function public.is_list_member(lid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_list_owner(lid) or exists (
    select 1 from public.list_members m
    where m.list_id = lid and lower(m.email) = lower(auth.jwt() ->> 'email')
  );
$$;

alter table public.lists        enable row level security;
alter table public.list_members enable row level security;
alter table public.list_items   enable row level security;

drop policy if exists lists_select on public.lists;
drop policy if exists lists_insert on public.lists;
drop policy if exists lists_update on public.lists;
drop policy if exists lists_delete on public.lists;
-- vlastník přímo podle sloupce: funkce by čerstvě vložený řádek ještě neviděla
create policy lists_select on public.lists for select to authenticated
  using (owner_id = auth.uid() or public.is_list_member(id));
create policy lists_insert on public.lists for insert to authenticated with check (owner_id = auth.uid());
create policy lists_update on public.lists for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy lists_delete on public.lists for delete to authenticated using (owner_id = auth.uid());

drop policy if exists list_members_select on public.list_members;
drop policy if exists list_members_insert on public.list_members;
drop policy if exists list_members_delete on public.list_members;
create policy list_members_select on public.list_members for select to authenticated using (public.is_list_member(list_id));
create policy list_members_insert on public.list_members for insert to authenticated with check (public.is_list_owner(list_id));
-- vlastník může kohokoli odebrat, člen může odejít sám
create policy list_members_delete on public.list_members for delete to authenticated
  using (public.is_list_owner(list_id) or lower(email) = lower(auth.jwt() ->> 'email'));

drop policy if exists list_items_select on public.list_items;
drop policy if exists list_items_insert on public.list_items;
drop policy if exists list_items_delete on public.list_items;
create policy list_items_select on public.list_items for select to authenticated using (public.is_list_member(list_id));
create policy list_items_insert on public.list_items for insert to authenticated
  with check (public.is_list_member(list_id) and added_by = auth.uid());
create policy list_items_delete on public.list_items for delete to authenticated using (public.is_list_member(list_id));

grant select, insert, update, delete on public.lists        to authenticated;
grant select, insert, delete         on public.list_members to authenticated;
grant select, insert, delete         on public.list_items   to authenticated;

-- Supabase si znovu načte strukturu tabulek (jinak může hlásit „column … not found in schema cache“)
notify pgrst, 'reload schema';
