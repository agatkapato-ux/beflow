-- Zapis bez osobnej zgody na przetwarzanie danych: uruchom w Supabase -> SQL Editor
create or replace function public.sign_up(p_workshop_id uuid, p_full_name text, p_email text, p_consent boolean, p_session_ids uuid[] default null::uuid[])
returns jsonb language plpgsql security definer set search_path to 'public' as $function$
declare
  v_mode  text;
  v_id    uuid;
  v_token uuid;
  v_ids   uuid[];
begin
  -- p_consent zostaje w naglowku dla zgodnosci, ale nie jest juz wymagane ani zapisywane
  select w.signup_mode into v_mode
    from public.workshops w
   where w.id = p_workshop_id and w.is_published
     and exists (select 1 from public.sessions s
                 where s.workshop_id = w.id and s.starts_at > now());
  if v_mode is null then
    raise exception 'workshop_unavailable';
  end if;

  if v_mode <> 'all' then
    select coalesce(array_agg(distinct x), '{}'::uuid[]) into v_ids
      from unnest(coalesce(p_session_ids, '{}'::uuid[])) as x;
    if cardinality(v_ids) = 0 then
      raise exception 'session_required';
    end if;
    if v_mode = 'one' and cardinality(v_ids) <> 1 then
      raise exception 'invalid_session';
    end if;
    if (select count(*) from public.sessions s
         where s.workshop_id = p_workshop_id and s.starts_at > now()
           and s.id = any(v_ids)) <> cardinality(v_ids) then
      raise exception 'invalid_session';
    end if;
  end if;

  begin
    insert into public.signups (workshop_id, full_name, email)
    values (p_workshop_id, btrim(p_full_name), lower(btrim(p_email)))
    returning id, cancel_token into v_id, v_token;
  exception
    when unique_violation then raise exception 'already_signed_up';
    when check_violation  then raise exception 'invalid_data';
  end;

  if v_mode <> 'all' then
    insert into public.signup_sessions (signup_id, session_id)
    select v_id, unnest(v_ids);
  end if;

  perform public.queue_email('confirmation', v_id);

  return jsonb_build_object('cancel_token', v_token);
end;
$function$;

-- kontrola: czy tabela zapisow ma wlasna kolumne o zgodzie (powinno byc: no rows)
select column_name, column_default from information_schema.columns
where table_schema = 'public' and table_name = 'signups' and column_name ~* 'consent|zgod';
