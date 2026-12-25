-- country becomes part of the public profile, for "From your country" in Explore
alter table public.profiles add column country text check (country ~ '^[A-Z]{2}$');
update public.profiles p set country = u.raw_user_meta_data->>'country'
  from auth.users u where u.id = p.user_id and u.raw_user_meta_data->>'country' ~ '^[A-Z]{2}$';
create function public.sync_country() returns trigger language plpgsql security definer set search_path = '' as $$
declare code text := new.raw_user_meta_data->>'country';
begin
  if code ~ '^[A-Z]{2}$' then update public.profiles set country = code where user_id = new.id; end if;
  return null;
end $$;
revoke execute on function public.sync_country() from public, anon, authenticated;
create trigger zz_profile_country after insert or update of raw_user_meta_data on auth.users
  for each row execute function public.sync_country();
