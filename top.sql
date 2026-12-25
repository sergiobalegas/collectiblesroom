-- Top objects: owners pin up to 10 of their own to show on their public profile
alter table public.items add column pinned boolean not null default false;
grant update (pinned) on public.items to authenticated;
create function public.limit_pins() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.pinned and not old.pinned then
    perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 0));
    if (select count(*) from public.items where user_id = new.user_id and pinned) >= 10 then
      raise exception 'You can have 10 Top objects at most';
    end if;
  end if;
  return new;
end $$;
revoke execute on function public.limit_pins() from public, anon, authenticated;
create trigger pin_limit before update of pinned on public.items for each row execute function public.limit_pins();
