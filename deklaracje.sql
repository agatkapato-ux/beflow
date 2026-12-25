-- Deklaracje uczestnictwa: uruchom w Supabase -> SQL Editor
create table if not exists public.declarations (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  full_name text not null check (char_length(full_name) between 1 and 120),
  address text not null check (char_length(address) between 1 and 250),
  contact text not null check (char_length(contact) between 1 and 254),
  image_consent boolean not null
);

-- dane widzą tylko zalogowani pracownicy
alter table public.declarations enable row level security;
revoke all on public.declarations from anon, authenticated;
grant select on public.declarations to authenticated;
drop policy if exists staff_read on public.declarations;
create policy staff_read on public.declarations for select to authenticated
  using (exists (select 1 from public.staff s where s.user_id = auth.uid()));

-- formularz na stronie może tylko dodać deklarację
create or replace function public.submit_declaration(p_full_name text, p_address text, p_contact text, p_image_consent boolean)
returns void language sql security definer set search_path = public as $$
  insert into public.declarations (full_name, address, contact, image_consent)
  values (trim(p_full_name), trim(p_address), trim(p_contact), p_image_consent);
$$;
revoke all on function public.submit_declaration(text, text, text, boolean) from public;
grant execute on function public.submit_declaration(text, text, text, boolean) to anon, authenticated;
