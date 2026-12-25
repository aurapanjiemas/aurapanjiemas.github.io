// Hantar maklumat pendaftaran ke e-mel pemohon melalui Gmail kelab, dan salinan tanpa kod akses kepada pegawai kelab.
// Rahsia yang perlu diisi di Supabase > Edge Functions > Secrets:
//   EMEL_PENGIRIM     alamat Gmail kelab
//   EMEL_KATA_LALUAN  app password 16 aksara daripada akaun Google itu (bukan kata laluan biasa)
import nodemailer from 'npm:nodemailer@11.1.0'

const LAMAN = 'https://aurapanjiemas.github.io/'
const KELAB = 'Kelab Memanah Tradisional Aura Panji Emas'
const cors = {
  'Access-Control-Allow-Origin': new URL(LAMAN).origin,
  'Access-Control-Allow-Headers': 'apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}
const jawab = (status: number, isi: unknown) => Response.json(isi, { status, headers: cors })
const esc = (x: unknown) => String(x).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;')

class RalatPengguna extends Error {}

async function rpc(fn: string, b: unknown) {
  const kunci = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}').default ?? Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  const headers: Record<string, string> = { apikey: kunci, 'Content-Type': 'application/json' }
  if (!kunci.startsWith('sb_')) headers.Authorization = 'Bearer ' + kunci
  const res = await fetch(Deno.env.get('SUPABASE_URL') + '/rest/v1/rpc/' + fn, { method: 'POST', headers, body: JSON.stringify({ b }) })
  const isi = await res.json().catch(() => null)
  if (!res.ok) throw isi?.code === 'P0001' ? new RalatPengguna(isi.message) : new Error(`${fn}: ${res.status} ${isi?.message ?? ''}`)
  return isi
}

// kod null: salinan untuk pegawai kelab, tanpa kod akses.
function tulis(d: any, kod: string | null) {
  const rujukan = 'MOHON' + String(d.id).padStart(4, '0')
  const [daftar, tahunan] = d.kadar
  const pautan = kod ? LAMAN + '#bayar-' + rujukan : LAMAN + 'admin.html'
  const baris = [
    ['Nama', d.nama],
    ['Ahli', d.kategori === 'Remaja' ? 'Ahli Remaja (bawah 18 tahun)' : 'Ahli Individu'],
    ['Telefon', d.tel],
    ['E-mel', d.emel],
    ['Alamat', d.alamat + ', ' + d.negeri],
    ['No. rujukan', rujukan],
    ...(d.nombor ? [['No. ahli', 'APE' + String(d.nombor).padStart(5, '0')]] : []),
    ...(kod ? [['Kod akses peribadi', kod]] : []),
    ['Jumlah yuran', `RM${daftar + tahunan} (pendaftaran RM${daftar} + tahunan ${d.mula} RM${tahunan})`],
  ]
  const bayar = !kod
    ? 'Butiran penuh, resit dan bayaran ada dalam dashboard. Log masuk admin diperlukan.'
    : d.baki <= 0
    ? 'Yuran anda sudah selesai. Tiada bayaran diperlukan.'
    : d.open
    ? `Buka pautan pembayaran dan masukkan kod akses di atas. QR DuitNow bendahari dan ruang menghantar resit akan dipaparkan. Baki yang perlu dibayar ialah RM${d.baki}. Jika kelab telah memberi anda baucar pengecualian yuran, anda tidak perlu membayar.`
    : 'Kutipan yuran belum dibuka. Pautan ini akan memaparkan cara membayar apabila kutipan dibuka.'
  const nota = !kod
    ? 'Salinan ini untuk admin, Setiausaha dan Bendahari. Ia mengandungi maklumat peribadi ahli, jadi jangan majukan kepada orang lain.'
    : 'Simpan e-mel ini dan jangan kongsi kod akses anda. Jika anda tidak membuat permohonan ini, balas e-mel ini untuk memberitahu kelab.'
  const butang = !kod ? 'Buka dashboard admin' : d.baki <= 0 ? 'Buka Portal Ahli' : 'Buka pautan pembayaran'
  const tajuk = kod ? 'Pendaftaran anda telah diterima' : 'Pendaftaran ahli baharu'
  return {
    subject: kod ? `Pendaftaran ahli APE diterima: ${rujukan}` : `Ahli baharu mendaftar: ${rujukan}`,
    text: (kod ? `Terima kasih kerana mendaftar dengan ${KELAB}.` : tajuk) + '\n\n' + baris.map(([a, b]) => `${a}: ${b}`).join('\n') +
      `\n\n${butang}: ${pautan}\n${bayar}\n\n${nota}\n`,
    html: `<!doctype html><html lang="ms"><body style="margin:0;background:#f8f5ec;color:#132f26;font:16px/1.6 Arial,sans-serif"><table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:24px 12px"><table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px;background:#fff"><tr><td style="background:#09251e;color:#f3cd83;padding:22px 28px;font:bold 20px Georgia,serif">${KELAB}</td></tr><tr><td style="padding:28px"><h1 style="font:26px Georgia,serif;margin:0 0 12px">${tajuk}</h1><table role="presentation" width="100%" cellpadding="0" cellspacing="0">${
      baris.map(([a, b]) => `<tr><td style="padding:9px 14px 9px 0;border-bottom:1px solid #e6e0d0;color:#55675f;vertical-align:top;width:34%">${a}</td><td style="padding:9px 0;border-bottom:1px solid #e6e0d0;font-weight:bold;word-break:break-word">${esc(b)}</td></tr>`).join('')
    }</table><p style="margin:26px 0 10px"><a href="${pautan}" style="display:inline-block;background:#efc16c;color:#102b22;font-weight:bold;text-decoration:none;padding:14px 22px;border-radius:7px">${butang}</a></p><p style="margin:0 0 20px">${bayar}</p><p style="margin:0;color:#55675f;font-size:14px">${nota}</p></td></tr></table></td></tr></table></body></html>`,
  }
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: cors })
  if (req.method !== 'POST') return jawab(405, { ralat: 'POST sahaja.' })
  const user = Deno.env.get('EMEL_PENGIRIM')?.trim()
  const pass = Deno.env.get('EMEL_KATA_LALUAN')?.replace(/\s/g, '')
  if (!user || !pass) return jawab(503, { belum: true })
  let d, salinan = false
  try {
    const { id, kod } = await req.json()
    const k = String(kod ?? '').trim()
    d = await rpc('ape_emel_mula', { id: String(id ?? ''), kod: k })
    const pos = nodemailer.createTransport({
      host: Deno.env.get('EMEL_HOS') ?? 'smtp.gmail.com', port: 465, secure: true, auth: { user, pass },
      connectionTimeout: 15000, greetingTimeout: 15000, socketTimeout: 20000,
    })
    const from = { name: 'Aura Panji Emas', address: user }
    const [pemohon, pegawai] = await Promise.allSettled([
      pos.sendMail({ from, to: d.emel, ...tulis(d, k) }),
      d.salinan.length ? pos.sendMail({ from, to: d.salinan, ...tulis(d, null) }) : null,
    ])
    salinan = d.salinan.length > 0 && pegawai.status === 'fulfilled'
    if (pegawai.status === 'rejected') console.error('emel-pendaftaran salinan', pegawai.reason?.code ?? '', pegawai.reason?.responseCode ?? '')
    if (pemohon.status === 'rejected') throw pemohon.reason
  } catch (e) {
    // Jangan log maklumat pemohon atau kod akses.
    console.error('emel-pendaftaran', (e as any).code ?? '', (e as any).responseCode ?? '', e instanceof RalatPengguna ? 'ditolak' : d ? 'gagal hantar' : (e as Error).message)
    if (d) await rpc('ape_emel_tamat', { no: d.no, berjaya: false, salinan }).catch(() => {})
    return e instanceof RalatPengguna ? jawab(400, { ralat: e.message }) : jawab(502, { ralat: 'E-mel gagal dihantar.' })
  }
  await rpc('ape_emel_tamat', { no: d.no, berjaya: true, salinan }).catch(() => {})
  return jawab(200, { emel: d.emel })
})
