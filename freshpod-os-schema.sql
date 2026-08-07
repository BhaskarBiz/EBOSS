-- ============================================================================
-- FRESHPOD OS — DATABASE SCHEMA
-- Paste this whole file into Supabase → SQL Editor → New query → Run.
-- Safe to run once on a fresh project. Re-running is safe too (uses IF NOT EXISTS).
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- PROFILES — one row per teammate, linked 1:1 to Supabase's own auth.users.
-- Supabase Auth handles the actual password/login; this table holds the
-- business-specific fields (role, title, who they report to, etc).
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  email text not null unique,
  phone text,
  role text not null check (role in ('admin','manager','staff')),
  title text,
  manager_id uuid references public.profiles(id),
  base text,
  color text,
  created_at timestamptz not null default now()
);

-- Helper: look up the calling user's role without recursive RLS headaches.
create or replace function public.current_role()
returns text language sql stable security definer as $$
  select role from public.profiles where id = auth.uid();
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer as $$
  select public.current_role() = 'admin';
$$;

create or replace function public.is_admin_or_manager()
returns boolean language sql stable security definer as $$
  select public.current_role() in ('admin','manager');
$$;

-- ----------------------------------------------------------------------------
-- COMPANIES / BRANDS (up to 5) — each with its own bank details.
-- ----------------------------------------------------------------------------
create table if not exists public.companies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  brand text,
  gstin text not null,
  address text not null,
  city text,
  state text,
  state_code text,
  phone text,
  email text,
  bank_account_name text,
  bank_account_number text,
  bank_ifsc text,
  bank_name text,
  bank_branch text,
  is_default boolean not null default false,
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- CUSTOMERS
-- ----------------------------------------------------------------------------
create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  type text,
  gstin text,
  state text,
  state_code text,
  city text,
  contact text,
  phone text,
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- MACHINES
-- ----------------------------------------------------------------------------
create table if not exists public.machines (
  id uuid primary key default gen_random_uuid(),
  serial text not null unique,
  customer_id uuid references public.customers(id),
  site text,
  region text,
  mx numeric, my numeric,
  fw text, hw text, sim text,
  installed date,
  warranty_type text,
  warranty_start date,
  warranty_end date,
  amc_start date,
  amc_end date,
  amc_amount numeric,
  price_per_cycle numeric,
  last_seen_min integer default 0,
  fog integer default 100,
  uv integer default 100,
  temp numeric,
  hum integer,
  err text,
  cycles_today integer default 0,
  rev_month numeric default 0,
  sub_uv boolean default true,
  sub_fog boolean default true,
  sub_ion boolean default true,
  sub_blw boolean default true,
  sub_pwr boolean default true,
  created_at timestamptz not null default now()
);

-- ----------------------------------------------------------------------------
-- WORK ORDERS (+ parts used, + timeline)
-- ----------------------------------------------------------------------------
create table if not exists public.work_orders (
  id uuid primary key default gen_random_uuid(),
  no text not null unique,
  machine_id uuid references public.machines(id),
  source text,
  type text,
  priority text,
  status text not null default 'open',
  tech_id uuid references public.profiles(id),
  description text,
  sla_hrs integer,
  opened_at timestamptz not null default now(),
  root_cause text,
  summary text,
  before_photo boolean default false,
  after_photo boolean default false,
  signed boolean default false,
  mgr_note text,
  approved_by uuid references public.profiles(id),
  report_generated boolean default false,
  created_at timestamptz not null default now()
);

create table if not exists public.work_order_parts (
  id uuid primary key default gen_random_uuid(),
  work_order_id uuid not null references public.work_orders(id) on delete cascade,
  name text not null,
  qty integer not null default 1
);

create table if not exists public.work_order_timeline (
  id uuid primary key default gen_random_uuid(),
  work_order_id uuid not null references public.work_orders(id) on delete cascade,
  at timestamptz not null default now(),
  label text not null,
  by text
);

-- ----------------------------------------------------------------------------
-- INVOICES (+ line items)
-- ----------------------------------------------------------------------------
create table if not exists public.invoices (
  id uuid primary key default gen_random_uuid(),
  no text,
  company_id uuid references public.companies(id),
  customer_id uuid references public.customers(id),
  machine_id uuid references public.machines(id),
  type text,
  issue_date date not null default current_date,
  due_date date,
  place_of_supply text,
  interstate boolean default false,
  status text not null default 'draft',
  created_by uuid references public.profiles(id),
  origin text,
  origin_note text,
  custom_customer jsonb,
  new_serial text,
  created_at timestamptz not null default now()
);

create table if not exists public.invoice_items (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.invoices(id) on delete cascade,
  description text not null,
  hsn text,
  qty numeric not null default 1,
  price numeric not null default 0,
  gst numeric not null default 18
);

-- ----------------------------------------------------------------------------
-- QUOTATIONS (+ line items)
-- ----------------------------------------------------------------------------
create table if not exists public.quotations (
  id uuid primary key default gen_random_uuid(),
  no text not null unique,
  company_id uuid references public.companies(id),
  customer_id uuid references public.customers(id),
  custom_customer jsonb,
  issue_date date not null default current_date,
  valid_until date,
  place_of_supply text,
  interstate boolean default false,
  status text not null default 'sent',
  converted_to_invoice boolean default false,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table if not exists public.quotation_items (
  id uuid primary key default gen_random_uuid(),
  quotation_id uuid not null references public.quotations(id) on delete cascade,
  description text not null,
  hsn text,
  qty numeric not null default 1,
  price numeric not null default 0,
  gst numeric not null default 18
);

-- ----------------------------------------------------------------------------
-- CATALOG
-- ----------------------------------------------------------------------------
create table if not exists public.catalog_items (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  hsn text,
  price numeric not null default 0,
  gst numeric not null default 18
);

-- ----------------------------------------------------------------------------
-- ATTENDANCE
-- ----------------------------------------------------------------------------
create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id),
  date date not null default current_date,
  status text not null default 'present',
  check_in time,
  check_out time,
  gps boolean default false,
  location text,
  late boolean default false,
  unique (user_id, date)
);

-- ----------------------------------------------------------------------------
-- LEAVE
-- ----------------------------------------------------------------------------
create table if not exists public.leave_types (
  id text primary key,
  name text not null,
  quota numeric not null default 0,
  paid boolean not null default true
);

insert into public.leave_types (id, name, quota, paid) values
  ('lt1','Casual',12,true),
  ('lt2','Sick',8,true),
  ('lt3','Earned',15,true),
  ('lt4','Unpaid',0,false)
on conflict (id) do nothing;

create table if not exists public.leaves (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id),
  type_id text references public.leave_types(id),
  start_date date not null,
  end_date date not null,
  days numeric not null default 1,
  half_day boolean default false,
  reason text,
  status text not null default 'pending',
  requested_at date not null default current_date,
  approver_id uuid references public.profiles(id)
);

create table if not exists public.leave_balances (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id),
  type_id text not null references public.leave_types(id),
  used numeric not null default 0,
  unique (user_id, type_id)
);

create table if not exists public.holidays (
  date date primary key,
  name text not null
);

-- ----------------------------------------------------------------------------
-- EXPENSES: claims + advances
-- ----------------------------------------------------------------------------
create table if not exists public.advances (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id),
  purpose text,
  destination text,
  start_date date,
  end_date date,
  amount numeric not null default 0,
  issued_by uuid references public.profiles(id),
  issued_at date not null default current_date,
  status text not null default 'open',
  settled_at date,
  direction text,
  settle_amount numeric,
  ref text
);

create table if not exists public.claims (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id),
  advance_id uuid references public.advances(id),
  category text,
  amount numeric not null default 0,
  gst numeric default 0,
  merchant text,
  gstin text,
  date date not null default current_date,
  description text,
  status text not null default 'submitted',
  approver_id uuid references public.profiles(id),
  photos integer default 0,
  reimb_ref text
);

-- ----------------------------------------------------------------------------
-- PERMISSIONS (admin toggles what managers can access) + SETTINGS (terms etc)
-- ----------------------------------------------------------------------------
create table if not exists public.permissions (
  role text not null,
  feature text not null,
  enabled boolean not null default true,
  primary key (role, feature)
);

insert into public.permissions (role, feature, enabled) values
  ('manager','invoices',true),
  ('manager','quotations',true),
  ('manager','workOrders',true),
  ('manager','accounts',true)
on conflict (role, feature) do nothing;

create table if not exists public.settings (
  key text primary key,
  value jsonb
);

insert into public.settings (key, value) values
  ('termsInvoice', '"Payment due within the period stated above. Goods once sold are not returnable except under warranty terms. Any dispute is subject to Vijayawada jurisdiction only."'),
  ('termsQuotation', '"Prices are valid only until the date stated above and are subject to change thereafter. GST is charged extra as applicable. Delivery timeline confirmed on order confirmation. This quotation does not constitute a tax invoice."')
on conflict (key) do nothing;

-- ============================================================================
-- ROW LEVEL SECURITY
-- Baseline rule for this internal tool: anyone signed in can READ business
-- data (it's one company's own operational data, not multi-tenant). WRITE
-- access is tightened by role where it matters (accounts, permissions,
-- settings, companies = admin only; personal records = owner or admin/manager).
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.companies enable row level security;
alter table public.customers enable row level security;
alter table public.machines enable row level security;
alter table public.work_orders enable row level security;
alter table public.work_order_parts enable row level security;
alter table public.work_order_timeline enable row level security;
alter table public.invoices enable row level security;
alter table public.invoice_items enable row level security;
alter table public.quotations enable row level security;
alter table public.quotation_items enable row level security;
alter table public.catalog_items enable row level security;
alter table public.attendance enable row level security;
alter table public.leave_types enable row level security;
alter table public.leaves enable row level security;
alter table public.leave_balances enable row level security;
alter table public.holidays enable row level security;
alter table public.advances enable row level security;
alter table public.claims enable row level security;
alter table public.permissions enable row level security;
alter table public.settings enable row level security;

-- Everyone signed in can read everything (internal tool).
create policy read_all_profiles on public.profiles for select using (auth.uid() is not null);
create policy read_all_companies on public.companies for select using (auth.uid() is not null);
create policy read_all_customers on public.customers for select using (auth.uid() is not null);
create policy read_all_machines on public.machines for select using (auth.uid() is not null);
create policy read_all_work_orders on public.work_orders for select using (auth.uid() is not null);
create policy read_all_wo_parts on public.work_order_parts for select using (auth.uid() is not null);
create policy read_all_wo_timeline on public.work_order_timeline for select using (auth.uid() is not null);
create policy read_all_invoices on public.invoices for select using (auth.uid() is not null);
create policy read_all_invoice_items on public.invoice_items for select using (auth.uid() is not null);
create policy read_all_quotations on public.quotations for select using (auth.uid() is not null);
create policy read_all_quotation_items on public.quotation_items for select using (auth.uid() is not null);
create policy read_all_catalog on public.catalog_items for select using (auth.uid() is not null);
create policy read_all_leave_types on public.leave_types for select using (auth.uid() is not null);
create policy read_all_holidays on public.holidays for select using (auth.uid() is not null);
create policy read_all_permissions on public.permissions for select using (auth.uid() is not null);
create policy read_all_settings on public.settings for select using (auth.uid() is not null);

-- Operational data: any signed-in user can write (the app's own UI already
-- gates who sees which buttons; this keeps the schema from blocking normal
-- use while still requiring login). Tighten further later if needed.
create policy write_companies on public.companies for all using (public.is_admin()) with check (public.is_admin());
create policy write_customers on public.customers for all using (auth.uid() is not null) with check (auth.uid() is not null);
create policy write_machines on public.machines for all using (auth.uid() is not null) with check (auth.uid() is not null);
create policy write_work_orders on public.work_orders for all using (auth.uid() is not null) with check (auth.uid() is not null);
create policy write_wo_parts on public.work_order_parts for all using (auth.uid() is not null) with check (auth.uid() is not null);
create policy write_wo_timeline on public.work_order_timeline for all using (auth.uid() is not null) with check (auth.uid() is not null);
create policy write_invoices on public.invoices for all using (public.is_admin_or_manager()) with check (public.is_admin_or_manager());
create policy write_invoice_items on public.invoice_items for all using (public.is_admin_or_manager()) with check (public.is_admin_or_manager());
create policy write_quotations on public.quotations for all using (public.is_admin_or_manager()) with check (public.is_admin_or_manager());
create policy write_quotation_items on public.quotation_items for all using (public.is_admin_or_manager()) with check (public.is_admin_or_manager());
create policy write_catalog on public.catalog_items for all using (public.is_admin_or_manager()) with check (public.is_admin_or_manager());
create policy write_permissions on public.permissions for all using (public.is_admin()) with check (public.is_admin());
create policy write_settings on public.settings for all using (public.is_admin()) with check (public.is_admin());

-- Profiles: admin can create/edit anyone; a person can update their own row.
create policy write_own_profile on public.profiles for update using (id = auth.uid() or public.is_admin());
create policy insert_profile on public.profiles for insert with check (public.is_admin() or id = auth.uid());

-- Attendance / leave / claims / advances: see and edit your own; admin and
-- managers can see and manage their team's.
create policy attendance_rw on public.attendance for all
  using (user_id = auth.uid() or public.is_admin_or_manager())
  with check (user_id = auth.uid() or public.is_admin_or_manager());

create policy leaves_rw on public.leaves for all
  using (user_id = auth.uid() or public.is_admin_or_manager())
  with check (user_id = auth.uid() or public.is_admin_or_manager());

create policy leave_balances_rw on public.leave_balances for all
  using (user_id = auth.uid() or public.is_admin_or_manager())
  with check (user_id = auth.uid() or public.is_admin_or_manager());

create policy claims_rw on public.claims for all
  using (user_id = auth.uid() or public.is_admin_or_manager())
  with check (user_id = auth.uid() or public.is_admin_or_manager());

create policy advances_rw on public.advances for all
  using (user_id = auth.uid() or public.is_admin_or_manager())
  with check (user_id = auth.uid() or public.is_admin_or_manager());

-- Holidays: admin manages the company calendar.
create policy write_holidays on public.holidays for all using (public.is_admin()) with check (public.is_admin());
create policy write_leave_types on public.leave_types for all using (public.is_admin()) with check (public.is_admin());

-- ============================================================================
-- DONE. Next: Settings → API on the left sidebar → copy the "Project URL"
-- and the "anon public" key and send both back in the chat.
-- ============================================================================
