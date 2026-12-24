-- Pengecualian yuran (baucar VIP), contohnya untuk MT. Jalankan selepas bayaran-yuran.sql. Selamat dijalankan semula.
-- Item yang dikecualikan direkodkan dalam ape.tunai sebagai RM0, jadi baki dan nombor ahli dikira seperti biasa
-- dan jumlah kutipan tidak terjejas. Nilai sebenar yang dikecualikan disimpan dalam ape.baucar.

begin;

create table if not exists ape.baucar (
  id integer generated always as identity primary key,
  ahli integer not null references ape.ahli(id),
  tahun integer not null,
  nilai integer not null check (nilai > 0),
  sebab text not null check (length(sebab) between 3 and 200),
  pelulus text not null check (length(pelulus) between 2 and 120),
  tarikh date not null,                       -- tarikh kelulusan
  petugas uuid not null,
  masa timestamptz not null default now(),
  unique (ahli, tahun)
);
alter table ape.baucar enable row level security;
revoke all on ape.baucar from public, anon, authenticated;

-- Nombor baucar yang ditempah awal untuk orang tertentu (baucar bercetak). Nama diisi terus di Supabase, bukan dalam repo ini.
-- Selepas mengisi: alter table ape.baucar alter column id restart with <nombor terakhir + 1>;
create table if not exists ape.baucar_tempah (
  nombor integer primary key check (nombor > 0),
  tahun integer not null,
  nama text not null,
  jawatan text not null
);
alter table ape.baucar_tempah enable row level security;
revoke all on ape.baucar_tempah from public, anon, authenticated;

-- Kunci padanan nama: abaikan huruf besar, tanda baca, bin/binti dan ejaan Mohamad/Muhammad/Mohd.
create or replace function ape.kunci_nama(t text) returns text
language sql immutable set search_path = '' as $$
  select coalesce(string_agg(case when w in ('mohamad', 'mohammad', 'mohamed', 'muhamad', 'muhammad', 'muhd', 'md', 'mohd') then 'mohd' else w end, '' order by i), '')
  from regexp_split_to_table(lower(t), '[^a-z]+') with ordinality x(w, i) where w not in ('', 'b', 'bin', 'binti', 'bt', 'bte')
$$;
revoke all on function ape.kunci_nama(text) from public, anon, authenticated;

alter table ape.tunai add column if not exists baucar integer references ape.baucar(id);
alter table ape.tunai drop constraint if exists tunai_kaedah_check;
alter table ape.tunai drop constraint if exists tunai_rm_check;
alter table ape.tunai add constraint tunai_kaedah_check check (kaedah in ('Tunai', 'DuitNow QR', 'Dikecualikan'));
alter table ape.tunai add constraint tunai_rm_check check (
  case when kaedah = 'Dikecualikan' then rm = 0 and baucar is not null else rm > 0 and baucar is null end);

-- Kecualikan semua yuran yang belum dibayar bagi satu tahun. Tidak memerlukan kutipan dibuka kerana tiada wang dikutip.
create or replace function ape.kecuali(b jsonb) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  hari date := (now() at time zone 'Asia/Kuala_Lumpur')::date;
  info jsonb := ape.proses('info', '{}');
  m ape.ahli;
  n int := (b->>'tahun')::int;
  lulus date := (b->>'tarikh')::date;
  item text[];
  jumlah int := 0;
  j text;
  no_baucar int;
  v int;
begin
  if not ape.ialah_bendahari() then
    raise exception 'Akses bendahari diperlukan.';
  end if;
  select * into m from ape.ahli where id = (b->>'id')::int for update;
  if not found then
    raise exception 'Rekod tidak dijumpai.';
  end if;
  if n is null or n not between m.mula and (info->>'year')::int + 1 or (n <> m.mula and m.nombor is null) then
    raise exception 'Semak tahun pengecualian.';
  end if;
  if lulus is null or lulus > hari then
    raise exception 'Semak tarikh kelulusan.';
  end if;
  if length(trim(coalesce(b->>'sebab', ''))) not between 3 and 200 or length(trim(coalesce(b->>'pelulus', ''))) not between 2 and 120 then
    raise exception 'Isi sebab dan nama pelulus.';
  end if;
  select array_agg(x) into item from unnest(array['Pendaftaran', 'Tahunan']) x
   where (x = 'Tahunan' or n = m.mula)
     and not exists (select 1 from ape.tunai t where t.ahli = m.id and t.tahun = n and t.jenis = x);
  if item is null then
    raise exception 'Yuran tahun ini sudah selesai.';
  end if;
  foreach j in array item loop
    jumlah := jumlah + (info->'rates'->m.kategori->>(case when j = 'Pendaftaran' then 0 else 1 end))::int;
  end loop;
  -- Guna nombor yang sudah ditempah untuk nama ini, jika ada; jika tidak, nombor seterusnya.
  select t.nombor into no_baucar from ape.baucar_tempah t
   where t.tahun = n and m.kategori = 'Individu' and ape.kunci_nama(t.nama) = ape.kunci_nama(m.nama)
     and not exists (select 1 from ape.baucar v where v.id = t.nombor)
   order by t.nombor limit 1;
  no_baucar := coalesce(no_baucar, nextval(pg_get_serial_sequence('ape.baucar', 'id'))::int);
  insert into ape.baucar (id, ahli, tahun, nilai, sebab, pelulus, tarikh, petugas) overriding system value
  values (no_baucar, m.id, n, jumlah, trim(b->>'sebab'), trim(b->>'pelulus'), lulus, auth.uid());
  insert into ape.tunai (ahli, tahun, jenis, rm, tarikh, petugas, kaedah, baucar)
  select m.id, n, x, 0, lulus, auth.uid(), 'Dikecualikan', no_baucar from unnest(item) x;
  if m.nombor is null and n = m.mula then
    update ape.tetapan set terakhir = terakhir + 1 where id returning terakhir into v;
    update ape.ahli set nombor = v where id = m.id;
  end if;
  return ape.proses('login', '{}');
end $$;

create or replace function ape.senarai_baucar() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not ape.ialah_bendahari() then
    raise exception 'Akses bendahari diperlukan.';
  end if;
  return (select coalesce(jsonb_agg(to_jsonb(v) - 'petugas' - 'masa' order by v.id), '[]') from ape.baucar v);
end $$;

-- Ahli melihat baucar sendiri dalam Portal Ahli. ape.proses('semak') menolak kod akses yang salah.
create or replace function ape.baucar_ahli(b jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  s jsonb := ape.proses('semak', b);
begin
  return (select coalesce(jsonb_agg(to_jsonb(v) - 'petugas' - 'masa' order by v.id), '[]')
          from ape.baucar v where v.ahli = (s->'m'->>'id')::int);
end $$;

create or replace function public.ape_kecuali(b jsonb) returns jsonb
language sql set search_path = '' as $$select ape.kecuali(b)$$;
create or replace function public.ape_senarai_baucar(b jsonb) returns jsonb
language sql stable set search_path = '' as $$select ape.senarai_baucar()$$;
create or replace function public.ape_baucar_ahli(b jsonb) returns jsonb
language sql stable set search_path = '' as $$select ape.baucar_ahli(b)$$;

revoke all on function ape.kecuali(jsonb), ape.senarai_baucar(), ape.baucar_ahli(jsonb),
  public.ape_kecuali(jsonb), public.ape_senarai_baucar(jsonb), public.ape_baucar_ahli(jsonb) from public, anon, authenticated;
grant execute on function ape.kecuali(jsonb), ape.senarai_baucar(),
  public.ape_kecuali(jsonb), public.ape_senarai_baucar(jsonb) to authenticated;
grant execute on function ape.baucar_ahli(jsonb), public.ape_baucar_ahli(jsonb) to anon, authenticated;

notify pgrst, 'reload schema';
commit;
