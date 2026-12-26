// Membaca keputusan KMTKEDAH 2027 di Ianseo dan memulangkan pemanah APE sahaja.
// Nama bapa (bin/binti) dan pemanah kelab lain tidak dipulangkan.
const TOID = '31872'
const ASAS = 'https://www.ianseo.net'
const KELAB = /^KMTAPE\b|AURA PANJI EMAS/i
const SIMPAN_MS = 45000

const teks = (h) => h.replace(/<br\s*\/?>/gi, ' / ').replace(/<[^>]*>/g, '')
  .replace(/&nbsp;?/g, ' ').replace(/&#0?39;|&rsquo;/g, "'").replace(/&amp;/g, '&').replace(/\s+/g, ' ').trim()
const nama = (n) => n.replace(/\s+(bin|binti|bt|bte|a\/l|a\/p)\b.*$/i, '').toLowerCase().replace(/(^|[\s-])(\S)/g, (_, a, b) => a + b.toUpperCase())
const nombor = (s) => /^\d+/.test(s) ? parseInt(s) : null

export function baca(html) {
  const jadual = []
  let kini = null
  for (const [, tr] of html.matchAll(/<tr\b[^>]*>([\s\S]*?)<\/tr>/gi)) {
    const th = [...tr.matchAll(/<th\b[^>]*>([\s\S]*?)<\/th>/gi)].map((m) => teks(m[1]))
    if (th.length === 1) { kini = { tajuk: th[0], lajur: [], bil: 0, baris: [] }; jadual.push(kini); continue }
    if (th.length) { if (kini) kini.lajur = th; continue }
    const td = [...tr.matchAll(/<td\b[^>]*>([\s\S]*?)<\/td>/gi)].map((m) => teks(m[1]))
    if (!kini || td.length < 4 || !/^(\d+|DNS|DNF|DSQ)$/i.test(td[0])) continue
    kini.bil++
    if (td.some((x) => KELAB.test(x))) kini.baris.push(td)
  }
  const individu = [], pasukan = []
  for (const j of jadual) {
    const kelas = nama(j.tajuk.replace(/\s*\[.*$/, '').replace(/^TRADISIONAL - /i, '')), anak = +(j.tajuk.match(/After (\d+) Arrows/i)?.[1] ?? 0)
    const iJumlah = j.lajur.findIndex((x) => /^tot/i.test(x))
    for (const td of j.baris) {
      const iKelab = td.findIndex((x) => KELAB.test(x))
      const asas = { kelas, anak, bil: j.bil, kedudukan: nombor(td[0]) ?? td[0], jumlah: iJumlah < 0 ? null : nombor(td[iJumlah]) }
      if (iKelab === 1) { pasukan.push(asas); continue }
      const pusingan = iJumlah < 0 ? [] : td.slice(iKelab + 1, iJumlah)
        .map((s, i) => ({ n: j.lajur[iKelab + 1 + i].replace(/\s+/g, ''), s: nombor(s) })).filter((p) => /[a-z]/i.test(p.n) && p.s !== null)
      individu.push({ nama: nama(td[iKelab - 1]), ...asas, pusingan })
    }
  }
  return { individu, pasukan }
}

async function ambil(url) {
  const r = await fetch(url, { signal: AbortSignal.timeout(12000) })
  if (!r.ok) throw Error(url + ' ' + r.status)
  return r.text()
}

async function kumpul() {
  const butiran = await ambil(ASAS + '/Details.php?toid=' + TOID)
  const fail = [...new Set([...butiran.matchAll(new RegExp('/TourData/\\d+/' + TOID + '/((?:IC|TC|IQ|TQ)\\w*)\\.php', 'g'))].map((m) => m[0]))]
  const masa = [...butiran.matchAll(/\/(?:IC|IQ)\w*\.pdf\?time=(20\d\d-\d\d-\d\d)(?:\+|%20)(\d\d)%3A(\d\d)%3A(\d\d)/g)].map((m) => `${m[1]}T${m[2]}:${m[3]}:${m[4]}Z`).sort()
  const semua = (await Promise.all(fail.map((f) => ambil(ASAS + f)))).map(baca)
  // Pemanah yang sama boleh muncul dalam senarai kelas dan senarai acara: simpan rekod dengan anak panah terbanyak.
  const pilih = (senarai, kunci) => {
    const m = new Map()
    for (const x of senarai) { const k = kunci(x), l = m.get(k); if (!l || x.anak > l.anak || (x.anak === l.anak && x.jumlah > l.jumlah)) m.set(k, x) }
    return [...m.values()]
  }
  // Sesetengah penganjur menghantar masa Malaysia, bukan UTC: masa hadapan bermakna perlu tolak 8 jam.
  let kemas = fail.length && masa.length ? Date.parse(masa.at(-1)) : null
  if (kemas > Date.now() + 120000) kemas -= 8 * 3600000
  return {
    kemas: kemas && new Date(kemas).toISOString(),
    semak: new Date().toISOString(),
    individu: pilih(semua.flatMap((x) => x.individu), (x) => x.nama),
    pasukan: pilih(semua.flatMap((x) => x.pasukan), (x) => x.kelas),
  }
}

let simpanan = null, pada = 0, sedang = null
Deno.serve(async (req) => {
  const kepala = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'apikey, content-type', 'Content-Type': 'application/json' }
  if (req.method === 'OPTIONS') return new Response(null, { headers: kepala })
  if (req.method !== 'GET') return new Response('{}', { status: 405, headers: kepala })
  if (!simpanan || Date.now() - pada > SIMPAN_MS) {
    try {
      sedang ??= kumpul().finally(() => { sedang = null })
      simpanan = await sedang; pada = Date.now()
    } catch (x) {
      console.error(String(x))
      if (!simpanan) return new Response('{"ralat":"Ianseo tidak dapat dibaca"}', { status: 502, headers: kepala })
      pada = Date.now() - SIMPAN_MS + 15000 // guna rekod lama, cuba semula selepas 15 saat
    }
  }
  return new Response(JSON.stringify(simpanan), { headers: { ...kepala, 'Cache-Control': 'public, max-age=30' } })
})
