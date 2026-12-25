-- Admin memuat naik slip bagi pihak ahli, contohnya slip yang diterima melalui WhatsApp.
-- Jalankan selepas bayaran-yuran.sql. Selamat dijalankan semula.
-- Fail dimuat naik ke bucket ape-dokumen dengan nama ape.resit.fail, melalui polisi sedia ada (dalam masa 1 jam).

alter table ape.resit add column if not exists petugas uuid;                          -- diisi jika dimuat naik oleh admin
alter table ape.resit add column if not exists disemak boolean not null default false; -- slip untuk bayaran yang sudah direkodkan

create or replace function ape.resit_admin(b jsonb) returns jsonb
language plpgsql volatile security definer set search_path = '' as $$
declare
  ahli_id int;
  baharu uuid;
begin
  if not ape.ialah_bendahari() then
    raise exception 'Akses bendahari diperlukan.';
  end if;
  select a.id into ahli_id from ape.ahli a where a.id = (b->>'id')::int;
  if not found then
    raise exception 'Rekod tidak dijumpai.';
  end if;
  insert into ape.resit (ahli, petugas, disemak)
  values (ahli_id, auth.uid(), coalesce((b->>'disemak')::boolean, false)
          and exists (select 1 from ape.tunai t where t.ahli = ahli_id and t.rm > 0))
  returning fail into baharu;
  return jsonb_build_object('fail', baharu);
end $$;

create or replace function ape.senarai_resit() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not ape.ialah_bendahari() then
    raise exception 'Akses bendahari diperlukan.';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('ahli', r.ahli, 'fail', r.fail,
            'tarikh', to_char(r.dihantar at time zone 'Asia/Kuala_Lumpur', 'YYYY-MM-DD HH24:MI'),
            'admin', r.petugas is not null,
            'baharu', not r.disemak and not exists (select 1 from ape.tunai t where t.ahli = r.ahli and t.masa > r.dihantar)) order by r.dihantar), '[]')
          from ape.resit r join storage.objects o on o.bucket_id = 'ape-dokumen' and o.name = r.fail::text);
end $$;

create or replace function public.ape_resit_admin(b jsonb) returns jsonb
language sql set search_path = '' as $$select ape.resit_admin(b)$$;

revoke all on function ape.resit_admin(jsonb), public.ape_resit_admin(jsonb) from public, anon, authenticated;
grant execute on function ape.resit_admin(jsonb), public.ape_resit_admin(jsonb) to authenticated;

notify pgrst, 'reload schema';
