-- Intellect Archive / 智慧課堂筆記
-- 可重複執行（已存在的 table / policy 會略過或重建）

-- Profiles（對應 auth.users）
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text,
  display_name text,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own"
  on public.profiles for select
  using (auth.uid() = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles for update
  using (auth.uid() = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert
  with check (auth.uid() = id);

-- 新使用者自動建立 profile
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, display_name)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1))
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 課程目錄（含章節中繼資料 JSON）
create table if not exists public.courses (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null default '',
  description text not null default '',
  semester text not null default '',
  language text not null default 'zhTW',
  terminology jsonb not null default '[]'::jsonb,
  chapters jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now()
);

create index if not exists courses_user_id_idx on public.courses (user_id);

alter table public.courses enable row level security;

drop policy if exists "courses_select_own" on public.courses;
create policy "courses_select_own"
  on public.courses for select
  using (auth.uid() = user_id);

drop policy if exists "courses_insert_own" on public.courses;
create policy "courses_insert_own"
  on public.courses for insert
  with check (auth.uid() = user_id);

drop policy if exists "courses_update_own" on public.courses;
create policy "courses_update_own"
  on public.courses for update
  using (auth.uid() = user_id);

drop policy if exists "courses_delete_own" on public.courses;
create policy "courses_delete_own"
  on public.courses for delete
  using (auth.uid() = user_id);

-- 章節完整內容（segments / blocks / summary）
create table if not exists public.chapter_contents (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  course_id text,
  course_name text not null default '',
  content jsonb not null default '{}'::jsonb,
  last_updated timestamptz not null default now()
);

create index if not exists chapter_contents_user_id_idx on public.chapter_contents (user_id);
create index if not exists chapter_contents_course_id_idx on public.chapter_contents (course_id);

alter table public.chapter_contents enable row level security;

drop policy if exists "chapter_contents_select_own" on public.chapter_contents;
create policy "chapter_contents_select_own"
  on public.chapter_contents for select
  using (auth.uid() = user_id);

drop policy if exists "chapter_contents_insert_own" on public.chapter_contents;
create policy "chapter_contents_insert_own"
  on public.chapter_contents for insert
  with check (auth.uid() = user_id);

drop policy if exists "chapter_contents_update_own" on public.chapter_contents;
create policy "chapter_contents_update_own"
  on public.chapter_contents for update
  using (auth.uid() = user_id);

drop policy if exists "chapter_contents_delete_own" on public.chapter_contents;
create policy "chapter_contents_delete_own"
  on public.chapter_contents for delete
  using (auth.uid() = user_id);

-- Storage bucket（private）
insert into storage.buckets (id, name, public)
values ('chapter-images', 'chapter-images', false)
on conflict (id) do nothing;

-- 僅本人可讀寫自己資料夾：{user_id}/...
drop policy if exists "chapter_images_select_own" on storage.objects;
create policy "chapter_images_select_own"
  on storage.objects for select
  using (
    bucket_id = 'chapter-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "chapter_images_insert_own" on storage.objects;
create policy "chapter_images_insert_own"
  on storage.objects for insert
  with check (
    bucket_id = 'chapter-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "chapter_images_update_own" on storage.objects;
create policy "chapter_images_update_own"
  on storage.objects for update
  using (
    bucket_id = 'chapter-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

drop policy if exists "chapter_images_delete_own" on storage.objects;
create policy "chapter_images_delete_own"
  on storage.objects for delete
  using (
    bucket_id = 'chapter-images'
    and auth.uid()::text = (storage.foldername(name))[1]
  );
