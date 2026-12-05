-- Ultimate XI: player profile database
-- Run this migration in Supabase SQL Editor. This creates the profile layer;
-- it does not import player records or connect the website to Supabase yet.

create extension if not exists pgcrypto;

create table if not exists public.countries (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  iso2 char(2) unique,
  flag_emoji text,
  created_at timestamptz not null default now()
);

create table if not exists public.players (
  id uuid primary key default gen_random_uuid(),
  full_name text not null,
  display_name text,
  date_of_birth date,
  country_id uuid references public.countries(id) on delete set null,
  primary_position text not null,
  secondary_positions text[] not null default '{}',
  preferred_foot text check (preferred_foot in ('Left', 'Right', 'Both')),
  playing_era text,
  image_url text,
  biography text,
  data_source text,
  source_url text,
  verified_at timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint players_full_name_not_blank check (length(trim(full_name)) > 0),
  constraint players_primary_position_check check (
    primary_position in ('GK','RB','RWB','RCB','CB','LCB','LB','LWB','CDM','DM','RDM','LDM','RCM','CM','LCM','RM','LM','CAM','RW','LW','CF','ST')
  )
);

create table if not exists public.player_attributes (
  player_id uuid primary key references public.players(id) on delete cascade,
  pace smallint not null default 50 check (pace between 1 and 100),
  shooting smallint not null default 50 check (shooting between 1 and 100),
  passing smallint not null default 50 check (passing between 1 and 100),
  dribbling smallint not null default 50 check (dribbling between 1 and 100),
  defending smallint not null default 50 check (defending between 1 and 100),
  physical smallint not null default 50 check (physical between 1 and 100),
  goalkeeping smallint not null default 1 check (goalkeeping between 1 and 100),
  aerial smallint not null default 50 check (aerial between 1 and 100),
  composure smallint not null default 50 check (composure between 1 and 100),
  work_rate smallint not null default 50 check (work_rate between 1 and 100),
  overall_rating smallint not null check (overall_rating between 1 and 100),
  rating_basis text not null default 'Peak ability',
  rated_at timestamptz not null default now(),
  notes text
);

create table if not exists public.player_careers (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references public.players(id) on delete cascade,
  club_name text not null,
  start_year smallint,
  end_year smallint,
  appearances integer check (appearances is null or appearances >= 0),
  goals integer check (goals is null or goals >= 0),
  assists integer check (assists is null or assists >= 0),
  competition_or_level text,
  is_loan boolean not null default false,
  notes text,
  created_at timestamptz not null default now(),
  constraint player_career_years_check check (
    start_year is null or end_year is null or end_year >= start_year
  )
);

create table if not exists public.player_honours (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references public.players(id) on delete cascade,
  honour_name text not null,
  awarding_body text,
  season_or_year text,
  honour_type text check (honour_type in ('Team trophy','Individual award','International')),
  notes text,
  created_at timestamptz not null default now()
);

create index if not exists players_full_name_search_idx
  on public.players using gin (to_tsvector('simple', coalesce(full_name,'') || ' ' || coalesce(display_name,'')));
create index if not exists players_country_idx on public.players(country_id);
create index if not exists players_primary_position_idx on public.players(primary_position);
create index if not exists players_era_idx on public.players(playing_era);
create index if not exists player_careers_player_idx on public.player_careers(player_id);
create index if not exists player_careers_club_idx on public.player_careers(club_name);
create index if not exists player_honours_player_idx on public.player_honours(player_id);

-- Keep updated_at current whenever a player profile is edited.
create or replace function public.set_ultimate_xi_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists players_set_updated_at on public.players;
create trigger players_set_updated_at
before update on public.players
for each row execute function public.set_ultimate_xi_updated_at();

-- RLS is enabled now so public access is not accidentally granted.
-- Add explicit policies later when Supabase authentication is connected.
alter table public.countries enable row level security;
alter table public.players enable row level security;
alter table public.player_attributes enable row level security;
alter table public.player_careers enable row level security;
alter table public.player_honours enable row level security;
