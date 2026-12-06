-- Ultimate XI: private league fixtures and match simulation.
-- Run once in Supabase SQL Editor. Safe to rerun.

create table if not exists public.private_league_fixtures (
  id uuid primary key default gen_random_uuid(),
  league_id uuid not null references public.private_leagues(id) on delete cascade,
  round_number integer not null check (round_number > 0),
  home_user_id uuid not null references auth.users(id) on delete cascade,
  away_user_id uuid not null references auth.users(id) on delete cascade,
  home_score integer,
  away_score integer,
  status text not null default 'scheduled' check (status in ('scheduled','played')),
  played_at timestamptz,
  created_at timestamptz not null default now(),
  constraint private_league_fixture_distinct_teams check (home_user_id <> away_user_id),
  constraint private_league_fixture_scores check (
    (status = 'scheduled' and home_score is null and away_score is null and played_at is null)
    or
    (status = 'played' and home_score between 0 and 5 and away_score between 0 and 5 and played_at is not null)
  ),
  unique (league_id, round_number, home_user_id, away_user_id)
);

create index if not exists private_league_fixtures_league_round_idx
  on public.private_league_fixtures(league_id, round_number);

alter table public.private_league_fixtures enable row level security;

drop policy if exists "League members can view fixtures" on public.private_league_fixtures;
create policy "League members can view fixtures"
  on public.private_league_fixtures for select to authenticated
  using (public.is_private_league_member(league_id));

grant select on public.private_league_fixtures to authenticated;

-- Generate a single round-robin schedule. The league owner can do this once,
-- after at least two members have submitted teams.
create or replace function public.generate_private_league_fixtures(p_league_id uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_owner_id uuid;
  v_teams uuid[];
  v_team_count integer;
  v_round_count integer;
  v_round integer;
  v_pair integer;
  v_home uuid;
  v_away uuid;
  v_created integer := 0;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;

  select owner_id into v_owner_id
  from public.private_leagues where id = p_league_id;
  if v_owner_id is null then raise exception 'League not found.'; end if;
  if v_owner_id <> v_user_id then raise exception 'Only the league owner can generate fixtures.'; end if;

  if exists(select 1 from public.private_league_fixtures where league_id = p_league_id) then
    raise exception 'Fixtures have already been generated for this league.';
  end if;

  select array_agg(s.user_id order by s.submitted_at, s.user_id)
  into v_teams
  from public.private_league_submissions s
  where s.league_id = p_league_id;

  v_team_count := coalesce(array_length(v_teams,1),0);
  if v_team_count < 2 then raise exception 'At least two members must submit teams first.'; end if;

  if v_team_count % 2 = 1 then v_teams := array_append(v_teams, null); end if;
  v_round_count := array_length(v_teams,1) - 1;

  for v_round in 1..v_round_count loop
    for v_pair in 1..(array_length(v_teams,1)/2) loop
      v_home := v_teams[v_pair];
      v_away := v_teams[array_length(v_teams,1)-v_pair+1];
      if v_home is not null and v_away is not null then
        if (v_round + v_pair) % 2 = 0 then
          insert into public.private_league_fixtures(league_id,round_number,home_user_id,away_user_id)
          values (p_league_id,v_round,v_home,v_away);
        else
          insert into public.private_league_fixtures(league_id,round_number,home_user_id,away_user_id)
          values (p_league_id,v_round,v_away,v_home);
        end if;
        v_created := v_created + 1;
      end if;
    end loop;

    -- Circle rotation: keep the first team fixed and rotate the remaining teams.
    v_teams := v_teams[1:1] || v_teams[array_length(v_teams,1):array_length(v_teams,1)] || v_teams[2:array_length(v_teams,1)-1];
  end loop;

  return v_created;
end;
$$;

-- The owner simulates all scheduled matches in the next unplayed round.
create or replace function public.simulate_private_league_round(p_league_id uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_owner_id uuid;
  v_round integer;
  v_count integer;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;

  select owner_id into v_owner_id
  from public.private_leagues where id = p_league_id;
  if v_owner_id is null then raise exception 'League not found.'; end if;
  if v_owner_id <> v_user_id then raise exception 'Only the league owner can simulate matches.'; end if;

  select min(round_number) into v_round
  from public.private_league_fixtures
  where league_id = p_league_id and status = 'scheduled';

  if v_round is null then raise exception 'There are no scheduled matches remaining.'; end if;

  update public.private_league_fixtures
  set home_score = floor(random()*6)::integer,
      away_score = floor(random()*6)::integer,
      status = 'played',
      played_at = now()
  where league_id = p_league_id
    and round_number = v_round
    and status = 'scheduled';

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke all on function public.generate_private_league_fixtures(uuid) from public;
revoke all on function public.simulate_private_league_round(uuid) from public;
grant execute on function public.generate_private_league_fixtures(uuid) to authenticated;
grant execute on function public.simulate_private_league_round(uuid) to authenticated;
