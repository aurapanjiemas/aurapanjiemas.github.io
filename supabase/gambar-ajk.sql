-- Storan peribadi untuk gambar AJK penaja (borang-ajk.html).
-- Orang awam hanya boleh menambah fail, tidak boleh melihat, menukar atau memadam. Selamat dijalankan semula.

begin;

-- Hanya gambar JPEG, maksimum 2 MB. Borang mengecilkan gambar sebelum menghantar.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('ape-ajk-gambar', 'ape-ajk-gambar', false, 2097152, array['image/jpeg'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Nama fail: nama-ajk-<uuid>.jpg. Had 100 fail supaya storan tidak boleh dipenuhkan melalui borang awam.
create or replace function ape.boleh_muat_naik_ajk(nama text) returns boolean
language sql volatile security definer set search_path = '' as $$
  select nama ~ '^[a-z0-9-]{1,60}-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}[.]jpg$'
    and (select count(*) from storage.objects o where o.bucket_id = 'ape-ajk-gambar') < 100
$$;
revoke all on function ape.boleh_muat_naik_ajk(text) from public, anon, authenticated;
grant execute on function ape.boleh_muat_naik_ajk(text) to anon, authenticated;

drop policy if exists "ape ajk muat naik gambar" on storage.objects;
create policy "ape ajk muat naik gambar" on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'ape-ajk-gambar' and ape.boleh_muat_naik_ajk(name));

commit;
