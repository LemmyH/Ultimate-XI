-- Ultimate XI: goalkeeper catalogue batch 01 (25 players)
-- Core identity details and provisional in-house ratings.
-- Ratings are game-balancing judgements, not official statistics.
-- Career histories and honours will be added in a separate verified pass.

insert into public.countries (name, iso2)
values
 ('Soviet Union','SU'),('Italy','IT'),('Germany','DE'),('Spain','ES'),
 ('England','GB'),('Denmark','DK'),('Czech Republic','CZ'),('West Germany','DE'),
 ('Netherlands','NL'),('Paraguay','PY'),('Northern Ireland','GB'),('Colombia','CO'),
 ('France','FR'),('Belgium','BE'),('Brazil','BR'),('Costa Rica','CR'),('Argentina','AR')
on conflict (name) do nothing;

insert into public.players
(full_name, display_name, date_of_birth, date_of_death, country_id, primary_position,
 secondary_positions, preferred_foot, playing_era, biography, data_source, is_active)
select v.full_name, v.display_name, v.dob, v.dod, c.id, 'GK', '{}'::text[],
       null, v.era, v.bio, 'Initial catalogue research; identity details to be source-verified', false
from (values
 ('Lev Ivanovich Yashin','Lev Yashin',date '1929-10-22',date '1990-03-20','Soviet Union','1950s–1970s','Soviet goalkeeper; the only goalkeeper to win the Ballon d’Or.'),
 ('Gianluigi Buffon','Gianluigi Buffon',date '1978-01-28',null,'Italy','1990s–2020s','Italian goalkeeper known for longevity and elite consistency.'),
 ('Manuel Peter Neuer','Manuel Neuer',date '1986-03-27',null,'Germany','2000s–2020s','German goalkeeper renowned for his sweeper-keeper style.'),
 ('Iker Casillas Fernández','Iker Casillas',date '1981-05-20',null,'Spain','1990s–2020s','Spanish goalkeeper and captain of major club and international sides.'),
 ('Gordon Banks','Gordon Banks',date '1937-12-30',date '2019-02-12','England','1950s–1970s','England goalkeeper and 1966 World Cup winner.'),
 ('Peter Bolesław Schmeichel','Peter Schmeichel',date '1963-11-18',null,'Denmark','1980s–2000s','Danish goalkeeper known for commanding presence and shot-stopping.'),
 ('Petr Čech','Petr Čech',date '1982-05-20',null,'Czech Republic','2000s–2010s','Czech goalkeeper known for consistency and organisation.'),
 ('Dino Zoff','Dino Zoff',date '1942-02-28',null,'Italy','1960s–1980s','Italian goalkeeper who captained his country to the 1982 World Cup.'),
 ('Josef Dieter Maier','Sepp Maier',date '1944-02-28',null,'West Germany','1960s–1980s','West German goalkeeper and three-time European Cup winner.'),
 ('Oliver Rolf Kahn','Oliver Kahn',date '1969-06-15',null,'Germany','1980s–2000s','German goalkeeper known for intensity and leadership.'),
 ('Edwin van der Sar','Edwin van der Sar',date '1970-10-29',null,'Netherlands','1990s–2010s','Dutch goalkeeper recognised for composure and distribution.'),
 ('Peter Leslie Shilton','Peter Shilton',date '1949-09-18',null,'England','1960s–1990s','English goalkeeper with an exceptionally long senior career.'),
 ('Ricardo Zamora Martínez','Ricardo Zamora',date '1901-01-21',date '1978-09-08','Spain','1910s–1930s','Spanish goalkeeper and major figure in the early history of the position.'),
 ('José Luis Chilavert','José Luis Chilavert',date '1965-07-27',null,'Paraguay','1980s–2000s','Paraguayan goalkeeper notable for penalty and free-kick ability.'),
 ('Walter Zenga','Walter Zenga',date '1960-04-28',null,'Italy','1980s–2000s','Italian goalkeeper and 1990 World Cup standout.'),
 ('Patrick Anthony Jennings','Pat Jennings',date '1945-06-12',date '2020-02-19','Northern Ireland','1960s–1980s','Northern Irish goalkeeper who played at the highest level for two decades.'),
 ('René Higuita Zapata','René Higuita',date '1966-08-27',null,'Colombia','1980s–2000s','Colombian goalkeeper known for adventurous play outside the penalty area.'),
 ('Rinat Fayzrakhmanovich Dasayev','Rinat Dasaev',date '1957-06-13',null,'Soviet Union','1970s–1990s','Soviet goalkeeper and leading figure of the 1980s.'),
 ('Fabien Alain Barthez','Fabien Barthez',date '1971-06-28',null,'France','1990s–2000s','French goalkeeper and 1998 World Cup winner.'),
 ('Thibaut Nicolas Marc Courtois','Thibaut Courtois',date '1992-05-11',null,'Belgium','2010s–2020s','Belgian goalkeeper known for reach and elite shot-stopping.'),
 ('Alisson Ramses Becker','Alisson Becker',date '1992-10-02',null,'Brazil','2010s–2020s','Brazilian goalkeeper known for one-on-one ability and distribution.'),
 ('Keylor Antonio Navas Gamboa','Keylor Navas',date '1986-12-15',null,'Costa Rica','2000s–2020s','Costa Rican goalkeeper with major European club honours.'),
 ('Damián Emiliano Martínez','Emiliano Martínez',date '1992-09-02',null,'Argentina','2010s–2020s','Argentine goalkeeper and major international tournament winner.'),
 ('Hugo Hadrien Dominique Lloris','Hugo Lloris',date '1986-12-26',null,'France','2000s–2020s','French goalkeeper and 2018 World Cup-winning captain.'),
 ('David Andrew Seaman','David Seaman',date '1963-09-19',null,'England','1980s–2000s','English goalkeeper known for reliability and longevity.')
) as v(full_name,display_name,dob,dod,country_name,era,bio)
join public.countries c on c.name=v.country_name
where not exists (select 1 from public.players p where lower(p.display_name)=lower(v.display_name));

insert into public.player_attributes
(player_id, pace, shooting, passing, dribbling, defending, physical, goalkeeping, aerial, composure, work_rate, overall_rating, rating_basis, notes)
select p.id, v.pace, 1, v.passing, v.dribbling, v.defending, v.physical, v.gk, v.aerial, v.composure, v.work_rate,
       v.ovr, 'Peak ability – provisional Ultimate XI rating',
       'Initial goalkeeper balancing estimate; review during gameplay testing.'
from (values
 ('Lev Yashin',35,75,55,50,80,88,98,94,98,88,98),
 ('Gianluigi Buffon',45,78,55,55,82,91,99,95,99,90,99),
 ('Manuel Neuer',72,94,78,72,88,88,98,90,95,96,98),
 ('Iker Casillas',58,75,55,60,80,82,97,82,96,90,96),
 ('Gordon Banks',48,70,50,48,78,84,97,90,95,88,96),
 ('Peter Schmeichel',55,82,58,55,82,96,97,96,94,91,96),
 ('Petr Čech',48,80,62,55,84,90,97,94,96,88,95),
 ('Dino Zoff',38,75,52,48,82,86,96,94,98,88,96),
 ('Sepp Maier',55,75,58,55,80,82,96,86,94,90,95),
 ('Oliver Kahn',48,78,50,48,85,95,97,96,96,94,96),
 ('Edwin van der Sar',55,82,88,72,82,86,96,92,97,88,95),
 ('Peter Shilton',42,72,55,50,80,84,96,88,96,88,94),
 ('Ricardo Zamora',45,65,45,42,75,82,94,88,90,82,93),
 ('José Luis Chilavert',42,85,92,68,75,88,92,90,94,86,92),
 ('Walter Zenga',52,70,60,52,82,86,95,88,94,90,94),
 ('Pat Jennings',50,70,55,50,78,86,95,92,94,88,94),
 ('René Higuita',78,78,82,80,70,82,91,78,88,92,91),
 ('Rinat Dasaev',52,72,58,52,80,86,95,90,94,88,94),
 ('Fabien Barthez',68,72,70,68,78,82,94,84,90,90,93),
 ('Thibaut Courtois',58,78,65,55,84,90,98,96,96,88,97),
 ('Alisson Becker',70,82,90,75,88,88,97,92,96,94,97),
 ('Keylor Navas',68,76,62,60,82,84,96,88,94,92,94),
 ('Emiliano Martínez',55,78,68,58,82,88,96,92,96,94,95),
 ('Hugo Lloris',72,72,70,62,82,84,95,88,92,92,94),
 ('David Seaman',48,72,60,52,82,86,95,92,96,88,94)
) as v(display_name,gk,pace,passing,dribbling,defending,physical,aerial,composure,work_rate,ovr)
join public.players p on p.display_name=v.display_name
on conflict (player_id) do update set
 pace=excluded.pace, shooting=excluded.shooting, passing=excluded.passing,
 dribbling=excluded.dribbling, defending=excluded.defending, physical=excluded.physical,
 goalkeeping=excluded.goalkeeping, aerial=excluded.aerial, composure=excluded.composure,
 work_rate=excluded.work_rate, overall_rating=excluded.overall_rating,
 rating_basis=excluded.rating_basis, notes=excluded.notes, rated_at=now();
