-- new accounts save their public name straight away (run after names.sql)
create or replace function public.new_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (user_id, display_name)
  values (new.id, nullif(trim(left(trim(new.raw_user_meta_data->>'display_name'), 40)), ''));
  insert into public.rooms (user_id, name) values (new.id, 'My Room');
  return new;
end $$;
