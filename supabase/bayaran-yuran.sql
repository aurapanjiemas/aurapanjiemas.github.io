-- Bayaran yuran melalui DuitNow QR dan muat naik resit. Jalankan selepas borang-keahlian.sql. Selamat dijalankan semula.
-- QR disimpan dalam ape.tetapan.qr, bukan dalam repo awam ini. Bentuk: {"nama", "bank", "sisi", "bit"},
-- dengan "bit" ialah grid modul QR (baris demi baris, 1 = gelap) dalam base64.
-- QR hanya dipulangkan kepada pemohon yang ada kod akses, selepas bendahari membuka kutipan yuran.
-- Akses bendahari boleh diberi tarikh tamat (ape.bendahari.hingga); hanya semakan akses dalam ape.proses diubah.

begin;

alter table ape.tetapan add column if not exists qr jsonb;
alter table ape.tunai add column if not exists kaedah text not null default 'Tunai' check (kaedah in ('Tunai', 'DuitNow QR'));

-- Tarikh akhir akses bendahari. Kosong = tiada tarikh tamat.
alter table ape.bendahari add column if not exists hingga date;
do $do$
declare
  kod text := pg_get_functiondef('ape.proses(text,jsonb)'::regprocedure);
  lama text := 'from ape.bendahari where uid=u)';
  baru text := 'from ape.bendahari where uid=u and (hingga is null or hingga>=d))';
begin
  if position(baru in kod) = 0 then
    if position(lama in kod) = 0 then raise exception 'Semakan akses dalam ape.proses tidak dijumpai'; end if;
    execute replace(kod, lama, baru);
  end if;
end $do$;
create or replace function ape.ialah_bendahari() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from ape.bendahari where uid = auth.uid()
                 and (hingga is null or hingga >= (now() at time zone 'Asia/Kuala_Lumpur')::date))
$$;

create table if not exists ape.resit (
  fail uuid primary key default gen_random_uuid(),  -- nama fail dalam bucket ape-dokumen
  ahli integer not null references ape.ahli(id) on delete cascade,
  dihantar timestamptz not null default now()
);
create index if not exists resit_ahli on ape.resit (ahli);
alter table ape.resit enable row level security;
revoke all on ape.resit from public, anon, authenticated;

-- Arahan bayaran untuk pemohon: baki sehingga tahun ini dan QR. ape.proses('semak') menolak kod akses yang salah.
create or replace function ape.bayaran(b jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  s jsonb := ape.proses('semak', b);
  m jsonb := s->'m';
  mula int := (m->>'mula')::int;
  akhir int := greatest(mula, (s->>'year')::int);
  kadar jsonb := s->'rates'->(m->>'kategori');
  ahli_id int := (m->>'id')::int;
  baki int;
begin
  baki := case when exists (select 1 from ape.tunai t where t.ahli = ahli_id and t.tahun = mula and t.jenis = 'Pendaftaran')
               then 0 else (kadar->>0)::int end
        + (kadar->>1)::int * (akhir - mula + 1 - (select count(*)::int from ape.tunai t
            where t.ahli = ahli_id and t.jenis = 'Tahunan' and t.tahun between mula and akhir));
  return jsonb_build_object('id', ahli_id, 'open', s->'open', 'baki', baki,
    'qr', case when (s->>'open')::boolean and baki > 0 then (select t.qr from ape.tetapan t) end,
    'resit', (select count(*) from ape.resit r join storage.objects o on o.bucket_id = 'ape-dokumen' and o.name = r.fail::text
              where r.ahli = ahli_id));
end $$;

-- Daftar satu resit. Fail dimuat naik dalam masa 1 jam menggunakan uuid yang dipulangkan.
create or replace function ape.hantar_resit(b jsonb) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  s jsonb := ape.proses('semak', b);
  ahli_id int := (s->'m'->>'id')::int;
  baharu uuid;
begin
  if not (s->>'open')::boolean then
    raise exception 'Kutipan yuran belum dibuka.';
  end if;
  perform 1 from ape.ahli a where a.id = ahli_id for update;
  if (select count(*) from ape.resit r where r.ahli = ahli_id and r.dihantar > now() - interval '1 day') >= 5 then
    raise exception 'Had 5 resit sehari telah dicapai. Hubungi bendahari.';
  end if;
  insert into ape.resit (ahli) values (ahli_id) returning fail into baharu;
  return jsonb_build_object('fail', baharu);
end $$;

-- Senarai resit untuk bendahari. "baharu" = tiada bayaran direkodkan selepas resit dihantar.
create or replace function ape.senarai_resit() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not ape.ialah_bendahari() then
    raise exception 'Akses bendahari diperlukan.';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('ahli', r.ahli, 'fail', r.fail,
            'tarikh', to_char(r.dihantar at time zone 'Asia/Kuala_Lumpur', 'YYYY-MM-DD HH24:MI'),
            'baharu', not exists (select 1 from ape.tunai t where t.ahli = r.ahli and t.masa > r.dihantar)) order by r.dihantar), '[]')
          from ape.resit r join storage.objects o on o.bucket_id = 'ape-dokumen' and o.name = r.fail::text);
end $$;

-- Sahkan bayaran. ape.proses menyemak akses bendahari dan mencipta nombor ahli; di sini hanya kaedah bayaran direkodkan.
create or replace function ape.sah_bayaran(b jsonb) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
begin
  if coalesce(b->>'kaedah', '') not in ('Tunai', 'DuitNow QR') then
    raise exception 'Pilih kaedah bayaran.';
  end if;
  perform ape.proses('bayar', b);
  update ape.tunai t set kaedah = b->>'kaedah'
   where t.ahli = (b->>'id')::int and t.tahun = (b->>'tahun')::int and b->>'jenis' in (t.jenis, 'Kedua-dua');
  return ape.proses('login', '{}');
end $$;

create or replace function ape.boleh_muat_naik(nama text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from ape.permohonan p
                 where p.dokumen::text = nama and p.dihantar > now() - interval '1 hour')
      or exists (select 1 from ape.resit r
                 where r.fail::text = nama and r.dihantar > now() - interval '1 hour')
$$;

create or replace function public.ape_bayaran(b jsonb) returns jsonb
language sql stable set search_path = '' as $$select ape.bayaran(b)$$;
create or replace function public.ape_hantar_resit(b jsonb) returns jsonb
language sql set search_path = '' as $$select ape.hantar_resit(b)$$;
create or replace function public.ape_senarai_resit(b jsonb) returns jsonb
language sql stable set search_path = '' as $$select ape.senarai_resit()$$;
create or replace function public.ape_sah_bayaran(b jsonb) returns jsonb
language sql set search_path = '' as $$select ape.sah_bayaran(b)$$;

revoke all on function ape.bayaran(jsonb), ape.hantar_resit(jsonb), ape.senarai_resit(), ape.sah_bayaran(jsonb),
  public.ape_bayaran(jsonb), public.ape_hantar_resit(jsonb), public.ape_senarai_resit(jsonb), public.ape_sah_bayaran(jsonb)
  from public, anon, authenticated;
grant execute on function ape.bayaran(jsonb), ape.hantar_resit(jsonb),
  public.ape_bayaran(jsonb), public.ape_hantar_resit(jsonb) to anon, authenticated;
grant execute on function ape.senarai_resit(), ape.sah_bayaran(jsonb),
  public.ape_senarai_resit(jsonb), public.ape_sah_bayaran(jsonb) to authenticated;

notify pgrst, 'reload schema';
commit;
