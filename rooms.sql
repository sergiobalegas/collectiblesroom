-- collectiblesroom: several rooms per account (run after setup.sql)
create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(user_id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 60),
  categories jsonb check (categories is null or (jsonb_typeof(categories) = 'array' and jsonb_array_length(categories) <= 200)),
  created_at timestamptz not null default now()
);
create index on public.rooms (user_id);
alter table public.rooms enable row level security;
grant select on public.rooms to anon, authenticated;
grant insert, update, delete on public.rooms to authenticated;
create policy "read rooms" on public.rooms for select to anon, authenticated using (true);
create policy "add own rooms" on public.rooms for insert to authenticated with check (user_id = (select auth.uid()));
create policy "edit own rooms" on public.rooms for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "delete own rooms" on public.rooms for delete to authenticated using (user_id = (select auth.uid()));

insert into public.rooms (user_id, name, categories) select user_id, collection_name, categories from public.profiles;

alter table public.items add column room_id uuid references public.rooms(id) on delete cascade;
update public.items i set room_id = r.id from public.rooms r where r.user_id = i.user_id;
create index on public.items (room_id);

-- an item saved without a room goes to the owner's first room
create function public.default_room() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.room_id is null then
    select id into new.room_id from public.rooms where user_id = new.user_id order by created_at limit 1;
  end if;
  return new;
end $$;
revoke execute on function public.default_room() from public, anon, authenticated;
create trigger item_room before insert on public.items for each row execute function public.default_room();
alter table public.items alter column room_id set not null;

drop policy "add own items" on public.items;
create policy "add own items" on public.items for insert to authenticated
  with check (user_id = (select auth.uid()) and exists (select 1 from public.rooms r where r.id = room_id and r.user_id = (select auth.uid())));
drop policy "edit own items" on public.items;
create policy "edit own items" on public.items for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and exists (select 1 from public.rooms r where r.id = room_id and r.user_id = (select auth.uid())));

create or replace function public.new_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
declare n text := coalesce(nullif(left(trim(new.raw_user_meta_data->>'collection_name'), 60), ''), 'My room');
begin
  insert into public.profiles (user_id, collection_name) values (new.id, n);
  insert into public.rooms (user_id, name) values (new.id, n);
  return new;
end $$;
