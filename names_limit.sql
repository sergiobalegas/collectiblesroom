drop trigger room_rename_limit on public.rooms;
drop function public.limit_room_rename();
alter table public.profiles add column name_changed_at timestamptz;
create function public.limit_name_change() returns trigger language plpgsql set search_path = '' as $$
begin
  new.name_changed_at = old.name_changed_at;
  if new.display_name is distinct from old.display_name then
    if old.name_changed_at > now() - interval '30 days' then
      raise exception 'Your public name can be changed once every 30 days.';
    end if;
    new.name_changed_at = now();
  end if;
  return new;
end $$;
revoke execute on function public.limit_name_change() from public, anon, authenticated;
create trigger profile_name_limit before update on public.profiles for each row execute function public.limit_name_change();
