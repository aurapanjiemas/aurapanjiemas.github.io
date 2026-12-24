-- Ahli Remaja boleh berkongsi nombor telefon penjaga. Ahli Individu masih perlu nombor yang berbeza.
-- Permohonan berulang tetap dihalang oleh no. kad pengenalan yang unik dalam ape.permohonan.
-- Jalankan selepas bayaran-yuran.sql. Selamat dijalankan semula.

begin;

alter table ape.ahli drop constraint if exists ahli_tel_key;
create unique index if not exists ahli_tel_individu on ape.ahli (tel) where kategori = 'Individu';

-- Pendaftaran hanya melalui ape_mohon, supaya semakan no. kad pengenalan tidak boleh dipintas.
create or replace function public.ape_portal(op text, b jsonb) returns jsonb
language plpgsql set search_path = '' as $$
begin
  if op = 'daftar' then
    raise exception 'Sila muat semula laman dan gunakan borang permohonan baharu.';
  end if;
  return ape.proses(op, b);
end $$;

notify pgrst, 'reload schema';
commit;
