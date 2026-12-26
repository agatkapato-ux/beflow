-- Usuwanie wydarzen z zapisami (tylko pracownicy). Uruchom w Supabase -> SQL Editor
create or replace function public.delete_workshop(p_workshop_id text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.staff s where s.user_id = auth.uid()) then
    raise exception 'not_allowed';
  end if;
  delete from public.signup_sessions where signup_id in (select id from public.signups where workshop_id::text = p_workshop_id);
  delete from public.signups where workshop_id::text = p_workshop_id;
  delete from public.sessions where workshop_id::text = p_workshop_id;
  delete from public.workshops where id::text = p_workshop_id;
end;
$$;
revoke all on function public.delete_workshop(text) from public, anon;
grant execute on function public.delete_workshop(text) to authenticated;

-- ostatnie zapytanie: skopiuj wynik i wyslij na czacie (to kod funkcji zapisu, bez danych uczestnikow)
select pg_get_functiondef(p.oid) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname = 'sign_up';
