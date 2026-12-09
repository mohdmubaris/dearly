create extension if not exists pg_net;

create table if not exists public.push_tokens (
  user_id     uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  couple_id   uuid        references public.couples (id) on delete set null,
  token       text        not null check (char_length(token) between 8 and 4096),
  platform    text        not null check (platform in ('ios', 'android')),
  updated_at  timestamptz not null default now(),
  created_at  timestamptz not null default now(),
  primary key (user_id, token)
);

create index if not exists push_tokens_token_idx on public.push_tokens (token);

alter table public.push_tokens enable row level security;

drop policy if exists "own push tokens" on public.push_tokens;
create policy "own push tokens" on public.push_tokens for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create or replace function public.push_token_claim()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  delete from public.push_tokens where token = new.token and user_id <> new.user_id;
  return new;
end;
$$;

drop trigger if exists push_tokens_claim on public.push_tokens;
create trigger push_tokens_claim before insert or update on public.push_tokens
  for each row execute function public.push_token_claim();

create or replace function public.push_on_item()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  wanted   boolean := false;
  stamp    timestamptz;
  push_url text;
  secret   text;
  payload  jsonb;
begin
  if new.deleted or new.private_to is not null then
    return new;
  end if;

  if tg_op = 'INSERT' then
    stamp := new.created_at;
    wanted := case new.kind
      when 'message' then coalesce(new.data ->> 'type', 'text') <> 'touch'
                          and coalesce(new.data ->> 'via', '') <> 'touch'
      when 'ping'    then true
      when 'touch'   then true
      when 'note'    then coalesce(new.data -> 'pinned', 'false'::jsonb) = 'true'::jsonb
      when 'answer'  then true
      when 'mood'    then true
      when 'listen'  then coalesce(new.data ->> 'status', '') = 'requested'
      when 'care'    then coalesce(new.data ->> 'status', '') = 'open'
      else false
    end;
  else
    stamp := new.updated_at;
    wanted := (new.kind = 'note'
               and coalesce(new.data -> 'pinned', 'false'::jsonb) = 'true'::jsonb
               and coalesce(old.data -> 'pinned', 'false'::jsonb) <> 'true'::jsonb)
           or (new.kind = 'listen'
               and coalesce(new.data ->> 'status', '') = 'requested'
               and coalesce(old.data ->> 'status', '') <> 'requested');
  end if;

  if not wanted or stamp < now() - interval '15 minutes' then
    return new;
  end if;

  select decrypted_secret into push_url from vault.decrypted_secrets where name = 'push_url' limit 1;
  select decrypted_secret into secret from vault.decrypted_secrets where name = 'push_secret' limit 1;
  if coalesce(push_url, '') = '' or coalesce(secret, '') = '' then
    return new;
  end if;

  payload := jsonb_build_object(
    'type', tg_op,
    'record', jsonb_build_object(
      'couple_id', new.couple_id,
      'id', new.id,
      'kind', new.kind,
      'author', new.author,
      'private_to', new.private_to,
      'deleted', new.deleted,
      'created_at', new.created_at,
      'updated_at', new.updated_at,
      'data', jsonb_strip_nulls(jsonb_build_object(
        'text', left(new.data ->> 'text', 400),
        'type', new.data ->> 'type',
        'via', new.data ->> 'via',
        'ping', new.data ->> 'ping',
        'pattern', new.data ->> 'pattern',
        'urgent', new.data -> 'urgent',
        'reply', new.data ->> 'reply',
        'mood', new.data ->> 'mood',
        'status', new.data ->> 'status',
        'pinned', new.data -> 'pinned',
        'openOn', new.data ->> 'openOn',
        'day', new.data ->> 'day'
      ))
    )
  );

  perform net.http_post(
    url := push_url,
    body := payload,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', secret),
    timeout_milliseconds := 5000
  );
  return new;
exception when others then
  return new;
end;
$$;

drop trigger if exists items_push on public.items;
create trigger items_push after insert or update on public.items
  for each row execute function public.push_on_item();
