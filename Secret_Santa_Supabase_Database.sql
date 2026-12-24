-- Secret Santa shared database for Supabase (PostgreSQL)
-- Run this entire file in Supabase Dashboard -> SQL Editor -> New query -> Run.
-- This creates a shared draw pool for all devices using the same Supabase project.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.secret_santa_employees (
  id bigint generated always as identity primary key,
  employee_name text not null,
  normalized_name text generated always as (lower(trim(employee_name))) stored unique,
  pin_hash text
);

alter table public.secret_santa_employees
  add column if not exists pin_hash text;

create table if not exists public.secret_santa_draws (
  id bigint generated always as identity primary key,
  giver_id bigint not null unique references public.secret_santa_employees(id),
  receiver_id bigint not null unique references public.secret_santa_employees(id),
  created_at timestamptz not null default now(),
  constraint no_self_draw check (giver_id <> receiver_id)
);

insert into public.secret_santa_employees (employee_name) values
('Yogesh komre'),
('charushila more'),
('rohan ahire'),
('arfat shemle'),
('snehal mistry'),
('aarti sawant'),
('dhanshree kamble'),
('durgesh rathod'),
('vishal naik'),
('rohit solanki'),
('ashfaque'),
('Wilson fernandes'),
('Premnath Upadhyay'),
('Lakhi Momin'),
('Vicky daptari'),
('Komal vishwakarma'),
('Akash gurav'),
('Sagar gandge'),
('Vignesh Reddi'),
('Owaise shaikh'),
('Rehan shaikh'),
('Vijay Mahato'),
('Shoib shaikh'),
('Aniket gaikwad'),
('Jyoti shivanoor')
on conflict (normalized_name) do nothing;

-- Migrate an existing plaintext PIN column to bcrypt hashes, then remove it.
do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'secret_santa_employees'
      and column_name = 'pin'
  ) then
    execute $migration$
      update public.secret_santa_employees
      set pin_hash = extensions.crypt(pin::text, extensions.gen_salt('bf'))
      where pin_hash is null and pin is not null
    $migration$;

    execute 'alter table public.secret_santa_employees drop column pin';
  end if;
end;
$$;

-- Remove the name-only RPCs so existing deployments cannot bypass PIN checks.
drop function if exists public.draw_secret_santa(text);
drop function if exists public.get_secret_santa_draw(text);

-- Replace the PIN-enabled RPCs completely so rerunning this setup fixes stale
-- or incorrectly-created overloads instead of leaving mixed function versions.
drop function if exists public.draw_secret_santa(text, text);
drop function if exists public.get_secret_santa_draw(text, text);

-- Row-level security prevents direct table access from the public browser key.
alter table public.secret_santa_employees enable row level security;
alter table public.secret_santa_draws enable row level security;

revoke all on public.secret_santa_employees from anon, authenticated;
revoke all on public.secret_santa_draws from anon, authenticated;

-- Atomic draw: simultaneous users cannot receive the same recipient.
create or replace function public.draw_secret_santa(p_employee_name text, p_employee_pin text)
returns table (giver_name text, receiver_name text, already_drawn boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_giver_id bigint;
  v_giver_name text;
  v_receiver_id bigint;
  v_receiver_name text;
  v_remaining_givers bigint;
begin
  -- Serialize draw requests so no two people can claim the same recipient.
  perform pg_advisory_xact_lock(8242026);

  select e.id, e.employee_name
    into v_giver_id, v_giver_name
  from public.secret_santa_employees e
  where e.normalized_name = lower(trim(p_employee_name));

  if v_giver_id is null
     or p_employee_pin !~ '^[0-9]{4}$'
     or not exists (
       select 1
       from public.secret_santa_employees e
       where e.id = v_giver_id
         and e.pin_hash is not null
         and e.pin_hash = extensions.crypt(p_employee_pin, e.pin_hash)
     ) then
    raise exception 'Name or PIN is incorrect.';
  end if;

  -- Repeated request by the same employee returns their original match.
  select r.employee_name
    into v_receiver_name
  from public.secret_santa_draws d
  join public.secret_santa_employees r on r.id = d.receiver_id
  where d.giver_id = v_giver_id;

  if v_receiver_name is not null then
    return query select v_giver_name, v_receiver_name, true;
    return;
  end if;

  select count(*)
    into v_remaining_givers
  from public.secret_santa_employees e
  where not exists (
    select 1 from public.secret_santa_draws d
    where d.giver_id = e.id
  );

  select e.id, e.employee_name
    into v_receiver_id, v_receiver_name
  from public.secret_santa_employees e
  where e.id <> v_giver_id
    and not exists (
      select 1 from public.secret_santa_draws d
      where d.receiver_id = e.id
    )
    -- Leave the final giver at least one remaining recipient other than themself.
    and (
      v_remaining_givers <> 2
      or exists (
        select 1
        from public.secret_santa_employees next_giver
        where next_giver.id <> v_giver_id
          and not exists (
            select 1 from public.secret_santa_draws d
            where d.giver_id = next_giver.id
          )
          and exists (
            select 1
            from public.secret_santa_employees next_receiver
            where next_receiver.id <> e.id
              and next_receiver.id <> next_giver.id
              and not exists (
                select 1 from public.secret_santa_draws d
                where d.receiver_id = next_receiver.id
              )
          )
      )
    )
  order by random()
  limit 1;

  if v_receiver_id is null then
    raise exception 'No recipient remains. All available names have been assigned.';
  end if;

  insert into public.secret_santa_draws (giver_id, receiver_id)
  values (v_giver_id, v_receiver_id);

  return query select v_giver_name, v_receiver_name, false;
end;
$$;

revoke all on function public.draw_secret_santa(text, text) from public;
grant execute on function public.draw_secret_santa(text, text) to anon, authenticated;

-- Read only an existing draw after validating the employee name and PIN.
create or replace function public.get_secret_santa_draw(p_employee_name text, p_employee_pin text)
returns table (giver_name text, receiver_name text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_giver_id bigint;
  v_giver_name text;
begin
  select e.id, e.employee_name
    into v_giver_id, v_giver_name
  from public.secret_santa_employees e
  where e.normalized_name = lower(trim(p_employee_name));

  if v_giver_id is null
     or p_employee_pin !~ '^[0-9]{4}$'
     or not exists (
       select 1
       from public.secret_santa_employees e
       where e.id = v_giver_id
         and e.pin_hash is not null
         and e.pin_hash = extensions.crypt(p_employee_pin, e.pin_hash)
     ) then
    raise exception 'Name or PIN is incorrect.';
  end if;

  return query
  select v_giver_name, r.employee_name
  from public.secret_santa_draws d
  join public.secret_santa_employees r on r.id = d.receiver_id
  where d.giver_id = v_giver_id;
end;
$$;

revoke all on function public.get_secret_santa_draw(text, text) from public;
grant execute on function public.get_secret_santa_draw(text, text) to anon, authenticated;

-- Ask PostgREST to reload its function schema cache after setup changes.
notify pgrst, 'reload schema';

-- Optional: check progress in the Supabase SQL Editor (do not expose this query to participants).
-- select count(*) as total_employees from public.secret_santa_employees;
-- select count(*) as completed_draws from public.secret_santa_draws;
-- Keep all administrative actions in the protected Supabase Dashboard; do not add
-- public admin RPCs or expose the service_role key in the GitHub Pages client.
