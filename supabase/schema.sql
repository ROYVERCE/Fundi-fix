-- Run in Supabase SQL editor.
create extension if not exists pgcrypto;
do $$ begin create type public.trade as enum('plumber','electrician','carpenter','painter','mason','fridge_ac'); exception when duplicate_object then null; end $$;
do $$ begin create type public.application_status as enum('pending','approved','rejected'); exception when duplicate_object then null; end $$;
create table if not exists public.districts(id serial primary key,name text unique not null,centroid_lat numeric not null,centroid_lng numeric not null);
create table if not exists public.areas(id serial primary key,district_id int not null references public.districts(id) on delete cascade,name text not null,unique(district_id,name),unique(id,district_id));
create table if not exists public.fundis(id uuid primary key default gen_random_uuid(),full_name text not null,trade public.trade not null,phone text not null check(phone ~ '^255[67][0-9]{8}$'),district_id int not null references public.districts(id),area_id int not null references public.areas(id),constraint fundis_area_matches_district foreign key(area_id,district_id) references public.areas(id,district_id),starting_price_tzs int not null check(starting_price_tzs>0),rating numeric(2,1) not null default 0 check(rating between 0 and 5),years_experience int not null default 0,jobs_completed int not null default 0,is_verified boolean not null default false,is_available boolean not null default true,is_published boolean not null default true,photo_url text,bio_sw text,bio_en text,created_at timestamptz not null default now(),updated_at timestamptz not null default now());
create table if not exists public.fundi_applications(id uuid primary key default gen_random_uuid(),full_name text not null,trade public.trade not null,phone text not null check(phone ~ '^255[67][0-9]{8}$'),district_id int not null references public.districts(id),area_id int not null references public.areas(id),constraint fundi_applications_area_matches_district foreign key(area_id,district_id) references public.areas(id,district_id),starting_price_tzs int not null check(starting_price_tzs>0),years_experience int not null default 0,bio_sw text not null,status public.application_status not null default 'pending',created_at timestamptz not null default now(),reviewed_at timestamptz,reviewed_by uuid references auth.users(id));
create table if not exists public.admins(user_id uuid primary key references auth.users(id) on delete cascade);
create index if not exists fundis_search_idx on public.fundis(trade,district_id,area_id) where is_published=true;
insert into public.districts(name,centroid_lat,centroid_lng) values('Ilala',-6.84,39.25),('Kinondoni',-6.77,39.25),('Temeke',-6.88,39.26),('Ubungo',-6.79,39.20),('Kigamboni',-6.88,39.32) on conflict(name) do nothing;
-- Starter ward list only: verify and complete against official council/NBS records before launch.
insert into public.areas(district_id,name) select d.id,v.name from public.districts d join (values
('Ilala','Kariakoo'),('Ilala','Upanga Mashariki'),('Ilala','Upanga Magharibi'),('Ilala','Ilala'),('Ilala','Buguruni'),
('Kinondoni','Mwenge'),('Kinondoni','Mikocheni'),('Kinondoni','Msasani'),('Kinondoni','Sinza'),('Kinondoni','Mwananyamala'),('Kinondoni','Kawe'),
('Temeke','Temeke'),('Temeke','Mbagala'),('Temeke','Keko'),('Temeke','Tandika'),
('Ubungo','Kimara'),('Ubungo','Mbezi'),('Ubungo','Manzese'),('Ubungo','Sinza'),('Ubungo','Ubungo'),
('Kigamboni','Kigamboni'),('Kigamboni','Kibada'),('Kigamboni','Somangila')) v(district_name,name) on d.name=v.district_name on conflict(district_id,name) do nothing;
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public as $$ select exists(select 1 from public.admins where user_id=auth.uid()) $$;
alter table public.districts enable row level security;alter table public.areas enable row level security;alter table public.fundis enable row level security;alter table public.fundi_applications enable row level security;alter table public.admins enable row level security;
drop policy if exists "districts public read" on public.districts;create policy "districts public read" on public.districts for select using(true);
drop policy if exists "areas public read" on public.areas;create policy "areas public read" on public.areas for select using(true);
drop policy if exists "published fundis public read" on public.fundis;create policy "published fundis public read" on public.fundis for select using(is_published=true);
drop policy if exists "admins manage fundis" on public.fundis;create policy "admins manage fundis" on public.fundis for all using(public.is_admin()) with check(public.is_admin());
drop policy if exists "anyone submit application" on public.fundi_applications;create policy "anyone submit application" on public.fundi_applications for insert with check(status='pending' and reviewed_at is null and reviewed_by is null);
drop policy if exists "admins read applications" on public.fundi_applications;create policy "admins read applications" on public.fundi_applications for select using(public.is_admin());
drop policy if exists "admins update applications" on public.fundi_applications;create policy "admins update applications" on public.fundi_applications for update using(public.is_admin()) with check(public.is_admin());
drop policy if exists "admins read themselves" on public.admins;create policy "admins read themselves" on public.admins for select using(user_id=auth.uid());
create or replace function public.approve_fundi_application(application_id uuid) returns void language plpgsql security definer set search_path=public as $$
declare a public.fundi_applications%rowtype;begin if not public.is_admin() then raise exception 'Not authorized';end if;select * into a from public.fundi_applications where id=application_id and status='pending' for update;if not found then raise exception 'Pending application not found';end if;
insert into public.fundis(full_name,trade,phone,district_id,area_id,starting_price_tzs,years_experience,bio_sw,is_verified,is_published,is_available) values(a.full_name,a.trade,a.phone,a.district_id,a.area_id,a.starting_price_tzs,a.years_experience,a.bio_sw,true,true,true);
update public.fundi_applications set status='approved',reviewed_at=now(),reviewed_by=auth.uid() where id=application_id;end $$;
create or replace function public.reject_fundi_application(application_id uuid) returns void language plpgsql security definer set search_path=public as $$ begin if not public.is_admin() then raise exception 'Not authorized';end if;update public.fundi_applications set status='rejected',reviewed_at=now(),reviewed_by=auth.uid() where id=application_id and status='pending';if not found then raise exception 'Pending application not found';end if;end $$;
revoke all on function public.approve_fundi_application(uuid) from public,anon;revoke all on function public.reject_fundi_application(uuid) from public,anon;grant execute on function public.approve_fundi_application(uuid) to authenticated;grant execute on function public.reject_fundi_application(uuid) to authenticated;


-- Customer quote requests are stored before the WhatsApp hand-off.
create table if not exists public.quote_requests(
 id uuid primary key default gen_random_uuid(),
 fundi_id uuid not null references public.fundis(id) on delete cascade,
 customer_name text not null,
 company text,
 customer_phone text not null,
 job_description text not null,
 locale text not null default 'sw' check(locale in ('sw','en')),
 status text not null default 'new' check(status in ('new','contacted','closed')),
 created_at timestamptz not null default now()
);
alter table public.quote_requests enable row level security;
drop policy if exists "public create quote requests" on public.quote_requests;
create policy "public create quote requests" on public.quote_requests for insert with check(true);
drop policy if exists "admins read quote requests" on public.quote_requests;
create policy "admins read quote requests" on public.quote_requests for select using(public.is_admin());
drop policy if exists "admins update quote requests" on public.quote_requests;
create policy "admins update quote requests" on public.quote_requests for update using(public.is_admin()) with check(public.is_admin());

-- Explicit grants complement the RLS policies.
grant usage on schema public to anon, authenticated;
grant select on public.districts,public.areas,public.fundis to anon,authenticated;
grant insert on public.fundi_applications,public.quote_requests to anon,authenticated;
grant select,update on public.fundi_applications,public.quote_requests to authenticated;
grant select on public.admins to authenticated;
grant usage,select on all sequences in schema public to anon,authenticated;
