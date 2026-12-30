-- Senarai ahli untuk senarai-ahli.html: nombor ahli, nama, kategori dan status yuran sahaja.
-- Hanya ahli yang sudah menerima nombor APE boleh membukanya, dengan nombor dan kod akses Portal Ahli.
-- Pemohon (MOHON tanpa nombor APE) ditolak, kerana sesiapa sahaja boleh menghantar permohonan dan menerima kod.
-- Nama Ahli Remaja (bawah 18 tahun) dipendekkan di pelayan, contohnya "Ahmad F.".
-- Jalankan selepas bayaran-yuran.sql. Selamat dijalankan semula.

begin;

create or replace function ape.senarai_ahli(b jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  s jsonb := ape.proses('semak', b);          -- menolak kod akses yang salah
begin
  if s->'m'->>'nombor' is null then
    raise exception 'Senarai ini untuk ahli yang sudah menerima nombor APE.';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object(
      'no', a.nombor,
      'nama', case when a.kategori = 'Remaja' then regexp_replace(trim(a.nama), '^(\S+)(\s+(\S)).*$', '\1 \3.') else trim(a.nama) end,
      'kategori', a.kategori,
      'tahun', h.tahun,
      'selesai', exists (select 1 from ape.tunai t where t.ahli = a.id and t.jenis = 'Tahunan' and t.tahun = h.tahun)
    ) order by a.nombor), '[]')
  from ape.ahli a
  cross join lateral (select greatest(a.mula, (s->>'year')::int) as tahun) h
  where a.nombor is not null);
end $$;

create or replace function public.ape_senarai_ahli(b jsonb) returns jsonb
language sql stable set search_path = '' as $$select ape.senarai_ahli(b)$$;

revoke all on function ape.senarai_ahli(jsonb), public.ape_senarai_ahli(jsonb) from public, anon, authenticated;
grant execute on function ape.senarai_ahli(jsonb), public.ape_senarai_ahli(jsonb) to anon, authenticated;

notify pgrst, 'reload schema';
commit;
