-- public owner profiles: an avatar picked from a list, and private following with a public follower count
alter table public.profiles add column avatar text check (avatar in ('🦊','🐼','🐸','🐙','🦉','🐯','🦄','🐲','🤖','👾','🚀','🎩','🎸','🎮','⚽','💎'));
alter table public.profiles add column followers int not null default 0;
-- people may change only their own name and avatar (the database keeps the rest)
revoke insert, update, delete on public.profiles from anon, authenticated;
grant update (display_name, avatar) on public.profiles to authenticated;

create table public.follows (
  follower uuid not null default auth.uid() references auth.users(id) on delete cascade,
  followed uuid not null references auth.users(id) on delete cascade,
  primary key (follower, followed),
  check (follower <> followed)
);
create index on public.follows (followed);
alter table public.follows enable row level security;
revoke all on public.follows from anon, authenticated;
grant select, delete on public.follows to authenticated;
grant insert (followed) on public.follows to authenticated;
create policy "see who I follow" on public.follows for select to authenticated using (follower = (select auth.uid()));
create policy "follow" on public.follows for insert to authenticated with check (follower = (select auth.uid()));
create policy "unfollow" on public.follows for delete to authenticated using (follower = (select auth.uid()));
create function public.count_follow() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then update public.profiles set followers = followers + 1 where user_id = new.followed;
  else update public.profiles set followers = followers - 1 where user_id = old.followed; end if;
  return null;
end $$;
revoke execute on function public.count_follow() from public, anon, authenticated;
create trigger follow_count after insert or delete on public.follows for each row execute function public.count_follow();
