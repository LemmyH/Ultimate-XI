-- Ultimate XI: private leagues, memberships and team submissions
-- First-release scope: private leagues only. Safe to rerun.
-- Run this migration in the Supabase SQL Editor before using the league screens.

create table if not exists public.private_leagues (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 3 and 40),
  invite_code text not null unique,
  owner_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.private_league_members (
  league_id uuid not null references public.private_leagues(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','member')),
  joined_at timestamptz not null default now(),
  primary key (league_id, user_id)
);

create table if not exists public.private_league_submissions (
  id uuid primary key default gen_random_uuid(),
  league_id uuid not null,
  user_id uuid not null,
  team_id uuid not null references public.user_teams(id) on delete cascade,
  submitted_at timestamptz not null default now(),
  unique (league_id, user_id),
  constraint private_league_submission_membership_fk
    foreign key (league_id, user_id)
    references public.private_league_members(league_id, user_id)
    on delete cascade
);

create index if not exists private_leagues_owner_idx
  on public.private_leagues(owner_id);
create index if not exists private_league_members_user_idx
  on public.private_league_members(user_id);
create index if not exists private_league_submissions_league_idx
  on public.private_league_submissions(league_id);

alter table public.private_leagues enable row level security;
alter table public.private_league_members enable row level security;
alter table public.private_league_submissions enable row level security;

-- SECURITY DEFINER helper avoids recursive RLS checks on league membership.
create or replace function public.is_private_league_member(p_league_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $member_check$
  select exists (
    select 1 from public.private_league_members m
    where m.league_id = p_league_id and m.user_id = auth.uid()
  );
$member_check$;
revoke all on function public.is_private_league_member(uuid) from public;
grant execute on function public.is_private_league_member(uuid) to authenticated;

drop policy if exists "Members can view their private leagues" on public.private_leagues;
create policy "Members can view their private leagues"
  on public.private_leagues for select to authenticated
  using (
    public.is_private_league_member(private_leagues.id)
  );

drop policy if exists "Members can view league membership" on public.private_league_members;
create policy "Members can view league membership"
  on public.private_league_members for select to authenticated
  using (
    public.is_private_league_member(private_league_members.league_id)
  );

drop policy if exists "League members can view submissions" on public.private_league_submissions;
create policy "League members can view submissions"
  on public.private_league_submissions for select to authenticated
  using (
    public.is_private_league_member(private_league_submissions.league_id)
  );

drop policy if exists "Users can submit their own team" on public.private_league_submissions;
create policy "Users can submit their own team"
  on public.private_league_submissions for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.private_league_members m
      where m.league_id = private_league_submissions.league_id
        and m.user_id = auth.uid()
    )
    and exists (
      select 1 from public.user_teams t
      where t.id = private_league_submissions.team_id
        and t.user_id = auth.uid()
    )
  );

drop policy if exists "Users can update their own team submission" on public.private_league_submissions;
create policy "Users can update their own team submission"
  on public.private_league_submissions for update to authenticated
  using (user_id = auth.uid())
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.user_teams t
      where t.id = private_league_submissions.team_id
        and t.user_id = auth.uid()
    )
  );

grant select on public.private_leagues, public.private_league_members,
  public.private_league_submissions to authenticated;
grant insert, update on public.private_league_submissions to authenticated;

-- Create a private league and automatically make its creator the owner/member.
create or replace function public.create_private_league(p_name text)
returns table (league_id uuid, league_name text, invite_code text)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_league_id uuid;
  v_code text;
  v_name text := trim(coalesce(p_name, ''));
begin
  if v_user_id is null then
    raise exception 'You must be signed in to create a league.';
  end if;
  if length(v_name) < 3 or length(v_name) > 40 then
    raise exception 'League name must be between 3 and 40 characters.';
  end if;

  loop
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8));
    exit when not exists (
      select 1 from public.private_leagues l where l.invite_code = v_code
    );
  end loop;

  insert into public.private_leagues(name, invite_code, owner_id)
  values (v_name, v_code, v_user_id)
  returning id into v_league_id;

  insert into public.private_league_members(league_id, user_id, role)
  values (v_league_id, v_user_id, 'owner');

  return query select v_league_id, v_name, v_code;
end;
$$;

-- Join using an invite code. Existing members can safely call this again.
create or replace function public.join_private_league(p_invite_code text)
returns table (league_id uuid, league_name text, member_role text)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_league public.private_leagues%rowtype;
begin
  if v_user_id is null then
    raise exception 'You must be signed in to join a league.';
  end if;

  select * into v_league
  from public.private_leagues l
  where l.invite_code = upper(trim(coalesce(p_invite_code, '')));

  if not found then
    raise exception 'That invite code was not recognised.';
  end if;

  insert into public.private_league_members(league_id, user_id, role)
  values (v_league.id, v_user_id, 'member')
  on conflict on constraint private_league_members_pkey do nothing;

  return query
    select v_league.id, v_league.name, m.role
    from public.private_league_members m
    where m.league_id = v_league.id and m.user_id = v_user_id;
end;
$$;

revoke all on function public.create_private_league(text) from public;
revoke all on function public.join_private_league(text) from public;
grant execute on function public.create_private_league(text) to authenticated;
grant execute on function public.join_private_league(text) to authenticated;
