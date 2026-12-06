-- Ultimate XI: secure administrator access
-- Run once in the Supabase SQL Editor.
-- This grants admin write access only to the confirmed account UUID supplied for setup.

create table if not exists public.ultimate_xi_admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.ultimate_xi_admin_users enable row level security;

drop policy if exists "Admins can read their own admin record" on public.ultimate_xi_admin_users;
create policy "Admins can read their own admin record"
on public.ultimate_xi_admin_users
for select to authenticated
using (user_id = auth.uid());

create or replace function public.ultimate_xi_is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.ultimate_xi_admin_users
    where user_id = auth.uid()
  );
$$;

revoke all on function public.ultimate_xi_is_admin() from public;
grant execute on function public.ultimate_xi_is_admin() to authenticated;

insert into public.ultimate_xi_admin_users (user_id)
values ('86be7a69-4868-414f-a612-4b4318d328a5'::uuid)
on conflict (user_id) do nothing;

grant select on public.ultimate_xi_admin_users to authenticated;

drop policy if exists "Admins can manage countries" on public.countries;
create policy "Admins can manage countries" on public.countries
for all to authenticated
using (public.ultimate_xi_is_admin())
with check (public.ultimate_xi_is_admin());

drop policy if exists "Admins can manage players" on public.players;
create policy "Admins can manage players" on public.players
for all to authenticated
using (public.ultimate_xi_is_admin())
with check (public.ultimate_xi_is_admin());

drop policy if exists "Admins can manage player attributes" on public.player_attributes;
create policy "Admins can manage player attributes" on public.player_attributes
for all to authenticated
using (public.ultimate_xi_is_admin())
with check (public.ultimate_xi_is_admin());

drop policy if exists "Admins can manage player careers" on public.player_careers;
create policy "Admins can manage player careers" on public.player_careers
for all to authenticated
using (public.ultimate_xi_is_admin())
with check (public.ultimate_xi_is_admin());

drop policy if exists "Admins can manage player honours" on public.player_honours;
create policy "Admins can manage player honours" on public.player_honours
for all to authenticated
using (public.ultimate_xi_is_admin())
with check (public.ultimate_xi_is_admin());

grant insert, update, delete on public.countries, public.players, public.player_attributes, public.player_careers, public.player_honours to authenticated;
