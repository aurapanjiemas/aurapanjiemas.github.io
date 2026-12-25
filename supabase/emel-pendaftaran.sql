-- E-mel maklumat pendaftaran kepada pemohon. Jalankan selepas bayaran-yuran.sql. Selamat dijalankan semula.
-- Fungsi ini hanya boleh dipanggil oleh Edge Function emel-pendaftaran (kunci rahsia), bukan dari pelayar.
-- E-mel hanya dihantar ke alamat yang tersimpan dalam permohonan, dan pemanggil mesti ada kod akses pemohon itu.

begin;

create table if not exists ape.emel (
  id integer generated always as identity primary key,
  ahli integer not null references ape.ahli(id) on delete cascade,
  masa timestamptz not null default now(),
  berjaya boolean                             -- null: belum selesai
);
alter table ape.emel add column if not exists salinan boolean;  -- salinan kepada pegawai kelab
-- Penerima salinan diisi terus di Supabase, bukan dalam repo ini.
alter table ape.tetapan add column if not exists emel_salinan text[] not null default '{}';
alter table ape.emel enable row level security;
revoke all on ape.emel from public, anon, authenticated;

create or replace function ape.emel_mula(b jsonb) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  s jsonb := ape.proses('semak', b);          -- menolak kod akses yang salah
  y jsonb := ape.bayaran(b);
  m ape.ahli;
  p ape.permohonan;
  no_emel int;
begin
  select * into m from ape.ahli where id = (s->'m'->>'id')::int for update;
  select * into p from ape.permohonan where ahli = m.id;
  if not found then
    raise exception 'Tiada alamat e-mel dalam permohonan ini.';
  end if;
  if (select count(*) from ape.emel e where e.ahli = m.id and e.berjaya is distinct from false and e.masa > now() - interval '1 day') >= 3
     or (select count(*) from ape.emel e where e.masa > now() - interval '1 day') >= 300 then
    raise exception 'Had e-mel hari ini telah dicapai. Cuba lagi esok.';
  end if;
  insert into ape.emel (ahli) values (m.id) returning id into no_emel;
  return jsonb_build_object('no', no_emel, 'id', m.id, 'nombor', m.nombor, 'nama', m.nama, 'kategori', m.kategori,
    'tel', m.tel, 'negeri', m.negeri, 'mula', m.mula, 'emel', p.emel, 'alamat', p.alamat,
    'kadar', s->'rates'->m.kategori, 'open', s->'open', 'baki', y->'baki',
    -- Pegawai menerima satu salinan sahaja bagi setiap pendaftaran baharu, bukan setiap kali ahli meminta e-mel semula.
    'salinan', case when p.dihantar > now() - interval '1 day'
                     and not exists (select 1 from ape.emel e where e.ahli = m.id and e.salinan)
                    then (select to_jsonb(t.emel_salinan) from ape.tetapan t) else '[]' end);
end $$;

create or replace function ape.emel_tamat(b jsonb) returns void
language sql volatile security definer set search_path = '' as $$
  update ape.emel set berjaya = (b->>'berjaya')::boolean, salinan = (b->>'salinan')::boolean where id = (b->>'no')::int
$$;

create or replace function public.ape_emel_mula(b jsonb) returns jsonb
language sql set search_path = '' as $$select ape.emel_mula(b)$$;
create or replace function public.ape_emel_tamat(b jsonb) returns void
language sql set search_path = '' as $$select ape.emel_tamat(b)$$;

revoke all on function ape.emel_mula(jsonb), ape.emel_tamat(jsonb), public.ape_emel_mula(jsonb), public.ape_emel_tamat(jsonb)
  from public, anon, authenticated;
grant usage on schema ape to service_role;
grant execute on function ape.emel_mula(jsonb), ape.emel_tamat(jsonb), public.ape_emel_mula(jsonb), public.ape_emel_tamat(jsonb)
  to service_role;

notify pgrst, 'reload schema';
commit;
