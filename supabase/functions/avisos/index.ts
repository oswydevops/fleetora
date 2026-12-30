// Manda por Firebase los avisos pendientes. La despierta la base de datos con cada aviso nuevo.
// Es pública y no acepta datos: llamarla solo hace salir lo que ya tenía que salir.
// Secreto (Edge Functions > Secrets): FIREBASE_CUENTA, el archivo JSON de la cuenta de servicio, entero.
import { createClient } from 'npm:@supabase/supabase-js@2.58.0'
import { componer } from './textos.ts'

const nueva = Deno.env.get('SUPABASE_SECRET_KEYS')
const admin = createClient(
  Deno.env.get('SUPABASE_URL')!,
  nueva ? JSON.parse(nueva)['default'] : Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  { auth: { persistSession: false, autoRefreshToken: false } },
)

type Cuenta = { project_id: string; client_email: string; private_key: string }
type Aviso = { id: string; tipo: string; codigo: string | null; viaje_id: string | null; idioma: string; telefonos: string[] }

function leerCuenta(): Cuenta | null {
  const t = Deno.env.get('FIREBASE_CUENTA')?.trim()
  if (!t) return null
  try {
    const c = JSON.parse(t)
    if (c.project_id && c.client_email && c.private_key) return c
  } catch { /* se avisa abajo */ }
  console.error('FIREBASE_CUENTA no es el JSON de una cuenta de servicio')
  return null
}
const cuenta = leerCuenta()

const b64 = (d: Uint8Array | string) =>
  btoa(String.fromCharCode(...(typeof d === 'string' ? new TextEncoder().encode(d) : d)))
    .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')

let permiso = { valor: '', hasta: 0 }

// Permiso de Google para enviar: dura una hora.
async function pedirPermiso(c: Cuenta) {
  const ahora = Math.floor(Date.now() / 1000)
  if (permiso.hasta > ahora + 120) return permiso.valor
  const der = Uint8Array.from(atob(c.private_key.replace(/-----[^-]+-----|\s/g, '')), (x) => x.charCodeAt(0))
  const llave = await crypto.subtle.importKey('pkcs8', der, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign'])
  const datos = b64(JSON.stringify({ alg: 'RS256', typ: 'JWT' })) + '.' + b64(JSON.stringify({
    iss: c.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token', iat: ahora, exp: ahora + 3600,
  }))
  const firma = new Uint8Array(await crypto.subtle.sign('RSASSA-PKCS1-v1_5', llave, new TextEncoder().encode(datos)))
  const r = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion: `${datos}.${b64(firma)}` }),
    signal: AbortSignal.timeout(10000),
  })
  const j = await r.json()
  if (!r.ok) throw new Error(`google ${r.status}: ${j.error}`)
  permiso = { valor: j.access_token, hasta: ahora + j.expires_in }
  return permiso.valor
}

// 'bien', 'muerto' (la app ya no está en ese teléfono), 'mal' (no sirve repetir) o 'luego'.
async function mandar(c: Cuenta, a: Aviso, telefono: string): Promise<'bien' | 'muerto' | 'mal' | 'luego'> {
  try {
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${c.project_id}/messages:send`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${await pedirPermiso(c)}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        message: {
          fid: telefono,
          notification: componer(a.tipo, a.idioma, a.codigo ?? ''),
          data: { aviso: a.id },
          // La etiqueta evita verlo dos veces si hubo que repetir el envío.
          android: { priority: 'HIGH', ttl: '86400s', notification: { channel_id: 'avisos', tag: a.id } },
        },
      }),
      signal: AbortSignal.timeout(10000),
    })
    const t = await r.text()
    if (r.ok) return 'bien'
    if (r.status === 404 && t.includes('UNREGISTERED')) return 'muerto'
    console.error(`fcm ${r.status}: ${t.slice(0, 300)}`)
    return r.status === 429 || r.status >= 500 || r.status === 401 ? 'luego' : 'mal'
  } catch (e) {
    console.error(`fcm: ${(e as Error).message}`)
    return 'luego'
  }
}

async function enviarPendientes(c: Cuenta) {
  while (true) {
    const { data, error } = await admin.rpc('srv_tomar_avisos')
    if (error) throw new Error(`srv_tomar_avisos: ${error.message}`)
    const avisos = data as Aviso[]
    if (!avisos.length) return
    const listos: string[] = [], muertos: string[] = []
    await Promise.all(avisos.map(async (a) => {
      const r = await Promise.all(a.telefonos.map((t) => mandar(c, a, t)))
      r.forEach((x, i) => x === 'muerto' && muertos.push(a.telefonos[i]))
      if (!r.includes('luego')) listos.push(a.id)
    }))
    const fin = await admin.rpc('srv_avisos_enviados', { p_ids: listos, p_muertos: muertos })
    if (fin.error) throw new Error(`srv_avisos_enviados: ${fin.error.message}`)
  }
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response(null, { status: 405 })
  await req.body?.cancel()
  // Sin la clave de Firebase no se toma nada: los avisos siguen viéndose en la app.
  if (!cuenta) return Response.json({ push: false })
  try {
    await enviarPendientes(cuenta)
    return Response.json({ push: true })
  } catch (e) {
    console.error((e as Error).message)
    return Response.json({ push: true, error: true }, { status: 500 })
  }
})
