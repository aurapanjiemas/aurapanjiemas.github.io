-- API Supabase (safeupdate) menolak UPDATE tanpa WHERE, jadi nombor ahli gagal dijana dari laman.
-- ape.tetapan hanya ada satu baris (id = true). Selamat dijalankan semula.
do $$
declare d text := pg_get_functiondef('ape.proses(text,jsonb)'::regprocedure);
begin
  execute regexp_replace(d, '(update ape\.tetapan set terakhir ?= ?terakhir ?\+ ?1) returning', '\1 where id returning', 'g');
end $$;
