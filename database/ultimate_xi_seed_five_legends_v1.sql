-- Ultimate XI: first five test player profiles
-- Ratings are provisional in-house game ratings, not official statistics.
-- Career entries are club spells; appearances/goals are intentionally omitted for this first test batch.

insert into public.countries (name, iso2)
values ('Brazil','BR'), ('Argentina','AR'), ('Portugal','PT'), ('France','FR')
on conflict (name) do nothing;

create unique index if not exists players_display_name_unique_idx
  on public.players (lower(display_name)) where display_name is not null;

insert into public.players
(full_name, display_name, date_of_birth, country_id, primary_position, secondary_positions, preferred_foot, playing_era, biography, data_source, source_url, is_active)
select v.full_name, v.display_name, v.date_of_birth, c.id, v.primary_position, v.secondary_positions, v.preferred_foot, v.playing_era, v.biography, v.data_source, v.source_url, false
from (values
 ('Edson Arantes do Nascimento','Pelé',date '1940-10-23','Brazil','ST',array['CF','CAM']::text[],'Both','1950s–1970s','Brazilian forward; played for Santos and New York Cosmos.','Olympedia','https://www.olympedia.org/athletes/1200966'),
 ('Diego Armando Maradona','Diego Maradona',date '1960-10-30','Argentina','CAM',array['CF','ST']::text[],'Left','1970s–1990s','Argentine attacking midfielder, known for his playmaking and dribbling.','FC Barcelona / Lanús municipality','https://www.fcbarcelona.com/en/football/first-team/news/2366925'),
 ('Lionel Andrés Messi','Lionel Messi',date '1987-06-24','Argentina','RW',array['CF','CAM','ST']::text[],'Left','2000s–2020s','Argentine forward; made his senior breakthrough at Barcelona.','FC Barcelona','https://www.fcbarcelona.com/en/ficha/2214377/leo-messi'),
 ('Cristiano Ronaldo dos Santos Aveiro','Cristiano Ronaldo',date '1985-02-05','Portugal','ST',array['LW','RW']::text[],'Right','2000s–2020s','Portuguese forward; prolific goalscorer for club and country.','Real Madrid','https://www.realmadrid.com/en-US/the-club/history/football-legends/cristiano-ronaldo-dos-santos-aveiro'),
 ('Zinédine Yazid Zidane','Zinedine Zidane',date '1972-06-23','France','CAM',array['CM','LM']::text[],'Right','1990s–2000s','French midfielder known for technical skill, vision and control.','French Football Federation','https://www.fff.fr/equipe-nationale/joueur/9772-zidane-zinedine/fiche.html')
) as v(full_name,display_name,date_of_birth,country_name,primary_position,secondary_positions,preferred_foot,playing_era,biography,data_source,source_url)
join public.countries c on c.name=v.country_name
on conflict do nothing;

insert into public.player_attributes
(player_id, pace, shooting, passing, dribbling, defending, physical, goalkeeping, aerial, composure, work_rate, overall_rating, rating_basis, notes)
select p.id, v.pace, v.shooting, v.passing, v.dribbling, v.defending, v.physical, v.goalkeeping, v.aerial, v.composure, v.work_rate, v.overall_rating, 'Peak ability – provisional test rating', 'Initial balancing estimate; review during gameplay testing.'
from (values
 ('Pelé',94,99,90,96,55,88,1,92,98,90,99),
 ('Diego Maradona',88,91,96,99,35,78,1,55,98,84,99),
 ('Lionel Messi',92,98,97,99,40,76,1,60,99,88,99),
 ('Cristiano Ronaldo',96,99,84,94,45,94,1,96,96,92,98),
 ('Zinedine Zidane',82,88,98,97,62,86,1,82,98,90,97)
) as v(display_name,pace,shooting,passing,dribbling,defending,physical,goalkeeping,aerial,composure,work_rate,overall_rating)
join public.players p on p.display_name=v.display_name
on conflict (player_id) do nothing;

insert into public.player_careers (player_id, club_name, start_year, end_year)
select p.id, v.club_name, v.start_year, v.end_year
from (values
 ('Pelé','Santos',1956,1974), ('Pelé','New York Cosmos',1975,1977),
 ('Diego Maradona','Argentinos Juniors',1976,1981), ('Diego Maradona','Boca Juniors',1981,1982),
 ('Diego Maradona','Barcelona',1982,1984), ('Diego Maradona','Napoli',1984,1991),
 ('Diego Maradona','Sevilla',1992,1993), ('Diego Maradona',"Newell's Old Boys",1993,1994),
 ('Diego Maradona','Boca Juniors',1995,1997),
 ('Lionel Messi','Barcelona',2004,2021), ('Lionel Messi','Paris Saint-Germain',2021,2023),
 ('Lionel Messi','Inter Miami',2023,null),
 ('Cristiano Ronaldo','Sporting CP',2002,2003), ('Cristiano Ronaldo','Manchester United',2003,2009),
 ('Cristiano Ronaldo','Real Madrid',2009,2018), ('Cristiano Ronaldo','Juventus',2018,2021),
 ('Cristiano Ronaldo','Manchester United',2021,2022), ('Cristiano Ronaldo','Al Nassr',2023,null),
 ('Zinedine Zidane','Cannes',1989,1992), ('Zinedine Zidane','Bordeaux',1992,1996),
 ('Zinedine Zidane','Juventus',1996,2001), ('Zinedine Zidane','Real Madrid',2001,2006)
) as v(display_name,club_name,start_year,end_year)
join public.players p on p.display_name=v.display_name
where not exists (
 select 1 from public.player_careers pc
 where pc.player_id=p.id and pc.club_name=v.club_name
   and pc.start_year is not distinct from v.start_year
);

insert into public.player_honours (player_id, honour_name, awarding_body, season_or_year, honour_type)
select p.id, v.honour_name, v.awarding_body, v.season_or_year, v.honour_type
from (values
 ('Pelé','FIFA World Cup','FIFA','1958, 1962, 1970','International'),
 ('Diego Maradona','FIFA World Cup','FIFA','1986','International'),
 ('Lionel Messi','FIFA World Cup','FIFA','2022','International'),
 ('Cristiano Ronaldo','UEFA European Championship','UEFA','2016','International'),
 ('Zinedine Zidane','FIFA World Cup','FIFA','1998','International'),
 ('Zinedine Zidane','UEFA European Championship','UEFA','2000','International')
) as v(display_name,honour_name,awarding_body,season_or_year,honour_type)
join public.players p on p.display_name=v.display_name
where not exists (
 select 1 from public.player_honours ph
 where ph.player_id=p.id and ph.honour_name=v.honour_name
   and ph.season_or_year=v.season_or_year
);
