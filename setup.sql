-- collectiblesroom: run once in Supabase > SQL Editor > New query > Run

create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  collection_name text not null default 'My collection' check (char_length(collection_name) between 1 and 60),
  categories jsonb check (categories is null or (jsonb_typeof(categories) = 'array' and jsonb_array_length(categories) <= 200))
);

create table public.items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(user_id) on delete cascade,
  name text not null check (char_length(trim(name)) between 1 and 80),
  cat text not null check (char_length(cat) between 1 and 30),
  photo_path text not null,
  created_at timestamptz not null default now()
);

-- every new account gets a profile
create function public.new_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (user_id, collection_name)
  values (new.id, coalesce(nullif(left(trim(new.raw_user_meta_data->>'collection_name'), 60), ''), 'My collection'));
  return new;
end $$;
revoke execute on function public.new_profile() from public, anon, authenticated;
create trigger on_new_user after insert on auth.users
  for each row execute function public.new_profile();

alter table public.profiles enable row level security;
alter table public.items enable row level security;

grant select on public.profiles, public.items to anon, authenticated;
grant update on public.profiles to authenticated;
grant insert, update, delete on public.items to authenticated;

create policy "read profiles" on public.profiles for select to anon, authenticated using (true);
create policy "edit own profile" on public.profiles for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create policy "read items" on public.items for select to anon, authenticated using (true);
create policy "add own items" on public.items for insert to authenticated
  with check (user_id = (select auth.uid()));
create policy "edit own items" on public.items for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "delete own items" on public.items for delete to authenticated
  using (user_id = (select auth.uid()));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', true, 5242880, array['image/jpeg']);

create policy "upload own photos" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "see own photos" on storage.objects for select to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "delete own photos" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
