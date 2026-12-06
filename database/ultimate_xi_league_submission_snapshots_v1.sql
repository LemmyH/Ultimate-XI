-- Ultimate XI: store a read-only team snapshot with each league submission.
-- Run once in Supabase SQL Editor. Safe to rerun.

alter table public.private_league_submissions
  add column if not exists team_snapshot jsonb;

-- Backfill any submissions already created from the owner's saved team.
update public.private_league_submissions s
set team_snapshot = jsonb_build_object(
  'team_name', t.team_name,
  'formation', t.formation,
  'captain', t.captain,
  'players', t.players
)
from public.user_teams t
where s.team_id = t.id
  and s.team_snapshot is null;

-- League members can see the submitted snapshot, without needing access
-- to another member's private saved-team record.
