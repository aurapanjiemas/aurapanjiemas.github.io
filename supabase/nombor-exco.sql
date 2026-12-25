-- APE00001 hingga APE00010 disimpan untuk exco. Ahli lain bermula dari APE00011.
-- Exco ialah Ahli Individu yang namanya ada dalam ape.baucar_tempah (diisi terus di Supabase, bukan dalam repo ini).
-- Jalankan selepas pengecualian-yuran.sql dan nombor-ahli-safeupdate.sql. Selamat dijalankan semula.

begin;

-- Nombor ahli tetap bagi setiap exco, diisi terus di Supabase bersama nama.
alter table ape.baucar_tempah add column if not exists nombor_ahli int unique check (nombor_ahli between 1 and 10);

create or replace function ape.nombor_baharu(ahli_id int) returns int
language plpgsql volatile security definer set search_path = '' as $$
declare
  v int;
begin
  perform 1 from ape.tetapan where id for update;   -- satu nombor pada satu masa
  select t.nombor_ahli into v from ape.ahli a join ape.baucar_tempah t on ape.kunci_nama(t.nama) = ape.kunci_nama(a.nama)
   where a.id = ahli_id and a.kategori = 'Individu' and t.nombor_ahli is not null
     and not exists (select 1 from ape.ahli x where x.nombor = t.nombor_ahli)
   limit 1;
  if v is null then
    update ape.tetapan set terakhir = greatest(terakhir, 10, (select max(nombor) from ape.ahli)) + 1 where id returning terakhir into v;
  end if;
  return v;
end $$;
revoke all on function ape.nombor_baharu(int) from public, anon, authenticated;

do $$
declare f regprocedure; d text;
begin
  foreach f in array array['ape.kecuali(jsonb)'::regprocedure, 'ape.proses(text,jsonb)'::regprocedure] loop
    d := regexp_replace(pg_get_functiondef(f), 'update ape\.tetapan set terakhir ?= ?terakhir ?\+ ?1( where id)? returning terakhir into v;', 'v := ape.nombor_baharu(m.id);');
    if strpos(d, 'ape.nombor_baharu(m.id)') = 0 then
      raise exception 'Penjanaan nombor tidak dijumpai dalam %', f;
    end if;
    execute d;
  end loop;
end $$;

commit;
