-- Ultimate XI: add home-and-away return fixtures to an existing league.
-- Run once in Supabase SQL Editor. Safe to rerun.

create or replace function public.generate_private_league_return_fixtures(p_league_id uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_owner_id uuid;
  v_max_round integer;
  v_created integer := 0;
begin
  if v_user_id is null then raise exception 'You must be signed in.'; end if;

  select owner_id into v_owner_id
  from public.private_leagues where id = p_league_id;
  if v_owner_id is null then raise exception 'League not found.'; end if;
  if v_owner_id <> v_user_id then raise exception 'Only the league owner can generate return fixtures.'; end if;

  select coalesce(max(round_number),0) into v_max_round
  from public.private_league_fixtures where league_id = p_league_id;
  if v_max_round = 0 then raise exception 'Generate the first set of fixtures before return fixtures.'; end if;

  insert into public.private_league_fixtures(league_id,round_number,home_user_id,away_user_id)
  select p_league_id, v_max_round + first_leg.round_number, first_leg.away_user_id, first_leg.home_user_id
  from (
    select distinct on (home_user_id,away_user_id)
      round_number,home_user_id,away_user_id
    from public.private_league_fixtures
    where league_id = p_league_id
      and not exists (
        select 1 from public.private_league_fixtures reverse_leg
        where reverse_leg.league_id = p_league_id
          and reverse_leg.home_user_id = private_league_fixtures.away_user_id
          and reverse_leg.away_user_id = private_league_fixtures.home_user_id
      )
    order by home_user_id,away_user_id,round_number
  ) first_leg;

  get diagnostics v_created = row_count;
  if v_created = 0 then raise exception 'Return fixtures have already been generated.'; end if;
  return v_created;
end;
$$;

revoke all on function public.generate_private_league_return_fixtures(uuid) from public;
grant execute on function public.generate_private_league_return_fixtures(uuid) to authenticated;
