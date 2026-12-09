create table if not exists public.profiles (
  id            uuid        primary key references auth.users (id) on delete cascade,
  email         text        not null default '',
  display_name  text        not null default '',
  role          text        not null default 'user'   check (role in ('user', 'admin')),
  status        text        not null default 'active' check (status in ('active', 'suspended')),
  created_at    timestamptz not null default now(),
  last_seen     timestamptz
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, email, display_name)
  values (new.id, coalesce(new.email, ''), coalesce(new.raw_user_meta_data ->> 'name', ''))
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

insert into public.profiles (id, email, display_name)
  select id, coalesce(email, ''), coalesce(raw_user_meta_data ->> 'name', '') from auth.users
  on conflict (id) do nothing;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function public.is_active()
returns boolean language sql stable security definer set search_path = '' as $$
  select not exists (select 1 from public.profiles where id = auth.uid() and status = 'suspended');
$$;

create table if not exists public.admin_audit (
  id           uuid        primary key default gen_random_uuid(),
  admin_id     uuid        references auth.users (id) on delete set null,
  admin_email  text        not null default '',
  action       text        not null default '',
  target       text        not null default '',
  detail       jsonb       not null default '{}'::jsonb,
  created_at   timestamptz not null default now()
);

create index if not exists admin_audit_time_idx on public.admin_audit (created_at desc);

create or replace function public.audit(act text, tgt text, info jsonb default '{}'::jsonb)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
  insert into public.admin_audit (admin_id, admin_email, action, target, detail)
  values (auth.uid(), coalesce((select email from public.profiles where id = auth.uid()), ''),
          coalesce(act, ''), coalesce(tgt, ''), coalesce(info, '{}'::jsonb));
end;
$$;

create or replace function public.protect_profile()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if (new.role is distinct from old.role or new.status is distinct from old.status)
     and auth.uid() is not null and not public.is_admin() then
    raise exception 'Only admins can change role or status' using errcode = '42501';
  end if;
  if new.email is distinct from old.email and auth.uid() is not null then
    new.email := old.email;
  end if;
  if old.role = 'admin' and new.role <> 'admin'
     and (select count(*) from public.profiles where role = 'admin') <= 1 then
    raise exception 'Keep at least one admin';
  end if;
  if auth.uid() is not null and new.role is distinct from old.role then
    insert into public.admin_audit (admin_id, admin_email, action, target, detail)
    values (auth.uid(), coalesce((select email from public.profiles where id = auth.uid()), ''),
            'user.role', old.email, jsonb_build_object('from', old.role, 'to', new.role));
  end if;
  if auth.uid() is not null and new.status is distinct from old.status then
    insert into public.admin_audit (admin_id, admin_email, action, target, detail)
    values (auth.uid(), coalesce((select email from public.profiles where id = auth.uid()), ''),
            'user.status', old.email, jsonb_build_object('from', old.status, 'to', new.status));
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_protect on public.profiles;
create trigger profiles_protect before update on public.profiles
  for each row execute function public.protect_profile();

alter table public.profiles    enable row level security;
alter table public.admin_audit enable row level security;

drop policy if exists "profiles read" on public.profiles;
create policy "profiles read" on public.profiles for select to authenticated
  using (id = (select auth.uid()) or public.is_admin());

drop policy if exists "profiles update" on public.profiles;
create policy "profiles update" on public.profiles for update to authenticated
  using (id = (select auth.uid()) or public.is_admin())
  with check (id = (select auth.uid()) or public.is_admin());

drop policy if exists "audit read" on public.admin_audit;
create policy "audit read" on public.admin_audit for select to authenticated
  using (public.is_admin());

create table if not exists public.devices (
  user_id      uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  id           text        not null,
  name         text        not null default '',
  platform     text        not null default '',
  app_version  text        not null default '',
  last_seen    timestamptz not null default now(),
  revoked      boolean     not null default false,
  created_at   timestamptz not null default now(),
  primary key (user_id, id)
);

alter table public.devices enable row level security;

drop policy if exists "own devices" on public.devices;
create policy "own devices" on public.devices for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "admin devices read" on public.devices;
create policy "admin devices read" on public.devices for select to authenticated
  using (public.is_admin());

drop policy if exists "admin devices" on public.devices;
create policy "admin devices" on public.devices for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create table if not exists public.couples (
  id          uuid        primary key default gen_random_uuid(),
  join_code   text        not null unique default upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6)),
  started_on  date,
  created_by  uuid        default auth.uid() references auth.users (id) on delete set null,
  created_at  timestamptz not null default now()
);

create table if not exists public.couple_members (
  couple_id  uuid        not null references public.couples (id) on delete cascade,
  user_id    uuid        not null unique references auth.users (id) on delete cascade,
  joined_at  timestamptz not null default now(),
  primary key (couple_id, user_id)
);

create or replace function public.is_couple_member(couple uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.couple_members where couple_id = couple and user_id = auth.uid());
$$;

create table if not exists public.items (
  couple_id          uuid        not null references public.couples (id) on delete cascade,
  id                 text        not null,
  kind               text        not null default '',
  data               jsonb       not null default '{}'::jsonb check (octet_length(data::text) < 524288),
  author             text        not null default '',
  private_to         uuid,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  deleted            boolean     not null default false,
  server_updated_at  timestamptz not null default clock_timestamp(),
  primary key (couple_id, id)
);

create index if not exists items_pull_idx on public.items (couple_id, server_updated_at);
create index if not exists items_kind_idx on public.items (kind);
create index if not exists items_author_idx on public.items (author);

create or replace function public.dearly_touch()
returns trigger language plpgsql as $$
begin
  if tg_op = 'UPDATE' and new.updated_at < old.updated_at then
    return old;
  end if;
  new.server_updated_at := clock_timestamp();
  return new;
end;
$$;

drop trigger if exists items_touch on public.items;
create trigger items_touch before insert or update on public.items
  for each row execute function public.dearly_touch();

create or replace function public.create_couple()
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  c uuid;
begin
  if auth.uid() is null or not public.is_active() then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  select couple_id into c from public.couple_members where user_id = auth.uid();
  if c is not null then
    return c;
  end if;
  insert into public.couples (created_by) values (auth.uid()) returning id into c;
  insert into public.couple_members (couple_id, user_id) values (c, auth.uid());
  return c;
end;
$$;

create or replace function public.join_couple(code text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
  target uuid;
  mine uuid;
begin
  if auth.uid() is null or not public.is_active() then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  select id into target from public.couples where join_code = upper(trim(code));
  if target is null then
    raise exception 'No space has that code. Check it and try again.' using errcode = 'P0002';
  end if;
  select couple_id into mine from public.couple_members where user_id = auth.uid();
  if mine = target then
    return target;
  end if;
  if (select count(*) from public.couple_members where couple_id = target) >= 2 then
    raise exception 'That space already has two people.' using errcode = '42501';
  end if;
  if mine is not null then
    if (select count(*) from public.couple_members where couple_id = mine) > 1 then
      raise exception 'Leave your current space first.' using errcode = '42501';
    end if;
    update public.items set couple_id = target, updated_at = now()
     where couple_id = mine
       and id not in (select id from public.items where couple_id = target);
    delete from public.couples where id = mine;
  end if;
  insert into public.couple_members (couple_id, user_id) values (target, auth.uid());
  return target;
end;
$$;

create or replace function public.leave_couple()
returns void language plpgsql security definer set search_path = '' as $$
declare
  c uuid;
begin
  select couple_id into c from public.couple_members where user_id = auth.uid();
  if c is null then
    return;
  end if;
  delete from public.couple_members where couple_id = c and user_id = auth.uid();
  if not exists (select 1 from public.couple_members where couple_id = c) then
    delete from public.couples where id = c;
  end if;
end;
$$;

create or replace function public.new_couple_code()
returns text language plpgsql security definer set search_path = '' as $$
declare
  c text;
begin
  update public.couples set join_code = upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6))
   where id = (select couple_id from public.couple_members where user_id = auth.uid())
   returning join_code into c;
  return c;
end;
$$;

create or replace function public.my_couple()
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', c.id,
    'join_code', c.join_code,
    'started_on', c.started_on,
    'members', (
      select coalesce(jsonb_agg(jsonb_build_object(
               'user_id', m.user_id, 'display_name', p.display_name, 'joined_at', m.joined_at)
               order by m.joined_at), '[]'::jsonb)
        from public.couple_members m
        join public.profiles p on p.id = m.user_id
       where m.couple_id = c.id))
    from public.couples c
    join public.couple_members me on me.couple_id = c.id and me.user_id = auth.uid();
$$;

revoke execute on function public.create_couple() from public, anon;
revoke execute on function public.join_couple(text) from public, anon;
revoke execute on function public.leave_couple() from public, anon;
revoke execute on function public.new_couple_code() from public, anon;
revoke execute on function public.my_couple() from public, anon;
grant execute on function public.create_couple() to authenticated;
grant execute on function public.join_couple(text) to authenticated;
grant execute on function public.leave_couple() to authenticated;
grant execute on function public.new_couple_code() to authenticated;
grant execute on function public.my_couple() to authenticated;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.is_active() to authenticated;
grant execute on function public.is_couple_member(uuid) to authenticated;

alter table public.couples        enable row level security;
alter table public.couple_members enable row level security;
alter table public.items          enable row level security;

drop policy if exists "couples read" on public.couples;
create policy "couples read" on public.couples for select to authenticated
  using (public.is_couple_member(id) or public.is_admin());

drop policy if exists "couples update" on public.couples;
create policy "couples update" on public.couples for update to authenticated
  using (public.is_couple_member(id) and public.is_active())
  with check (public.is_couple_member(id) and public.is_active());

revoke update on public.couples from authenticated;
grant update (started_on) on public.couples to authenticated;

drop policy if exists "members read" on public.couple_members;
create policy "members read" on public.couple_members for select to authenticated
  using (public.is_couple_member(couple_id) or public.is_admin());

drop policy if exists "items read" on public.items;
create policy "items read" on public.items for select to authenticated
  using (public.is_active() and public.is_couple_member(couple_id)
         and (private_to is null or private_to = (select auth.uid())));

drop policy if exists "items insert" on public.items;
create policy "items insert" on public.items for insert to authenticated
  with check (public.is_active() and public.is_couple_member(couple_id)
              and (private_to is null or private_to = (select auth.uid())));

drop policy if exists "items update" on public.items;
create policy "items update" on public.items for update to authenticated
  using (public.is_active() and public.is_couple_member(couple_id)
         and (private_to is null or private_to = (select auth.uid())))
  with check (public.is_active() and public.is_couple_member(couple_id)
              and (private_to is null or private_to = (select auth.uid())));

drop policy if exists "items delete" on public.items;
create policy "items delete" on public.items for delete to authenticated
  using (public.is_active() and public.is_couple_member(couple_id)
         and (private_to is null or private_to = (select auth.uid())));

create table if not exists public.support_tickets (
  id          uuid        primary key default gen_random_uuid(),
  user_id     uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  email       text        not null default '',
  subject     text        not null default '',
  category    text        not null default 'Question',
  status      text        not null default 'open'   check (status in ('open', 'pending', 'resolved', 'closed')),
  priority    text        not null default 'normal' check (priority in ('low', 'normal', 'high', 'urgent')),
  device      text        not null default '',
  source      text        not null default 'app'    check (source in ('app', 'web')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists support_tickets_user_idx on public.support_tickets (user_id, updated_at desc);
create index if not exists support_tickets_status_idx on public.support_tickets (status, updated_at desc);

create table if not exists public.support_messages (
  id           uuid        primary key default gen_random_uuid(),
  ticket_id    uuid        not null references public.support_tickets (id) on delete cascade,
  user_id      uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  from_admin   boolean     not null default false,
  internal     boolean     not null default false,
  body         text        not null default '',
  attachments  jsonb       not null default '[]'::jsonb,
  created_at   timestamptz not null default now()
);

create index if not exists support_messages_ticket_idx on public.support_messages (ticket_id, created_at);

create or replace function public.support_on_message()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.support_tickets
     set updated_at = now(),
         status = case when new.internal then status when new.from_admin then 'pending' else 'open' end
   where id = new.ticket_id;
  return new;
end;
$$;

drop trigger if exists support_message_bump on public.support_messages;
create trigger support_message_bump after insert on public.support_messages
  for each row execute function public.support_on_message();

create or replace function public.protect_ticket()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.priority is distinct from old.priority and auth.uid() is not null and not public.is_admin() then
    raise exception 'Only admins can change priority' using errcode = '42501';
  end if;
  if new.user_id is distinct from old.user_id then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists support_ticket_protect on public.support_tickets;
create trigger support_ticket_protect before update on public.support_tickets
  for each row execute function public.protect_ticket();

alter table public.support_tickets  enable row level security;
alter table public.support_messages enable row level security;

drop policy if exists "tickets read" on public.support_tickets;
create policy "tickets read" on public.support_tickets for select to authenticated
  using (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists "tickets create" on public.support_tickets;
create policy "tickets create" on public.support_tickets for insert to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "tickets update" on public.support_tickets;
create policy "tickets update" on public.support_tickets for update to authenticated
  using (user_id = (select auth.uid()) or public.is_admin())
  with check (user_id = (select auth.uid()) or public.is_admin());

drop policy if exists "tickets delete" on public.support_tickets;
create policy "tickets delete" on public.support_tickets for delete to authenticated
  using (public.is_admin());

drop policy if exists "messages read" on public.support_messages;
create policy "messages read" on public.support_messages for select to authenticated
  using (
    public.is_admin()
    or (internal = false and exists (
          select 1 from public.support_tickets t where t.id = ticket_id and t.user_id = (select auth.uid())))
  );

drop policy if exists "messages create" on public.support_messages;
create policy "messages create" on public.support_messages for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and (
      (from_admin = false and internal = false and exists (
         select 1 from public.support_tickets t where t.id = ticket_id and t.user_id = (select auth.uid())))
      or (from_admin = true and public.is_admin())
    )
  );

create table if not exists public.help_articles (
  id          text        primary key,
  title       text        not null default '',
  body        text        not null default '',
  category    text        not null default 'Getting started',
  sort_order  integer     not null default 0,
  published   boolean     not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

alter table public.help_articles enable row level security;

drop policy if exists "help read" on public.help_articles;
create policy "help read" on public.help_articles for select to anon, authenticated
  using (published or public.is_admin());

drop policy if exists "help manage" on public.help_articles;
create policy "help manage" on public.help_articles for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create table if not exists public.announcements (
  id          uuid        primary key default gen_random_uuid(),
  title       text        not null default '',
  body        text        not null default '',
  level       text        not null default 'info' check (level in ('info', 'success', 'warning')),
  audience    text        not null default 'all'  check (audience in ('all', 'paired', 'solo')),
  active      boolean     not null default true,
  created_by  uuid        default auth.uid() references auth.users (id) on delete set null,
  created_at  timestamptz not null default now()
);

alter table public.announcements enable row level security;

drop policy if exists "announcements read" on public.announcements;
create policy "announcements read" on public.announcements for select to authenticated
  using (active or public.is_admin());

drop policy if exists "announcements manage" on public.announcements;
create policy "announcements manage" on public.announcements for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create table if not exists public.content (
  id          uuid        primary key default gen_random_uuid(),
  type        text        not null check (type in ('question', 'date_idea', 'talk_card', 'sync')),
  text        text        not null default '',
  option_a    text        not null default '',
  option_b    text        not null default '',
  category    text        not null default '',
  active      boolean     not null default true,
  sort_order  integer     not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create index if not exists content_type_idx on public.content (type, active);

alter table public.content enable row level security;

drop policy if exists "content read" on public.content;
create policy "content read" on public.content for select to authenticated
  using (active or public.is_admin());

drop policy if exists "content manage" on public.content;
create policy "content manage" on public.content for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

create table if not exists public.app_config (
  key         text        primary key,
  value       jsonb       not null default '{}'::jsonb,
  updated_at  timestamptz not null default now()
);

alter table public.app_config enable row level security;

drop policy if exists "config read" on public.app_config;
create policy "config read" on public.app_config for select to anon, authenticated
  using (true);

drop policy if exists "config manage" on public.app_config;
create policy "config manage" on public.app_config for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

insert into public.app_config (key, value) values
  ('maintenance', '{"on": false, "message": ""}'::jsonb),
  ('min_version', '{"value": "1.0.0"}'::jsonb),
  ('support', '{"email": "", "hours": "Mon to Fri, 9am to 6pm"}'::jsonb),
  ('features', '{"games": true, "map": true, "vault": true, "distance": true, "doodles": true, "capsules": true}'::jsonb)
on conflict (key) do nothing;

insert into public.help_articles (id, title, body, category, sort_order) values
  ('pair', 'How do I connect with my partner?',
   'Open Settings and go to Your partner. Share your 6-character code. Your partner opens Ourly, goes to the same place, taps the button to enter your code and types it in. Everything either of you added before pairing is kept and merged into one shared space.',
   'Getting started', 10),
  ('solo', 'Can I use Ourly on my own?',
   'Yes. You can note favourites, sizes, special days, gift ideas and memories about your partner without them joining. Invite them later and nothing is lost.',
   'Getting started', 20),
  ('private', 'Who can see what we add?',
   'Only the two of you. Items marked Only me, such as gift ideas, stay visible to you alone. The Ourly team can see account details and counts for support, never the contents of your notes, photos or places.',
   'Privacy', 30),
  ('vault', 'What is the vault?',
   'The vault is a locked part of Moments. Set a passcode in Settings, then mark any moment as locked. Locked moments stay hidden until the passcode is entered on that device.',
   'Privacy', 40),
  ('reminders', 'I am not getting reminders',
   'Check that notifications are allowed for Ourly in your device settings. On Android 12 and later also allow Alarms and reminders. Reminders are scheduled on each device, so open the app once on every device you use.',
   'Reminders', 50),
  ('widgets', 'How do I add a widget?',
   'On Android and iPhone, long-press the home screen, choose Widgets and pick Ourly. On Mac and Windows, use Settings, then Desktop widget, to keep a small card on top of your desktop.',
   'Widgets', 60),
  ('distance', 'How does long distance mode work?',
   'Open Long distance from the Us tab or from Settings, then tap each city to set it. Ourly shows both local times, the weather where your partner is and the distance between you. Only the city is shared, never your live location.',
   'Long distance', 70),
  ('games', 'How do games work when we are apart?',
   'Games are turn based. Make your move and your partner gets it on their device. On one phone, games switch to pass and play.',
   'Games', 80),
  ('reset', 'I forgot my password',
   'On the sign-in screen choose Forgot password, enter your email and type the 6-digit code we send you, then choose a new password.',
   'Account', 90),
  ('delete', 'How do I delete my account?',
   'Open Settings, then Account, then Delete account. This removes your account and sign-in. If your partner stays, the shared space stays with them.',
   'Account', 100)
on conflict (id) do nothing;

create or replace function public.admin_stats()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  result jsonb;
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
  select jsonb_build_object(
    'users_total',     (select count(*) from public.profiles),
    'users_active_7d', (select count(*) from public.profiles where last_seen > now() - interval '7 days'),
    'users_new_7d',    (select count(*) from public.profiles where created_at > now() - interval '7 days'),
    'users_suspended', (select count(*) from public.profiles where status = 'suspended'),
    'couples_total',   (select count(*) from public.couples),
    'couples_paired',  (select count(*) from (
                          select couple_id from public.couple_members group by couple_id having count(*) = 2) x),
    'items_total',     (select count(*) from public.items where not deleted),
    'items_new_7d',    (select count(*) from public.items where created_at > now() - interval '7 days'),
    'items_by_kind', coalesce(
      (select jsonb_object_agg(kind, n)
         from (select kind, count(*) as n from public.items where not deleted group by kind) k),
      '{}'::jsonb),
    'tickets_open',    (select count(*) from public.support_tickets where status in ('open', 'pending')),
    'tickets_total',   (select count(*) from public.support_tickets),
    'devices_total',   (select count(*) from public.devices where not revoked),
    'devices_by_platform', coalesce(
      (select jsonb_object_agg(platform, n)
         from (select platform, count(*) as n from public.devices where not revoked group by platform) d),
      '{}'::jsonb),
    'signups_daily', (
      select jsonb_agg(coalesce(c.n, 0) order by g.day)
        from generate_series(current_date - 29, current_date, interval '1 day') as g(day)
        left join (select created_at::date as d, count(*) as n from public.profiles group by 1) c
               on c.d = g.day::date),
    'items_daily', (
      select jsonb_agg(coalesce(c.n, 0) order by g.day)
        from generate_series(current_date - 29, current_date, interval '1 day') as g(day)
        left join (select created_at::date as d, count(*) as n from public.items group by 1) c
               on c.d = g.day::date)
  ) into result;
  return result;
end;
$$;

create or replace function public.admin_users(
  search text default '', f_status text default '', f_role text default '', f_paired text default '',
  f_platform text default '', f_seen text default '', since date default null, until date default null,
  sort text default 'recent', max_rows integer default 200, skip integer default 0)
returns table (
  id uuid, email text, display_name text, role text, status text, created_at timestamptz,
  last_seen timestamptz, couple_id uuid, paired boolean, partner_email text, devices bigint,
  platforms text[], items bigint, tickets bigint, total bigint
)
language sql stable security definer set search_path = '' as $$
  with base as (
    select p.id, p.email, p.display_name, p.role, p.status, p.created_at, p.last_seen,
           m.couple_id,
           (select count(*) from public.couple_members x where x.couple_id = m.couple_id) = 2 as paired,
           (select pp.email from public.couple_members x
              join public.profiles pp on pp.id = x.user_id
             where x.couple_id = m.couple_id and x.user_id <> p.id limit 1) as partner_email,
           (select count(*) from public.devices d where d.user_id = p.id and not d.revoked) as devices,
           (select coalesce(array_agg(distinct d.platform), '{}'::text[])
              from public.devices d where d.user_id = p.id and not d.revoked) as platforms,
           (select count(*) from public.items i where i.author = p.id::text and not i.deleted) as items,
           (select count(*) from public.support_tickets t where t.user_id = p.id) as tickets
      from public.profiles p
      left join public.couple_members m on m.user_id = p.id
     where public.is_admin()
  ), filtered as (
    select * from base b
     where (coalesce(search, '') = '' or b.email ilike '%' || search || '%'
            or b.display_name ilike '%' || search || '%')
       and (coalesce(f_status, '') = '' or b.status = f_status)
       and (coalesce(f_role, '') = '' or b.role = f_role)
       and (coalesce(f_paired, '') = ''
            or (f_paired = 'paired' and b.paired)
            or (f_paired = 'solo' and not b.paired))
       and (coalesce(f_platform, '') = '' or f_platform = any (b.platforms))
       and (coalesce(f_seen, '') = ''
            or (f_seen = 'today' and b.last_seen > now() - interval '1 day')
            or (f_seen = '7d' and b.last_seen > now() - interval '7 days')
            or (f_seen = '30d' and b.last_seen > now() - interval '30 days')
            or (f_seen = 'inactive' and (b.last_seen is null or b.last_seen <= now() - interval '30 days')))
       and (since is null or b.created_at::date >= since)
       and (until is null or b.created_at::date <= until)
  )
  select f.id, f.email, f.display_name, f.role, f.status, f.created_at, f.last_seen, f.couple_id,
         f.paired, f.partner_email, f.devices, f.platforms, f.items, f.tickets, count(*) over () as total
    from filtered f
   order by case when sort = 'recent' then f.last_seen end desc nulls last,
            case when sort = 'newest' then f.created_at end desc,
            case when sort = 'oldest' then f.created_at end asc,
            case when sort = 'email' then f.email end asc,
            f.created_at desc
   limit greatest(1, least(max_rows, 1000)) offset greatest(0, skip);
$$;

create or replace function public.admin_couples(
  search text default '', f_state text default '', since date default null, until date default null,
  sort text default 'newest', max_rows integer default 200, skip integer default 0)
returns table (
  id uuid, join_code text, started_on date, created_at timestamptz, members jsonb,
  member_count bigint, items bigint, last_activity timestamptz, total bigint
)
language sql stable security definer set search_path = '' as $$
  with base as (
    select c.id, c.join_code, c.started_on, c.created_at,
           (select coalesce(jsonb_agg(jsonb_build_object(
                     'user_id', m.user_id, 'email', p.email, 'display_name', p.display_name)
                     order by m.joined_at), '[]'::jsonb)
              from public.couple_members m
              join public.profiles p on p.id = m.user_id
             where m.couple_id = c.id) as members,
           (select count(*) from public.couple_members m where m.couple_id = c.id) as member_count,
           (select count(*) from public.items i where i.couple_id = c.id and not i.deleted) as items,
           (select max(i.server_updated_at) from public.items i where i.couple_id = c.id) as last_activity
      from public.couples c
     where public.is_admin()
  ), filtered as (
    select * from base b
     where (coalesce(search, '') = '' or b.members::text ilike '%' || search || '%'
            or b.join_code ilike '%' || search || '%')
       and (coalesce(f_state, '') = ''
            or (f_state = 'paired' and b.member_count = 2)
            or (f_state = 'waiting' and b.member_count < 2)
            or (f_state = 'quiet' and (b.last_activity is null or b.last_activity <= now() - interval '30 days')))
       and (since is null or b.created_at::date >= since)
       and (until is null or b.created_at::date <= until)
  )
  select f.id, f.join_code, f.started_on, f.created_at, f.members, f.member_count, f.items,
         f.last_activity, count(*) over () as total
    from filtered f
   order by case when sort = 'active' then f.last_activity end desc nulls last,
            case when sort = 'items' then f.items end desc,
            case when sort = 'oldest' then f.created_at end asc,
            f.created_at desc
   limit greatest(1, least(max_rows, 1000)) offset greatest(0, skip);
$$;

create or replace function public.admin_user_detail(target uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  result jsonb;
  c uuid;
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
  select couple_id into c from public.couple_members where user_id = target;
  select jsonb_build_object(
    'profile', (select to_jsonb(p) from public.profiles p where p.id = target),
    'devices', (select coalesce(jsonb_agg(to_jsonb(d) order by d.last_seen desc), '[]'::jsonb)
                  from public.devices d where d.user_id = target),
    'couple', (select jsonb_build_object(
                 'id', cc.id, 'started_on', cc.started_on, 'created_at', cc.created_at,
                 'members', (select coalesce(jsonb_agg(jsonb_build_object(
                               'user_id', m.user_id, 'email', p.email, 'display_name', p.display_name)), '[]'::jsonb)
                               from public.couple_members m
                               join public.profiles p on p.id = m.user_id
                              where m.couple_id = cc.id))
                 from public.couples cc where cc.id = c),
    'counts', coalesce(
      (select jsonb_object_agg(kind, n)
         from (select kind, count(*) as n from public.items
                where author = target::text and not deleted group by kind) k),
      '{}'::jsonb),
    'tickets', (select coalesce(jsonb_agg(jsonb_build_object(
                  'id', t.id, 'subject', t.subject, 'status', t.status, 'updated_at', t.updated_at)
                  order by t.updated_at desc), '[]'::jsonb)
                  from public.support_tickets t where t.user_id = target)
  ) into result;
  return result;
end;
$$;

create or replace function public.admin_delete_user(target uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare
  mail text;
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
  if target = auth.uid() then
    raise exception 'You can''t delete your own account here';
  end if;
  select email into mail from public.profiles where id = target;
  perform public.audit('user.delete', coalesce(mail, target::text));
  delete from auth.users where id = target;
  delete from public.couples c
   where not exists (select 1 from public.couple_members m where m.couple_id = c.id);
end;
$$;

create or replace function public.admin_delete_couple(target uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then
    raise exception 'Admins only' using errcode = '42501';
  end if;
  perform public.audit('couple.delete', target::text);
  delete from public.couples where id = target;
end;
$$;

create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'Sign in first' using errcode = '42501';
  end if;
  delete from auth.users where id = auth.uid();
  delete from public.couples c
   where not exists (select 1 from public.couple_members m where m.couple_id = c.id);
end;
$$;

revoke execute on function public.audit(text, text, jsonb) from public, anon;
revoke execute on function public.admin_stats() from public, anon;
revoke execute on function public.admin_users(text, text, text, text, text, text, date, date, text, integer, integer) from public, anon;
revoke execute on function public.admin_couples(text, text, date, date, text, integer, integer) from public, anon;
revoke execute on function public.admin_user_detail(uuid) from public, anon;
revoke execute on function public.admin_delete_user(uuid) from public, anon;
revoke execute on function public.admin_delete_couple(uuid) from public, anon;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.audit(text, text, jsonb) to authenticated;
grant execute on function public.admin_stats() to authenticated;
grant execute on function public.admin_users(text, text, text, text, text, text, date, date, text, integer, integer) to authenticated;
grant execute on function public.admin_couples(text, text, date, date, text, integer, integer) to authenticated;
grant execute on function public.admin_user_detail(uuid) to authenticated;
grant execute on function public.admin_delete_user(uuid) to authenticated;
grant execute on function public.admin_delete_couple(uuid) to authenticated;
grant execute on function public.delete_my_account() to authenticated;

insert into storage.buckets (id, name, public, file_size_limit)
values ('media', 'media', false, 10485760),
       ('support', 'support', false, 10485760)
on conflict (id) do nothing;

create or replace function public.can_use_couple_folder(folder text)
returns boolean language plpgsql stable security definer set search_path = '' as $$
begin
  if folder is null or folder !~ '^[0-9a-fA-F-]{36}$' then
    return false;
  end if;
  return public.is_active() and public.is_couple_member(folder::uuid);
end;
$$;

grant execute on function public.can_use_couple_folder(text) to authenticated;

drop policy if exists "media couple" on storage.objects;
create policy "media couple" on storage.objects for all to authenticated
  using (bucket_id = 'media' and public.can_use_couple_folder((storage.foldername(name))[1]))
  with check (bucket_id = 'media' and public.can_use_couple_folder((storage.foldername(name))[1]));

drop policy if exists "support read" on storage.objects;
create policy "support read" on storage.objects for select to authenticated
  using (bucket_id = 'support'
         and ((storage.foldername(name))[1] = (select auth.uid())::text or public.is_admin()));

drop policy if exists "support write" on storage.objects;
create policy "support write" on storage.objects for insert to authenticated
  with check (bucket_id = 'support' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "support modify" on storage.objects;
create policy "support modify" on storage.objects for update to authenticated
  using (bucket_id = 'support' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "support delete" on storage.objects;
create policy "support delete" on storage.objects for delete to authenticated
  using (bucket_id = 'support' and (storage.foldername(name))[1] = (select auth.uid())::text);

do $$
declare
  t text;
begin
  foreach t in array array['items', 'couples', 'couple_members', 'devices', 'support_tickets',
                           'support_messages', 'announcements', 'content', 'app_config'] loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', t);
    exception when duplicate_object then null;
    end;
  end loop;
end;
$$;
