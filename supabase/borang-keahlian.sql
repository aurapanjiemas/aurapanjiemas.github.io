-- Borang permohonan keahlian APE (Ahli Individu dan Ahli Remaja)
-- Jalankan sekali dalam Supabase > SQL Editor sebelum index.html baharu diterbitkan. Selamat dijalankan semula.
-- Pendaftaran, nombor rujukan, kod akses dan yuran masih diurus oleh ape.proses sedia ada, yang tidak diubah.

begin;

create table if not exists ape.permohonan (
  ahli integer primary key references ape.ahli(id) on delete cascade,
  kategori text not null check (kategori in ('Individu', 'Remaja')),
  ic text not null unique check (ic ~ '^[0-9]{12}$'),
  lahir date not null,
  emel text not null,
  alamat text not null,
  tanggungan boolean,                         -- Individu sahaja
  penjaga text,                               -- Remaja sahaja
  sekolah text,                               -- Remaja sahaja
  dokumen uuid not null unique default gen_random_uuid(),  -- nama fail salinan IC dalam bucket ape-dokumen
  dihantar timestamptz not null default now(),
  check (kategori <> 'Individu' or tanggungan is not null),
  check (kategori <> 'Remaja' or (penjaga is not null and sekolah is not null))
);

-- Tiada polisi: jadual hanya boleh dicapai melalui fungsi di bawah.
alter table ape.permohonan enable row level security;
revoke all on ape.permohonan from public, anon, authenticated;

-- Hantar permohonan (awam)
create or replace function ape.mohon(b jsonb) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  hari date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
  jenis text := b->>'kategori';
  no_ic text := regexp_replace(coalesce(b->>'ic', ''), '[^0-9]', '', 'g');
  emel text := lower(trim(coalesce(b->>'emel', '')));
  tarikh date;
  hasil jsonb;
  fail uuid;
begin
  if jenis is null or jenis not in ('Individu', 'Remaja') then
    raise exception 'Pilih kategori keahlian.';
  end if;
  if length(no_ic) <> 12 then
    raise exception 'No. kad pengenalan mesti 12 angka.';
  end if;
  begin
    tarikh := (b->>'lahir')::date;
  exception when others then
    raise exception 'Semak tarikh lahir.';
  end;
  if tarikh is null or tarikh > hari or tarikh < date '1900-01-01' then
    raise exception 'Semak tarikh lahir.';
  end if;
  if jenis = 'Remaja' and tarikh <= hari - interval '18 years' then
    raise exception 'Ahli Remaja mesti berumur bawah 18 tahun. Sila guna borang Ahli Individu.';
  end if;
  if jenis = 'Individu' and tarikh > hari - interval '18 years' then
    raise exception 'Ahli Individu mesti berumur 18 tahun ke atas. Sila guna borang Ahli Remaja.';
  end if;
  if length(emel) > 120 or emel !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' then
    raise exception 'Semak alamat e-mel.';
  end if;
  if emel ~ '@(.+[.])?moe(-dl)?[.](edu|gov)[.]my$' then
    raise exception 'Sila guna e-mel selain daripada e-mel MOE.';
  end if;
  if length(trim(coalesce(b->>'alamat', ''))) not between 5 and 300 then
    raise exception 'Semak alamat rumah.';
  end if;
  if jenis = 'Individu' and coalesce(b->>'tanggungan', '') not in ('Ya', 'Tidak') then
    raise exception 'Nyatakan sama ada anda mempunyai tanggungan di bawah 18 tahun.';
  end if;
  if jenis = 'Remaja' and (length(trim(coalesce(b->>'penjaga', ''))) not between 3 and 120
                        or length(trim(coalesce(b->>'sekolah', ''))) not between 2 and 120) then
    raise exception 'Semak nama penjaga dan nama sekolah.';
  end if;
  if coalesce(b->>'benar', '') <> 'on' or coalesce(b->>'patuh', '') <> 'on' or coalesce(b->>'izin', '') <> 'on' then
    raise exception 'Sila tandakan semua pengakuan ahli.';
  end if;
  if exists (select 1 from ape.permohonan p where p.ic = no_ic) then
    raise exception 'Permohonan tidak dapat diterima. Hubungi urus setia jika pernah mendaftar.';
  end if;

  begin
    hasil := ape.proses('daftar', jsonb_build_object('kategori', jenis, 'mula', b->>'mula', 'nama', trim(b->>'nama'),
      'tel', b->>'tel', 'negeri', b->>'negeri', 'izin', 'on'));
  exception when others then
    raise exception 'Permohonan gagal. Semak nama, telefon dan negeri atau hubungi urus setia jika pernah mendaftar.';
  end;
  insert into ape.permohonan (ahli, kategori, ic, lahir, emel, alamat, tanggungan, penjaga, sekolah)
  values ((hasil->>'id')::integer, jenis, no_ic, tarikh, emel, trim(b->>'alamat'),
          case when jenis = 'Individu' then b->>'tanggungan' = 'Ya' end,
          case when jenis = 'Remaja' then trim(b->>'penjaga') end,
          case when jenis = 'Remaja' then trim(b->>'sekolah') end)
  returning dokumen into fail;

  return hasil || jsonb_build_object('dokumen', fail);
end $$;

create or replace function ape.ialah_bendahari() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from ape.bendahari where uid = auth.uid())
$$;

-- Lihat butiran borang (bendahari sahaja)
create or replace function ape.butiran(b jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not ape.ialah_bendahari() then
    raise exception 'Akses bendahari diperlukan.';
  end if;
  return (select to_jsonb(p) || jsonb_build_object('ada_fail', exists (
            select 1 from storage.objects o where o.bucket_id = 'ape-dokumen' and o.name = p.dokumen::text))
          from ape.permohonan p where p.ahli = (b->>'id')::integer);
end $$;

-- Satu fail bagi setiap permohonan, dalam masa 1 jam selepas dihantar.
create or replace function ape.boleh_muat_naik(nama text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from ape.permohonan p
                 where p.dokumen::text = nama and p.dihantar > now() - interval '1 hour')
$$;

-- Pintu masuk API, sama corak seperti ape_portal.
create or replace function public.ape_mohon(b jsonb) returns jsonb
language sql set search_path = '' as $$select ape.mohon(b)$$;
create or replace function public.ape_butiran(b jsonb) returns jsonb
language sql stable set search_path = '' as $$select ape.butiran(b)$$;

revoke all on function ape.mohon(jsonb), ape.butiran(jsonb), ape.ialah_bendahari(), ape.boleh_muat_naik(text),
  public.ape_mohon(jsonb), public.ape_butiran(jsonb) from public, anon, authenticated;
grant execute on function ape.mohon(jsonb), public.ape_mohon(jsonb), ape.boleh_muat_naik(text) to anon, authenticated;
grant execute on function ape.butiran(jsonb), public.ape_butiran(jsonb), ape.ialah_bendahari() to authenticated;

-- Bucket peribadi untuk salinan IC atau surat beranak: maksimum 10 MB, gambar atau PDF.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('ape-dokumen', 'ape-dokumen', false, 10485760, array['image/jpeg', 'image/png', 'image/webp', 'application/pdf'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "ape pemohon muat naik" on storage.objects;
create policy "ape pemohon muat naik" on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'ape-dokumen' and ape.boleh_muat_naik(name));

drop policy if exists "ape bendahari baca" on storage.objects;
create policy "ape bendahari baca" on storage.objects for select to authenticated
  using (bucket_id = 'ape-dokumen' and ape.ialah_bendahari());

notify pgrst, 'reload schema';
commit;
