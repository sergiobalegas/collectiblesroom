-- a Room can be renamed once every 30 days
alter table public.rooms add column renamed_at timestamptz;
create function public.limit_room_rename() returns trigger language plpgsql set search_path = '' as $$
begin
  if new.name is distinct from old.name then
    if old.renamed_at > now() - interval '30 days' then
      raise exception 'A Room can be renamed once every 30 days.';
    end if;
    new.renamed_at = now();
  end if;
  return new;
end $$;
revoke execute on function public.limit_room_rename() from public, anon, authenticated;
create trigger room_rename_limit before update on public.rooms for each row execute function public.limit_room_rename();

-- people can delete their own account; profile, Rooms, objects, likes and Stamps go with it
create function public.delete_my_account() returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Not logged in'; end if;
  delete from auth.users where id = auth.uid();
end $$;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- later: the 30-day limit moved from Rooms to the public name (see names_limit.sql)
