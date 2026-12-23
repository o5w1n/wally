-- Waitlist sign-ups for the Wally website.
-- The website holds only the publishable key. It can call join_waitlist() and nothing else:
-- both tables have RLS on with no policies, and direct table access is revoked.

create table public.waitlist (
  id bigint generated always as identity primary key,
  email text not null unique,
  created_at timestamptz not null default now(),
  constraint waitlist_email_format check (
    email = lower(email) and length(email) <= 254 and email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'
  )
);

create table public.waitlist_attempts (
  id bigint generated always as identity primary key,
  ip_hash text not null check (length(ip_hash) = 64),
  created_at timestamptz not null default now()
);

create index waitlist_attempts_ip_hash_idx on public.waitlist_attempts (ip_hash);
create index waitlist_attempts_created_at_idx on public.waitlist_attempts (created_at);

alter table public.waitlist enable row level security;
alter table public.waitlist_attempts enable row level security;

revoke all on table public.waitlist, public.waitlist_attempts from anon, authenticated;

-- Returns 'ok' for new and repeat emails alike, so the form never reveals who has joined.
create function public.join_waitlist(p_email text, p_ip_hash text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- One attempt at a time per connection, so parallel requests can't slip past the limit.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_ip_hash, 0));

  -- Attempts are only needed for an hour, so nobody's address hash is kept longer than the next sign-up.
  delete from public.waitlist_attempts where created_at < pg_catalog.now() - interval '1 hour';

  -- Mobile networks put many people behind one address, so the limit is generous.
  if (select pg_catalog.count(*) from public.waitlist_attempts where ip_hash = p_ip_hash) >= 20 then
    return 'rate_limited';
  end if;

  insert into public.waitlist_attempts (ip_hash) values (p_ip_hash);
  insert into public.waitlist (email) values (pg_catalog.lower(p_email)) on conflict (email) do nothing;
  return 'ok';
end;
$$;

revoke execute on function public.join_waitlist(text, text) from public, authenticated;
grant execute on function public.join_waitlist(text, text) to anon;
