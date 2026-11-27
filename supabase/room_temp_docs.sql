-- Hourly Room Temperature Monitoring: per-document storage (1+ year retention)
-- Run once in Supabase Dashboard -> SQL Editor (project svquyjpguhrmhzbgynsw).

create table if not exists public.room_temp_docs (
  kind       text        not null,   -- 'record' | 'counter' | 'sheetSig' | 'counterSig' | 'weekly'
  key        text        not null,   -- record id, or date/shift/week key
  data       jsonb       not null,
  deleted    boolean     not null default false,
  updated_at timestamptz not null default clock_timestamp(),
  primary key (kind, key)
);
create index if not exists room_temp_docs_updated_idx on public.room_temp_docs (updated_at);

-- Server-side timestamp (unique per row) used for incremental sync
create or replace function public.room_temp_touch() returns trigger
language plpgsql as $$ begin new.updated_at := clock_timestamp(); return new; end $$;
drop trigger if exists room_temp_touch on public.room_temp_docs;
create trigger room_temp_touch before insert or update on public.room_temp_docs
for each row execute function public.room_temp_touch();

-- Same access level as the existing party_sync table (anon read/write). No DELETE policy: audit trail is kept.
grant all on public.room_temp_docs to anon, authenticated, service_role;
alter table public.room_temp_docs enable row level security;
drop policy if exists "room_temp anon read"   on public.room_temp_docs;
drop policy if exists "room_temp anon insert" on public.room_temp_docs;
drop policy if exists "room_temp anon update" on public.room_temp_docs;
create policy "room_temp anon read"   on public.room_temp_docs for select to anon using (true);
create policy "room_temp anon insert" on public.room_temp_docs for insert to anon with check (true);
create policy "room_temp anon update" on public.room_temp_docs for update to anon using (true) with check (true);

-- Realtime updates
alter publication supabase_realtime add table public.room_temp_docs;
