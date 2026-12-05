-- Ultimate XI: public read-only access to the football reference catalogue.
-- Safe to rerun. This grants SELECT only; it does not grant INSERT, UPDATE or DELETE.

do $$
begin
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='countries' and policyname='Public can read countries') then
    create policy "Public can read countries" on public.countries for select to anon, authenticated using (true);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='players' and policyname='Public can read players') then
    create policy "Public can read players" on public.players for select to anon, authenticated using (true);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='player_attributes' and policyname='Public can read player attributes') then
    create policy "Public can read player attributes" on public.player_attributes for select to anon, authenticated using (true);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='player_careers' and policyname='Public can read player careers') then
    create policy "Public can read player careers" on public.player_careers for select to anon, authenticated using (true);
  end if;
  if not exists (select 1 from pg_policies where schemaname='public' and tablename='player_honours' and policyname='Public can read player honours') then
    create policy "Public can read player honours" on public.player_honours for select to anon, authenticated using (true);
  end if;
end
$$;

grant usage on schema public to anon, authenticated;
grant select on public.countries, public.players, public.player_attributes, public.player_careers, public.player_honours to anon, authenticated;
