-- Level 3.1: Applied to existing Supabase project via migration.
-- No owner memberships are provisioned in this file; enrollment requires explicit owner approval.

create table public.genesis_cloud_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  approved_at timestamptz not null default now()
);
alter table public.genesis_cloud_members enable row level security;
revoke all privileges on table public.genesis_cloud_members from public, anon, authenticated;
grant select on table public.genesis_cloud_members to authenticated;
create policy "Only read own cloud membership" on public.genesis_cloud_members
  for select to authenticated using ((select auth.uid()) = user_id);

create table public.genesis_workspace (
  user_id uuid primary key references auth.users(id) on delete cascade,
  revision bigint not null default 1 check (revision > 0),
  payload jsonb not null check (jsonb_typeof(payload) = 'object' and octet_length(payload::text) <= 524288),
  updated_at timestamptz not null default now()
);
alter table public.genesis_workspace enable row level security;
revoke all privileges on table public.genesis_workspace from public, anon, authenticated;
grant select, insert, update on table public.genesis_workspace to authenticated;
create policy "Approved owner reads own workspace" on public.genesis_workspace
  for select to authenticated using ((select auth.uid()) = user_id and exists (select 1 from public.genesis_cloud_members m where m.user_id = (select auth.uid())));
create policy "Approved owner creates own workspace" on public.genesis_workspace
  for insert to authenticated with check ((select auth.uid()) = user_id and exists (select 1 from public.genesis_cloud_members m where m.user_id = (select auth.uid())));
create policy "Approved owner updates own workspace" on public.genesis_workspace
  for update to authenticated using ((select auth.uid()) = user_id and exists (select 1 from public.genesis_cloud_members m where m.user_id = (select auth.uid())))
  with check ((select auth.uid()) = user_id and exists (select 1 from public.genesis_cloud_members m where m.user_id = (select auth.uid())));

create function public.genesis_touch_workspace() returns trigger language plpgsql security invoker set search_path = '' as $$ begin new.updated_at = now(); return new; end; $$;
revoke execute on function public.genesis_touch_workspace() from public, anon, authenticated;
create trigger genesis_workspace_touch before update on public.genesis_workspace for each row execute function public.genesis_touch_workspace();
