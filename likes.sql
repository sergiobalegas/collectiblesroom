-- Room stamps (1 a day per person) and object likes (1 per person per object)
alter table public.rooms add column stamps int not null default 0;
alter table public.items add column likes int not null default 0;

-- owners cannot write their own counters
revoke insert, update on public.rooms, public.items from authenticated;
grant insert (name, categories) on public.rooms to authenticated;
grant update (name, categories) on public.rooms to authenticated;
grant insert (name, cat, photo_path, room_id) on public.items to authenticated;
grant update (name, cat) on public.items to authenticated;

create table public.stamps (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  day date not null default ((now() at time zone 'utc')::date),
  room_id uuid not null references public.rooms(id) on delete cascade,
  primary key (user_id, day)
);
create index on public.stamps (room_id);
create table public.likes (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  item_id uuid not null references public.items(id) on delete cascade,
  primary key (user_id, item_id)
);
create index on public.likes (item_id);
alter table public.stamps enable row level security;
alter table public.likes enable row level security;
revoke all on public.stamps, public.likes from anon, authenticated;
grant select, delete on public.stamps, public.likes to authenticated;
grant insert (room_id) on public.stamps to authenticated;
grant insert (item_id) on public.likes to authenticated;

create policy "see own stamps" on public.stamps for select to authenticated using (user_id = (select auth.uid()));
create policy "stamp others" on public.stamps for insert to authenticated with check (
  user_id = (select auth.uid()) and exists (select 1 from public.rooms r where r.id = room_id and r.user_id <> (select auth.uid())));
create policy "undo todays stamp" on public.stamps for delete to authenticated
  using (user_id = (select auth.uid()) and day = (now() at time zone 'utc')::date);
create policy "see own likes" on public.likes for select to authenticated using (user_id = (select auth.uid()));
create policy "like others" on public.likes for insert to authenticated with check (
  user_id = (select auth.uid()) and exists (select 1 from public.items i where i.id = item_id and i.user_id <> (select auth.uid())));
create policy "unlike" on public.likes for delete to authenticated using (user_id = (select auth.uid()));

create function public.count_stamp() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then update public.rooms set stamps = stamps + 1 where id = new.room_id;
  else update public.rooms set stamps = stamps - 1 where id = old.room_id; end if;
  return null;
end $$;
create function public.count_like() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then update public.items set likes = likes + 1 where id = new.item_id;
  else update public.items set likes = likes - 1 where id = old.item_id; end if;
  return null;
end $$;
revoke execute on function public.count_stamp(), public.count_like() from public, anon, authenticated;
create trigger stamp_count after insert or delete on public.stamps for each row execute function public.count_stamp();
create trigger like_count after insert or delete on public.likes for each row execute function public.count_like();
