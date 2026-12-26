create table public.genesis_chat_slots(owner uuid not null references auth.users(id) on delete cascade, day_utc date not null default (now() at time zone 'utc')::date, slot smallint not null check(slot between 1 and 19), primary key(owner,day_utc,slot));
alter table public.genesis_chat_slots enable row level security;
revoke all on public.genesis_chat_slots from anon,authenticated,public;
grant select,insert on public.genesis_chat_slots to authenticated;
create policy own_slots on public.genesis_chat_slots for select to authenticated using(owner=(select auth.uid()));
create policy reserve_slot on public.genesis_chat_slots for insert to authenticated with check(owner=(select auth.uid()) and day_utc=(now() at time zone 'utc')::date and exists(select 1 from public.genesis_cloud_members m where m.user_id=(select auth.uid())));
create function public.genesis_quota(reserve boolean default false) returns integer language plpgsql security invoker set search_path='' as $$
declare n int;
begin
if not exists(select 1 from public.genesis_cloud_members where user_id=auth.uid()) then return -1; end if;
if not reserve then return (select count(*)::integer from public.genesis_chat_slots where owner=auth.uid() and day_utc=(now() at time zone 'utc')::date); end if;
for n in 1..19 loop
insert into public.genesis_chat_slots(owner,slot) values(auth.uid(),n) on conflict do nothing;
if found then return n; end if;
end loop;
return 0;
end $$;
revoke execute on function public.genesis_quota(boolean) from public,anon;
grant execute on function public.genesis_quota(boolean) to authenticated;