-- public owner names, used by search (run after rooms.sql)
alter table public.profiles add column display_name text check (display_name is null or char_length(trim(display_name)) between 1 and 40);
create or replace function public.new_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
declare n text := coalesce(nullif(left(trim(new.raw_user_meta_data->>'collection_name'), 60), ''), 'My Room');
begin
  insert into public.profiles (user_id, collection_name) values (new.id, n);
  insert into public.rooms (user_id, name) values (new.id, n);
  return new;
end $$;
