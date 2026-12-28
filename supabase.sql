create table if not exists public.backups (
  user_id uuid primary key default auth.uid() references auth.users on delete cascade,
  data jsonb not null
);

alter table public.backups enable row level security;

drop policy if exists "eigene Daten" on public.backups;

create policy "eigene Daten"
on public.backups
for all
to authenticated
using (auth.uid() = user_id)
with check (auth.uid() = user_id);

grant select, insert, update, delete on public.backups to authenticated;
