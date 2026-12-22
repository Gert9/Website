-- Run once in the Supabase SQL Editor for the Kumo project.
begin;
create table public.kumo_entries (
  owner uuid not null references auth.users(id) on delete cascade,
  anime_id bigint not null check (anime_id > 0),
  modified bigint not null,
  entry jsonb,
  primary key (owner, anime_id)
);
alter table public.kumo_entries enable row level security;
revoke all on public.kumo_entries from public, anon, authenticated;
grant select,insert,update on public.kumo_entries to authenticated;
create policy own_entries on public.kumo_entries for all to authenticated
  using (owner = (select auth.uid())) with check (owner = (select auth.uid()));

-- A null entry records a removal, so offline devices cannot resurrect it.
create function public.kumo_sync(changes jsonb) returns jsonb
language plpgsql security invoker set search_path = '' as $$
begin
  insert into public.kumo_entries as oldrow (owner,anime_id,modified,entry)
    select auth.uid(), c.anime_id,c.modified,c.entry
    from jsonb_to_recordset(changes) as c(anime_id bigint,modified bigint,entry jsonb)
    order by c.anime_id
    on conflict (owner,anime_id) do update
      set modified=excluded.modified,entry=excluded.entry
      where excluded.modified > oldrow.modified;
  return (select coalesce(jsonb_object_agg(anime_id,entry) filter (where entry is not null),'{}'::jsonb)
    from public.kumo_entries where owner=auth.uid());
end;
$$;
revoke all on function public.kumo_sync(jsonb) from public, anon;
grant execute on function public.kumo_sync(jsonb) to authenticated;
commit;
