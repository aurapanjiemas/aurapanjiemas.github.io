-- Bendahari boleh menjana kod akses baharu apabila ahli kehilangan kod. Kod lama terus tidak sah.
-- Hanya cincangan (hash) kod disimpan, jadi kod baharu dipaparkan sekali sahaja.
-- Jalankan selepas bayaran-yuran.sql. Selamat dijalankan semula.

begin;

create or replace function ape.kod_baharu(b jsonb) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  k text := replace(gen_random_uuid()::text, '-', '');
begin
  if not ape.ialah_bendahari() then
    raise exception 'Akses bendahari diperlukan.';
  end if;
  update ape.ahli set kod = sha256(convert_to(k, 'UTF8')) where id = (b->>'id')::int;
  if not found then
    raise exception 'Rekod tidak dijumpai.';
  end if;
  return jsonb_build_object('kod', k);
end $$;

create or replace function public.ape_kod_baharu(b jsonb) returns jsonb
language sql set search_path = '' as $$select ape.kod_baharu(b)$$;

revoke all on function ape.kod_baharu(jsonb), public.ape_kod_baharu(jsonb) from public, anon, authenticated;
grant execute on function ape.kod_baharu(jsonb), public.ape_kod_baharu(jsonb) to authenticated;

notify pgrst, 'reload schema';
commit;
