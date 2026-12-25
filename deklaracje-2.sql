-- Deklaracje osobne dla kazdych zajec: uruchom w Supabase -> SQL Editor
alter table public.workshops
  add column if not exists decl_project text,
  add column if not exists decl_activity text,
  add column if not exists decl_when text,
  add column if not exists decl_funding text,
  add column if not exists decl_social text,
  add column if not exists rodo_clause text;

alter table public.declarations
  add column if not exists workshop_id text,
  add column if not exists email text,
  add column if not exists phone text,
  add column if not exists institution text,
  add column if not exists snapshot jsonb;   -- tresc formularza i odpowiedzi z chwili wyslania

create or replace function public.get_declaration_info(p_workshop_id text)
returns json language sql stable security definer set search_path = public as $$
  select json_build_object('project', decl_project, 'activity', decl_activity, 'when', decl_when,
    'funding', decl_funding, 'social', decl_social, 'clause', rodo_clause)
  from public.workshops where id::text = p_workshop_id and is_published;
$$;

create or replace function public.submit_declaration_v2(
  p_workshop_id text, p_full_name text, p_email text, p_address text,
  p_phone text, p_institution text, p_answers jsonb, p_form_text text)
returns void language plpgsql security definer set search_path = public as $$
declare w public.workshops;
begin
  select * into w from public.workshops where id::text = p_workshop_id and is_published;
  if not found or w.decl_project is null or w.rodo_clause is null then
    raise exception 'workshop_unavailable';
  end if;
  if coalesce(trim(p_full_name), '') = '' or coalesce(trim(p_email), '') = '' or coalesce(trim(p_address), '') = ''
     or (p_answers->>'clause_received') is distinct from 'true' or (p_answers->>'truth') is distinct from 'true'
     or char_length(coalesce(p_phone, '')) > 30 or char_length(coalesce(p_institution, '')) > 200
     or char_length(p_answers::text) > 2000 or char_length(p_form_text) > 10000 then
    raise exception 'invalid_data';
  end if;
  insert into public.declarations (workshop_id, full_name, email, address, phone, institution, contact, image_consent, snapshot)
  values (p_workshop_id, trim(p_full_name), trim(p_email), trim(p_address), nullif(trim(p_phone), ''), nullif(trim(p_institution), ''),
    trim(p_email),
    coalesce((p_answers->>'img_docs')::boolean, false) or coalesce((p_answers->>'img_web')::boolean, false)
      or coalesce((p_answers->>'img_social')::boolean, false),
    jsonb_build_object('project', w.decl_project, 'activity', w.decl_activity, 'when', w.decl_when, 'funding', w.decl_funding,
      'clause', w.rodo_clause, 'form_text', p_form_text, 'answers', p_answers));
end;
$$;

revoke all on function public.get_declaration_info(text) from public;
revoke all on function public.submit_declaration_v2(text, text, text, text, text, text, jsonb, text) from public;
grant execute on function public.get_declaration_info(text) to anon, authenticated;
grant execute on function public.submit_declaration_v2(text, text, text, text, text, text, jsonb, text) to anon, authenticated;
