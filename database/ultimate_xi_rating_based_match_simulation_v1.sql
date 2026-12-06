-- Ultimate XI: position- and attribute-based private league match simulation.
-- Safe to rerun. Existing played results are not changed.

alter table public.private_league_fixtures
  add column if not exists match_report jsonb;
-- Uses each submitted slot's playerId and position to load the player's attributes.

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
  v_home_attack numeric;
  v_home_midfield numeric;
  v_home_defence numeric;
  v_home_goalkeeping numeric;
  v_away_attack numeric;
  v_away_midfield numeric;
  v_away_defence numeric;
  v_away_goalkeeping numeric;
  v_home_defenders numeric;
  v_home_midfielders numeric;
  v_home_forwards numeric;
  v_away_defenders numeric;
  v_away_midfielders numeric;
  v_away_forwards numeric;
  v_home_lambda numeric;
  v_away_lambda numeric;
  v_home_score integer;
  v_away_score integer;
  v_product numeric;
  v_threshold numeric;
  v_goals integer;
  v_report jsonb;
  v_events jsonb;
  v_event_team text;
  v_goal_index integer;
  v_player_name text;
  v_assist_name text;
  v_motm_name text;
  v_home_shots integer;
  v_away_shots integer;
  v_home_possession integer;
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
           aus.team_snapshot as away_snapshot
    from public.private_league_fixtures f
    left join public.private_league_submissions hs
      on hs.league_id = f.league_id and hs.user_id = f.home_user_id
    left join public.private_league_submissions aus
      on aus.league_id = f.league_id and aus.user_id = f.away_user_id
    where f.league_id = p_league_id
      and f.round_number = v_round
      and f.status = 'scheduled'
  loop
    -- Home XI: calculate separate attack, midfield, defence and goalkeeper strengths.
    select
      coalesce(avg(score) filter (where grp = 'FWD'), 50),
      coalesce(avg(score) filter (where grp = 'MID'), 50),
      coalesce(avg(score) filter (where grp = 'DEF'), 50),
      coalesce(avg(score) filter (where grp = 'GK'), 50)
    into v_home_attack, v_home_midfield, v_home_defence, v_home_goalkeeping
    from (
      select
        case
          when upper(coalesce(e.player->>'pos','')) = 'GK' then 'GK'
          when upper(coalesce(e.player->>'pos','')) in ('LB','LCB','CB','RCB','RB','LWB','RWB') then 'DEF'
          when upper(coalesce(e.player->>'pos','')) in ('CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM') then 'MID'
          else 'FWD'
        end as grp,
        case
          when upper(coalesce(e.player->>'pos','')) = 'GK' then
            (coalesce(pa.goalkeeping,50)*0.55 + coalesce(pa.aerial,50)*0.15 + coalesce(pa.composure,50)*0.10 + coalesce(pa.passing,50)*0.10 + coalesce(pa.physical,50)*0.10)
          when upper(coalesce(e.player->>'pos','')) in ('LB','LCB','CB','RCB','RB','LWB','RWB') then
            (coalesce(pa.defending,50)*0.35 + coalesce(pa.physical,50)*0.20 + coalesce(pa.aerial,50)*0.15 + coalesce(pa.pace,50)*0.10 + coalesce(pa.composure,50)*0.10 + coalesce(pa.work_rate,50)*0.10)
          when upper(coalesce(e.player->>'pos','')) in ('CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM') then
            (coalesce(pa.passing,50)*0.25 + coalesce(pa.dribbling,50)*0.20 + coalesce(pa.work_rate,50)*0.15 + coalesce(pa.composure,50)*0.15 + coalesce(pa.physical,50)*0.10 + coalesce(pa.defending,50)*0.10 + coalesce(pa.shooting,50)*0.05)
          else
            (coalesce(pa.shooting,50)*0.30 + coalesce(pa.dribbling,50)*0.20 + coalesce(pa.pace,50)*0.20 + coalesce(pa.composure,50)*0.10 + coalesce(pa.physical,50)*0.10 + coalesce(pa.work_rate,50)*0.05 + coalesce(pa.passing,50)*0.05)
        end as score
      from jsonb_array_elements(coalesce(v_fixture.home_snapshot->'players','[]'::jsonb)) e(player)
      left join public.player_attributes pa
        on pa.player_id = case when coalesce(e.player->>'playerId','') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then (e.player->>'playerId')::uuid else null end
    ) x;

    -- Away XI: same attribute model.
    select
      coalesce(avg(score) filter (where grp = 'FWD'), 50),
      coalesce(avg(score) filter (where grp = 'MID'), 50),
      coalesce(avg(score) filter (where grp = 'DEF'), 50),
      coalesce(avg(score) filter (where grp = 'GK'), 50)
    into v_away_attack, v_away_midfield, v_away_defence, v_away_goalkeeping
    from (
      select
        case
          when upper(coalesce(e.player->>'pos','')) = 'GK' then 'GK'
          when upper(coalesce(e.player->>'pos','')) in ('LB','LCB','CB','RCB','RB','LWB','RWB') then 'DEF'
          when upper(coalesce(e.player->>'pos','')) in ('CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM') then 'MID'
          else 'FWD'
        end as grp,
        case
          when upper(coalesce(e.player->>'pos','')) = 'GK' then
            (coalesce(pa.goalkeeping,50)*0.55 + coalesce(pa.aerial,50)*0.15 + coalesce(pa.composure,50)*0.10 + coalesce(pa.passing,50)*0.10 + coalesce(pa.physical,50)*0.10)
          when upper(coalesce(e.player->>'pos','')) in ('LB','LCB','CB','RCB','RB','LWB','RWB') then
            (coalesce(pa.defending,50)*0.35 + coalesce(pa.physical,50)*0.20 + coalesce(pa.aerial,50)*0.15 + coalesce(pa.pace,50)*0.10 + coalesce(pa.composure,50)*0.10 + coalesce(pa.work_rate,50)*0.10)
          when upper(coalesce(e.player->>'pos','')) in ('CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM') then
            (coalesce(pa.passing,50)*0.25 + coalesce(pa.dribbling,50)*0.20 + coalesce(pa.work_rate,50)*0.15 + coalesce(pa.composure,50)*0.15 + coalesce(pa.physical,50)*0.10 + coalesce(pa.defending,50)*0.10 + coalesce(pa.shooting,50)*0.05)
          else
            (coalesce(pa.shooting,50)*0.30 + coalesce(pa.dribbling,50)*0.20 + coalesce(pa.pace,50)*0.20 + coalesce(pa.composure,50)*0.10 + coalesce(pa.physical,50)*0.10 + coalesce(pa.work_rate,50)*0.05 + coalesce(pa.passing,50)*0.05)
        end as score
      from jsonb_array_elements(coalesce(v_fixture.away_snapshot->'players','[]'::jsonb)) e(player)
      left join public.player_attributes pa
        on pa.player_id = case when coalesce(e.player->>'playerId','') ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then (e.player->>'playerId')::uuid else null end
    ) x;

    -- Count the submitted XI's positional structure to model formation balance.
    select
      count(*) filter (where upper(coalesce(player->>'pos','')) in ('LB','LCB','CB','RCB','RB','LWB','RWB')),
      count(*) filter (where upper(coalesce(player->>'pos','')) in ('CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM')),
      count(*) filter (where upper(coalesce(player->>'pos','')) not in ('GK','LB','LCB','CB','RCB','RB','LWB','RWB','CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM'))
    into v_home_defenders, v_home_midfielders, v_home_forwards
    from jsonb_array_elements(coalesce(v_fixture.home_snapshot->'players','[]'::jsonb)) as squad(player);

    select
      count(*) filter (where upper(coalesce(player->>'pos','')) in ('LB','LCB','CB','RCB','RB','LWB','RWB')),
      count(*) filter (where upper(coalesce(player->>'pos','')) in ('CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM')),
      count(*) filter (where upper(coalesce(player->>'pos','')) not in ('GK','LB','LCB','CB','RCB','RB','LWB','RWB','CDM','DM','LDM','RDM','CM','LCM','RCM','LM','RM','CAM'))
    into v_away_defenders, v_away_midfielders, v_away_forwards
    from jsonb_array_elements(coalesce(v_fixture.away_snapshot->'players','[]'::jsonb)) as squad(player);

    -- Attack is tested against the opponent's defensive unit; midfield contributes to both phases.
    -- More forwards increase attacking pressure; extra defenders improve resistance.
    -- Midfield numbers add control. Effects are deliberately modest and capped.
    v_home_lambda := greatest(0.15, least(3.50,
      1.35 + ((v_home_attack*0.55 + v_home_midfield*0.20 - v_away_defence*0.35 - v_away_goalkeeping*0.25) / 35.0)
      + ((v_home_midfield-v_away_midfield)/100.0)
      + ((v_home_forwards-3)*0.055) + ((v_home_midfielders-3)*0.025) - ((v_home_defenders-4)*0.035)
      - ((v_away_defenders-4)*0.025) - ((v_away_midfielders-3)*0.015) + 0.10));
    v_away_lambda := greatest(0.15, least(3.50,
      1.35 + ((v_away_attack*0.55 + v_away_midfield*0.20 - v_home_defence*0.35 - v_home_goalkeeping*0.25) / 35.0)
      + ((v_away_midfield-v_home_midfield)/100.0)
      + ((v_away_forwards-3)*0.055) + ((v_away_midfielders-3)*0.025) - ((v_away_defenders-4)*0.035)
      - ((v_home_defenders-4)*0.025) - ((v_home_midfielders-3)*0.015)));

    -- Poisson goal distribution.
    v_threshold := exp(-v_home_lambda); v_product := 1; v_goals := 0;
    loop
      v_goals := v_goals + 1; v_product := v_product * random();
      exit when v_product <= v_threshold;
    end loop;
    v_home_score := least(8, v_goals - 1);

    v_threshold := exp(-v_away_lambda); v_product := 1; v_goals := 0;
    loop
      v_goals := v_goals + 1; v_product := v_product * random();
      exit when v_product <= v_threshold;
    end loop;
    v_away_score := least(8, v_goals - 1);

    -- Build a lightweight match report using the submitted player names.
    v_events := '[]'::jsonb;
    if v_home_score > 0 then
      for v_goal_index in 1..v_home_score loop
        select coalesce(player->>'name', player->>'playerName', 'Home player')
          into v_player_name
        from jsonb_array_elements(coalesce(v_fixture.home_snapshot->'players','[]'::jsonb)) as squad(player)
        where upper(coalesce(player->>'pos','')) <> 'GK'
        order by random() limit 1;
        select coalesce(player->>'name', player->>'playerName', 'Teammate')
          into v_assist_name
        from jsonb_array_elements(coalesce(v_fixture.home_snapshot->'players','[]'::jsonb)) as squad(player)
        where upper(coalesce(player->>'pos','')) <> 'GK'
          and coalesce(player->>'name', player->>'playerName','') <> coalesce(v_player_name,'')
        order by random() limit 1;
        v_events := v_events || jsonb_build_array(jsonb_build_object(
          'minute', 1 + floor(random()*90)::integer,
          'team', 'home', 'type', 'goal',
          'player', coalesce(v_player_name,'Home player'),
          'assist', case when random() < 0.78 then coalesce(v_assist_name,'') else null end
        ));
      end loop;
    end if;
    if v_away_score > 0 then
      for v_goal_index in 1..v_away_score loop
        select coalesce(player->>'name', player->>'playerName', 'Away player')
          into v_player_name
        from jsonb_array_elements(coalesce(v_fixture.away_snapshot->'players','[]'::jsonb)) as squad(player)
        where upper(coalesce(player->>'pos','')) <> 'GK'
        order by random() limit 1;
        select coalesce(player->>'name', player->>'playerName', 'Teammate')
          into v_assist_name
        from jsonb_array_elements(coalesce(v_fixture.away_snapshot->'players','[]'::jsonb)) as squad(player)
        where upper(coalesce(player->>'pos','')) <> 'GK'
          and coalesce(player->>'name', player->>'playerName','') <> coalesce(v_player_name,'')
        order by random() limit 1;
        v_events := v_events || jsonb_build_array(jsonb_build_object(
          'minute', 1 + floor(random()*90)::integer,
          'team', 'away', 'type', 'goal',
          'player', coalesce(v_player_name,'Away player'),
          'assist', case when random() < 0.78 then coalesce(v_assist_name,'') else null end
        ));
      end loop;
    end if;

    v_home_shots := greatest(v_home_score, v_home_score + 2 + floor(random()*9)::integer);
    v_away_shots := greatest(v_away_score, v_away_score + 2 + floor(random()*9)::integer);
    v_home_possession := 35 + floor(random()*31)::integer;

    select coalesce(player->>'name', player->>'playerName', 'Home player')
      into v_motm_name
    from jsonb_array_elements(coalesce(v_fixture.home_snapshot->'players','[]'::jsonb) ||
                              coalesce(v_fixture.away_snapshot->'players','[]'::jsonb)) as squad(player)
    where upper(coalesce(player->>'pos','')) <> 'GK'
    order by random() limit 1;

    v_report := jsonb_build_object(
      'home', jsonb_build_object('shots',v_home_shots,'possession',v_home_possession),
      'away', jsonb_build_object('shots',v_away_shots,'possession',100-v_home_possession),
      'events', v_events,
      'man_of_the_match', coalesce(v_motm_name,'Not available')
    );

    update public.private_league_fixtures
    set home_score = v_home_score, away_score = v_away_score,
        match_report = v_report,
        status = 'played', played_at = now()
    where id = v_fixture.id;
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.simulate_private_league_round(uuid) from public;
grant execute on function public.simulate_private_league_round(uuid) to authenticated;
