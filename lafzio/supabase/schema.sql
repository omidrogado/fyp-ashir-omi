-- Lafzio Supabase Schema (30% Scope: Auth Profiles, 1-to-1 Chat, WebRTC Call Signaling, Help)
-- Run this in Supabase Dashboard -> SQL Editor.

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  username text not null unique,
  phone text not null unique,
  role text not null check (role in ('deaf', 'hearing')),
  avatar_url text,
  fcm_token text,
  created_at timestamptz not null default now()
);

create table if not exists public.chats (
  id text primary key,
  user1_id uuid not null references public.profiles(id) on delete cascade,
  user2_id uuid not null references public.profiles(id) on delete cascade,
  last_message text not null default '',
  updated_at timestamptz not null default now()
);

create table if not exists public.messages (
  id text primary key,
  chat_id text not null references public.chats(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  text text not null,
  media_type text not null default 'text' check (media_type in ('text', 'image', 'video', 'document')),
  media_url text,
  media_name text,
  status text not null default 'sent' check (status in ('sent', 'delivered', 'read')),
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.calls (
  id text primary key,
  caller_id uuid not null references public.profiles(id) on delete cascade,
  caller_name text not null default '',
  callee_id uuid not null references public.profiles(id) on delete cascade,
  callee_name text not null default '',
  status text not null default 'calling' check (status in ('calling', 'ringing', 'accepted', 'declined', 'ended')),
  created_at timestamptz not null default now()
);

create table if not exists public.call_signals (
  id bigserial primary key,
  call_id text not null references public.calls(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('offer', 'answer', 'ice')),
  payload jsonb not null,
  created_at timestamptz not null default now()
);

create table if not exists public.help_requests (
  id bigserial primary key,
  user_id uuid references public.profiles(id) on delete set null,
  message text not null,
  created_at timestamptz not null default now()
);

-- Enable Row Level Security
alter table public.profiles enable row level security;
alter table public.chats enable row level security;
alter table public.messages enable row level security;
alter table public.calls enable row level security;
alter table public.call_signals enable row level security;
alter table public.help_requests enable row level security;

-- Profiles: authenticated users can search peers and edit their own profile
create policy "Profiles readable by authenticated users"
  on public.profiles for select to authenticated using (true);
create policy "Users manage own profile"
  on public.profiles for all to authenticated using (auth.uid() = id) with check (auth.uid() = id);

-- Chats: participants only
create policy "Chats participant access"
  on public.chats for all to authenticated
  using (auth.uid() = user1_id or auth.uid() = user2_id)
  with check (auth.uid() = user1_id or auth.uid() = user2_id);

-- Messages: participants can read & update status; only sender can insert
create policy "Messages participant select"
  on public.messages for select to authenticated
  using (
    exists (
      select 1 from public.chats c
      where c.id = chat_id and (c.user1_id = auth.uid() or c.user2_id = auth.uid())
    )
  );
create policy "Messages sender insert"
  on public.messages for insert to authenticated
  with check (
    sender_id = auth.uid() and exists (
      select 1 from public.chats c
      where c.id = chat_id and (c.user1_id = auth.uid() or c.user2_id = auth.uid())
    )
  );
create policy "Messages participant update"
  on public.messages for update to authenticated
  using (
    exists (
      select 1 from public.chats c
      where c.id = chat_id and (c.user1_id = auth.uid() or c.user2_id = auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.chats c
      where c.id = chat_id and (c.user1_id = auth.uid() or c.user2_id = auth.uid())
    )
  );

-- Calls & signals: caller or callee only
create policy "Calls participant access"
  on public.calls for all to authenticated
  using (auth.uid() = caller_id or auth.uid() = callee_id)
  with check (auth.uid() = caller_id or auth.uid() = callee_id);

create policy "Call signals participant access"
  on public.call_signals for all to authenticated
  using (
    exists (
      select 1 from public.calls c
      where c.id = call_id and (c.caller_id = auth.uid() or c.callee_id = auth.uid())
    )
  )
  with check (sender_id = auth.uid());

-- Help requests: users can insert their own
create policy "Users insert own help requests"
  on public.help_requests for insert to authenticated
  with check (auth.uid() = user_id);

-- Realtime publications
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.calls;
alter publication supabase_realtime add table public.call_signals;

-- Media attachments migration & storage bucket (`chat-media`)
alter table public.messages add column if not exists media_type text not null default 'text';
alter table public.messages add column if not exists media_url text;
alter table public.messages add column if not exists media_name text;

insert into storage.buckets (id, name, public)
values ('chat-media', 'chat-media', true)
on conflict (id) do nothing;

drop policy if exists "Authenticated upload chat-media" on storage.objects;
create policy "Authenticated upload chat-media"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-media');

drop policy if exists "Public read chat-media" on storage.objects;
create policy "Public read chat-media"
  on storage.objects for select to public
  using (bucket_id = 'chat-media');
