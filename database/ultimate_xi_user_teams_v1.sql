-- Ultimate XI: account-owned saved teams
-- Run once in the Supabase SQL Editor.
-- Each signed-in user can only read and manage their own saved teams.

create table if not exists public.user_teams (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  team_name text not null check (length(trim(team_name)) between 1 and 40),
  formation text not null default '4-3-3',
  captain text,
  players jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_teams_players_array check (jsonb_typeof(players) = 'array')
);

create index if not exists user_teams_user_id_idx
  on public.user_teams(user_id);

create unique index if not exists user_teams_user_name_unique_idx
  on public.user_teams(user_id, lower(team_name));

alter table public.user_teams enable row level security;

drop policy if exists "Users can view their own teams" on public.user_teams;
create policy "Users can view their own teams"
  on public.user_teams for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users can create their own teams" on public.user_teams;
create policy "Users can create their own teams"
  on public.user_teams for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can update their own teams" on public.user_teams;
create policy "Users can update their own teams"
  on public.user_teams for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete their own teams" on public.user_teams;
create policy "Users can delete their own teams"
  on public.user_teams for delete
  to authenticated
  using (auth.uid() = user_id);

grant select, insert, update, delete on public.user_teams to authenticated;
