-- Senarai ahli awam untuk senarai-ahli.html: nombor ahli, nama, kategori dan status yuran sahaja.
-- Permohonan yang belum menerima nombor APE tidak disenaraikan.
-- Nama Ahli Remaja (bawah 18 tahun) dipendekkan di pelayan, contohnya "Ahmad F.", supaya nama penuh tidak keluar dari pangkalan data.
-- Jalankan selepas bayaran-yuran.sql. Selamat dijalankan semula.

begin;

create or replace function ape.senarai_ahli() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'no', a.nombor,
      'nama', case when a.kategori = 'Remaja' then regexp_replace(trim(a.nama), '^(\S+)(\s+(\S)).*$', '\1 \3.') else trim(a.nama) end,
      'kategori', a.kategori,
      'tahun', h.tahun,
      'selesai', exists (select 1 from ape.tunai t where t.ahli = a.id and t.jenis = 'Tahunan' and t.tahun = h.tahun)
    ) order by a.nombor), '[]')
  from ape.ahli a
  cross join lateral (select greatest(a.mula, extract(year from now() at time zone 'Asia/Kuala_Lumpur')::int) as tahun) h
  where a.nombor is not null
$$;

create or replace function public.ape_senarai_ahli() returns jsonb
language sql stable set search_path = '' as $$select ape.senarai_ahli()$$;

revoke all on function ape.senarai_ahli(), public.ape_senarai_ahli() from public, anon, authenticated;
grant execute on function ape.senarai_ahli(), public.ape_senarai_ahli() to anon, authenticated;

notify pgrst, 'reload schema';
commit;
