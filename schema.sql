-- Fantasy Liga Super: initial schema
create extension if not exists pgcrypto;

create table if not exists public.clubs (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  short_name text not null unique,
  crest_url text,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.players (
  id uuid primary key default gen_random_uuid(),
  club_id uuid references public.clubs(id),
  full_name text not null,
  position text not null check (position in ('GK','DEF','MID','FWD')),
  price numeric(4,1) not null default 5.0 check (price > 0),
  active boolean not null default true,
  external_id text,
  data_verified_at timestamptz,
  created_at timestamptz not null default now(),
  unique (club_id, full_name)
);

create table if not exists public.gameweeks (
  id uuid primary key default gen_random_uuid(),
  number int not null unique,
  deadline timestamptz,
  status text not null default 'upcoming' check(status in ('upcoming','locked','live','finished'))
);

create table if not exists public.fixtures (
  id uuid primary key default gen_random_uuid(),
  gameweek_id uuid references public.gameweeks(id),
  home_club_id uuid not null references public.clubs(id),
  away_club_id uuid not null references public.clubs(id),
  kickoff timestamptz not null,
  status text not null default 'scheduled',
  home_score int,
  away_score int,
  external_id text,
  unique(external_id)
);

create table if not exists public.player_match_stats (
  id uuid primary key default gen_random_uuid(),
  fixture_id uuid not null references public.fixtures(id) on delete cascade,
  player_id uuid not null references public.players(id),
  minutes int not null default 0,
  goals int not null default 0,
  assists int not null default 0,
  clean_sheet boolean not null default false,
  saves int not null default 0,
  penalty_saves int not null default 0,
  yellow_cards int not null default 0,
  red_cards int not null default 0,
  own_goals int not null default 0,
  goals_conceded int not null default 0,
  source text,
  verified boolean not null default false,
  updated_at timestamptz not null default now(),
  unique(fixture_id, player_id)
);

create table if not exists public.fantasy_teams (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  team_name text not null,
  budget numeric(5,1) not null default 100.0,
  created_at timestamptz not null default now(),
  unique(user_id)
);

create table if not exists public.squad_players (
  id uuid primary key default gen_random_uuid(),
  fantasy_team_id uuid not null references public.fantasy_teams(id) on delete cascade,
  player_id uuid not null references public.players(id),
  is_captain boolean not null default false,
  is_vice_captain boolean not null default false,
  is_starter boolean not null default false,
  unique(fantasy_team_id, player_id),
  check (not (is_captain and is_vice_captain))
);

create table if not exists public.transfers (
  id uuid primary key default gen_random_uuid(),
  fantasy_team_id uuid not null references public.fantasy_teams(id) on delete cascade,
  gameweek_id uuid not null references public.gameweeks(id),
  player_out uuid references public.players(id),
  player_in uuid references public.players(id),
  cost int not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.scoring_rules (
  id uuid primary key default gen_random_uuid(),
  action text not null unique,
  points numeric(5,2) not null,
  description text
);

create table if not exists public.player_gameweek_points (
  id uuid primary key default gen_random_uuid(),
  gameweek_id uuid not null references public.gameweeks(id),
  player_id uuid not null references public.players(id),
  points numeric(7,2) not null default 0,
  breakdown jsonb not null default '{}'::jsonb,
  calculated_at timestamptz not null default now(),
  unique(gameweek_id, player_id)
);

create table if not exists public.private_leagues (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  invite_code text not null unique default upper(substr(encode(gen_random_bytes(8),'hex'),1,8)),
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.league_members (
  league_id uuid not null references public.private_leagues(id) on delete cascade,
  fantasy_team_id uuid not null references public.fantasy_teams(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key(league_id, fantasy_team_id)
);

insert into public.scoring_rules(action,points,description) values
 ('appearance_1_59',1,'Appearance under 60 minutes'),
 ('appearance_60_plus',2,'Appearance 60 minutes or more'),
 ('goal_gk',10,'Goal by goalkeeper'),
 ('goal_def',6,'Goal by defender'),
 ('goal_mid',5,'Goal by midfielder'),
 ('goal_fwd',4,'Goal by forward'),
 ('assist',3,'Assist'),
 ('clean_sheet_gk_def',4,'Clean sheet for goalkeeper or defender'),
 ('clean_sheet_mid',1,'Clean sheet for midfielder'),
 ('every_3_saves',1,'Every three goalkeeper saves'),
 ('penalty_save',5,'Penalty saved'),
 ('yellow_card',-1,'Yellow card'),
 ('red_card',-3,'Red card'),
 ('own_goal',-2,'Own goal'),
 ('every_2_goals_conceded',-1,'Every two goals conceded for goalkeeper/defender')
on conflict(action) do nothing;

alter table public.clubs enable row level security;
alter table public.players enable row level security;
alter table public.gameweeks enable row level security;
alter table public.fixtures enable row level security;
alter table public.player_match_stats enable row level security;
alter table public.fantasy_teams enable row level security;
alter table public.squad_players enable row level security;
alter table public.transfers enable row level security;
alter table public.scoring_rules enable row level security;
alter table public.player_gameweek_points enable row level security;
alter table public.private_leagues enable row level security;
alter table public.league_members enable row level security;

-- Public read access for published football/fantasy data.
do $$ declare t text; begin
 foreach t in array array['clubs','players','gameweeks','fixtures','player_match_stats','scoring_rules','player_gameweek_points'] loop
  execute format('drop policy if exists "public read %s" on public.%I',t,t);
  execute format('create policy "public read %s" on public.%I for select using (true)',t,t);
 end loop;
end $$;

-- Users can access only their own fantasy team and its squad/transfers.
create policy "team owner read" on public.fantasy_teams for select using (auth.uid() = user_id);
create policy "team owner insert" on public.fantasy_teams for insert with check (auth.uid() = user_id);
create policy "team owner update" on public.fantasy_teams for update using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "squad owner read" on public.squad_players for select using (exists(select 1 from public.fantasy_teams t where t.id=fantasy_team_id and t.user_id=auth.uid()));
create policy "squad owner write" on public.squad_players for all using (exists(select 1 from public.fantasy_teams t where t.id=fantasy_team_id and t.user_id=auth.uid())) with check (exists(select 1 from public.fantasy_teams t where t.id=fantasy_team_id and t.user_id=auth.uid()));
create policy "transfer owner access" on public.transfers for all using (exists(select 1 from public.fantasy_teams t where t.id=fantasy_team_id and t.user_id=auth.uid())) with check (exists(select 1 from public.fantasy_teams t where t.id=fantasy_team_id and t.user_id=auth.uid()));

create policy "league public read" on public.private_leagues for select using (true);
create policy "league creator insert" on public.private_leagues for insert with check (auth.uid()=created_by);
create policy "league member read" on public.league_members for select using (exists(select 1 from public.fantasy_teams t where t.id=fantasy_team_id and t.user_id=auth.uid()));
create policy "league member join" on public.league_members for insert with check (exists(select 1 from public.fantasy_teams t where t.id=fantasy_team_id and t.user_id=auth.uid()));
