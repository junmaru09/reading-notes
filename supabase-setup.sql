-- 読書ノート: PCとスマホの同期に使うテーブルと写真置き場を作る。
-- Supabaseの「SQL Editor」に全部貼り付けて「Run」を押す。何度実行しても壊れない。

-- ノート(1冊ごとに1行)。自分の行しか読み書きできない。
create table if not exists public.books (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  id text not null,
  data jsonb not null default '{}'::jsonb,
  deleted boolean not null default false,
  updated_at timestamptz,
  server_at timestamptz not null default now(),
  primary key (user_id, id)
);
alter table public.books enable row level security;
drop policy if exists "own rows" on public.books;
create policy "own rows" on public.books for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on public.books to authenticated;

-- 変更のたびにサーバーの時刻を記録する(差分だけを取りに行くため)。
create or replace function public.books_touch() returns trigger
  language plpgsql set search_path = '' as $$
begin new.server_at = now(); return new; end $$;
drop trigger if exists books_touch on public.books;
create trigger books_touch before insert or update on public.books
  for each row execute function public.books_touch();
create index if not exists books_user_server_at on public.books (user_id, server_at);

-- 写真の置き場(非公開)。自分のフォルダしか読み書きできない。
insert into storage.buckets (id, name, public) values ('photos', 'photos', false)
  on conflict (id) do nothing;
drop policy if exists "own photos read" on storage.objects;
drop policy if exists "own photos add" on storage.objects;
drop policy if exists "own photos change" on storage.objects;
drop policy if exists "own photos delete" on storage.objects;
create policy "own photos read" on storage.objects for select to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own photos add" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own photos change" on storage.objects for update to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "own photos delete" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = auth.uid()::text);
