-- Ultimate XI: add player death dates for accurate historical profiles
alter table public.players
  add column if not exists date_of_death date;

update public.players
set date_of_death = date '2022-12-29'
where display_name = 'Pelé';

update public.players
set date_of_death = date '2020-11-25'
where display_name = 'Diego Maradona';
