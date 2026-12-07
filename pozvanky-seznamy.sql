-- Osobní mapy – pozvánky do společných seznamů se musí přijmout
-- Spusť v Supabase → SQL Editor (dá se spustit i opakovaně).

-- Stav členství: pozvaný (pending) / přijatý (accepted) + kdo zval
alter table public.list_members add column if not exists status text not null default 'pending';
alter table public.list_members add column if not exists invited_by_name text not null default '';
alter table public.list_members drop constraint if exists list_members_status_check;
alter table public.list_members add constraint list_members_status_check check (status in ('pending', 'accepted'));

-- Vlastníci seznamů jsou samozřejmě přijatí
update public.list_members m set status = 'accepted'
from public.lists l, auth.users u
where l.id = m.list_id and u.id = l.owner_id and lower(u.email) = lower(m.email);

-- Člen = vlastník nebo někdo, kdo pozvánku PŘIJAL
create or replace function public.is_list_member(lid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_list_owner(lid) or exists (
    select 1 from public.list_members m
    where m.list_id = lid and m.status = 'accepted'
      and lower(m.email) = lower(auth.jwt() ->> 'email')
  );
$$;

-- Pozvaný (zatím nepřijal) – smí vidět jen název seznamu kvůli pozvánce
create or replace function public.is_list_invitee(lid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.list_members m
    where m.list_id = lid and lower(m.email) = lower(auth.jwt() ->> 'email')
  );
$$;

drop policy if exists lists_select on public.lists;
create policy lists_select on public.lists for select to authenticated
  using (owner_id = auth.uid() or public.is_list_member(id) or public.is_list_invitee(id));

drop policy if exists list_members_select on public.list_members;
drop policy if exists list_members_insert on public.list_members;
drop policy if exists list_members_update on public.list_members;
-- členové vidí všechny členy, pozvaný jen svou vlastní pozvánku
create policy list_members_select on public.list_members for select to authenticated
  using (public.is_list_member(list_id) or lower(email) = lower(auth.jwt() ->> 'email'));
-- vlastník zve (vždy jako „pending“), sám sebe může přidat rovnou jako přijatého
create policy list_members_insert on public.list_members for insert to authenticated
  with check (public.is_list_owner(list_id)
              and (status = 'pending' or lower(email) = lower(auth.jwt() ->> 'email')));
-- pozvánku přijme jen ten, komu patří
create policy list_members_update on public.list_members for update to authenticated
  using (lower(email) = lower(auth.jwt() ->> 'email'))
  with check (lower(email) = lower(auth.jwt() ->> 'email') and status = 'accepted');

grant update on public.list_members to authenticated;

notify pgrst, 'reload schema';
