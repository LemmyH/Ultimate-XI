-- Ultimate XI: rating-based private league match simulation.
-- Run once in the Supabase SQL Editor. Safe to rerun.
-- Future scheduled matches use the average overall rating in each submitted XI.
-- Existing played results are not changed.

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
  v_count integer := 0;
  v_fixture record;
  v_home_strength numeric;
  v_away_strength numeric;
  v_home_lambda numeric;
  v_away_lambda numeric;
  v_home_score integer;
  v_away_score integer;
  v_product numeric;
  v_threshold numeric;
  v_goals integer;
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

  for v_fixture in
    select f.id, f.home_user_id, f.away_user_id,
           hs.team_snapshot as home_snapshot,
           asub.team_snapshot as away_snapshot
    from public.private_league_fixtures f
    left join public.private_league_submissions hs
      on hs.league_id = f.league_id and hs.user_id = f.home_user_id
    left join public.private_league_submissions asub
      on asub.league_id = f.league_id and asub.user_id = f.away_user_id
    where f.league_id = p_league_id
      and f.round_number = v_round
      and f.status = 'scheduled'
  loop
    -- Use the saved overall rating for each player; missing ratings default to 50.
    select coalesce(avg(
      case
        when coalesce(player->'rating'->>'overall_rating', player->>'overall_rating', player->'ratings'->>'overall_rating') ~ '^[0-9]+(\.[0-9]+)?$'
        then greatest(1, least(100, (coalesce(player->'rating'->>'overall_rating', player->>'overall_rating', player->'ratings'->>'overall_rating'))::numeric))
        else 50
      end
    ), 50)
    into v_home_strength
    from jsonb_array_elements(coalesce(v_fixture.home_snapshot->'players', '[]'::jsonb)) as players(player);

    select coalesce(avg(
      case
        when coalesce(player->'rating'->>'overall_rating', player->>'overall_rating', player->'ratings'->>'overall_rating') ~ '^[0-9]+(\.[0-9]+)?$'
        then greatest(1, least(100, (coalesce(player->'rating'->>'overall_rating', player->>'overall_rating', player->'ratings'->>'overall_rating'))::numeric))
        else 50
      end
    ), 50)
    into v_away_strength
    from jsonb_array_elements(coalesce(v_fixture.away_snapshot->'players', '[]'::jsonb)) as players(player);

    -- A 10-point strength advantage shifts expected goals by about 0.35.
    -- Home advantage adds a small boost. Expected goals are kept in a sensible range.
    v_home_lambda := greatest(0.20, least(3.20, 1.35 + ((v_home_strength - v_away_strength) / 28.0) + 0.12));
    v_away_lambda := greatest(0.20, least(3.20, 1.35 + ((v_away_strength - v_home_strength) / 28.0)));

    -- Draw goals from Poisson distributions (Knuth algorithm).
    v_threshold := exp(-v_home_lambda);
    v_product := 1;
    v_goals := 0;
    loop
      v_goals := v_goals + 1;
      v_product := v_product * random();
      exit when v_product <= v_threshold;
    end loop;
    v_home_score := least(8, v_goals - 1);

    v_threshold := exp(-v_away_lambda);
    v_product := 1;
    v_goals := 0;
    loop
      v_goals := v_goals + 1;
      v_product := v_product * random();
      exit when v_product <= v_threshold;
    end loop;
    v_away_score := least(8, v_goals - 1);

    update public.private_league_fixtures
    set home_score = v_home_score,
        away_score = v_away_score,
        status = 'played',
        played_at = now()
    where id = v_fixture.id;

    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.simulate_private_league_round(uuid) from public;
grant execute on function public.simulate_private_league_round(uuid) to authenticated;
