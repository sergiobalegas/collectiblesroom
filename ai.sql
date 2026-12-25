-- daily limits on AI suggestions: 30 per person, 500 for the whole site
create table public.ai_usage (
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null,
  n int not null default 0,
  primary key (user_id, day)
);
create table public.ai_daily (day date primary key, n int not null default 0);
alter table public.ai_usage enable row level security;
alter table public.ai_daily enable row level security;
revoke all on public.ai_usage, public.ai_daily from anon, authenticated;

create function public.take_ai_credit() returns boolean language plpgsql security definer set search_path = '' as $$
declare today date := (now() at time zone 'utc')::date; ok int;
begin
  if auth.uid() is null then raise exception 'Not logged in'; end if;
  insert into public.ai_usage as u (user_id, day, n) values (auth.uid(), today, 1)
    on conflict (user_id, day) do update set n = u.n + 1 where u.n < 30 returning 1 into ok;
  if ok is null then return false; end if;
  ok := null;
  insert into public.ai_daily as d (day, n) values (today, 1)
    on conflict (day) do update set n = d.n + 1 where d.n < 500 returning 1 into ok;
  return ok is not null;
end $$;
revoke execute on function public.take_ai_credit() from public, anon;
grant execute on function public.take_ai_credit() to authenticated;
