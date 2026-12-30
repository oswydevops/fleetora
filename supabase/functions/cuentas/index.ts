// Cuentas de Fleetora: crear empresa, iniciar sesión, activar con código, restablecer la contraseña y correos.
// Es pública (casi siempre quien la llama aún no tiene sesión): se protege con límites de intentos.
// Los errores son códigos cortos; la app los convierte en mensajes.
import { createClient } from 'npm:@supabase/supabase-js@2.58.0'
import { enviar, hayCorreo, type Para, type Tipo } from './correo.ts'

const url = Deno.env.get('SUPABASE_URL')!
const clave = (nueva: string, antigua: string) => {
  const j = Deno.env.get(nueva)
  return j ? JSON.parse(j)['default'] : Deno.env.get(antigua)!
}
const opciones = { auth: { persistSession: false, autoRefreshToken: false } }
const admin = createClient(url, clave('SUPABASE_SECRET_KEYS', 'SUPABASE_SERVICE_ROLE_KEY'), opciones)
const publica = clave('SUPABASE_PUBLISHABLE_KEYS', 'SUPABASE_ANON_KEY')

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

class Fallo extends Error {}
const conocidos = new Set(['contacto_usado', 'codigo_no_existe', 'codigo_usado', 'codigo_vencido', 'cuenta_desactivada',
  'no_autorizado', 'sin_correo', 'correo_ya_confirmado', 'chofer_no_encontrado', 'confirma_tu_correo'])

async function rpc(nombre: string, datos: Record<string, unknown>) {
  const { data, error } = await admin.rpc(nombre, datos)
  if (error) {
    if (conocidos.has(error.message)) throw new Fallo(error.message)
    if (error.code === '23514' || error.code === '23502') throw new Fallo('datos_no_validos')
    throw new Error(`${nombre}: ${error.code} ${error.message}`)
  }
  return data
}

const texto = (v: unknown, max = 200) => {
  if (v == null) return ''
  if (typeof v !== 'string' || v.length > max) throw new Fallo('datos_no_validos')
  return v.trim()
}
const telefono = (v: unknown) => {
  const t = texto(v).replace(/[\s\-().]/g, '')
  if (!t) return null
  if (!/^\+?\d{7,15}$/.test(t)) throw new Fallo('telefono_no_valido')
  return t
}
const correo = (v: unknown) => {
  const c = texto(v).toLowerCase()
  if (!c) return null
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(c)) throw new Fallo('correo_no_valido')
  return c
}
const contrasena = (v: unknown) => {
  if (typeof v !== 'string' || v.length < 8) throw new Fallo('clave_corta')
  if (new TextEncoder().encode(v).length > 72) throw new Fallo('clave_larga')
  return v
}
const codigo = (v: unknown) => texto(v).toUpperCase().replace(/[\s\-]/g, '')

async function limitar(nombre: string, maximo: number, minutos: number) {
  if (!(await rpc('srv_intento', { p_clave: nombre, p_maximo: maximo, p_minutos: minutos }))) throw new Fallo('demasiados_intentos')
}

async function contactoLibre(t: string | null, c: string | null, excepto: string | null) {
  if (!t && !c) throw new Fallo('sin_contacto')
  if (!(await rpc('srv_contacto_libre', { p_telefono: t, p_correo: c, p_excepto: excepto }))) throw new Fallo('contacto_usado')
}

// En Supabase Auth cada cuenta usa un correo interno que no existe: el teléfono y el correo reales
// viven en "perfiles" y pueden cambiar sin tocar la cuenta. A esa dirección nunca se envía nada.
async function crearUsuario(pass: string) {
  const interno = `${crypto.randomUUID()}@cuentas.fleetora.invalid`
  const { data, error } = await admin.auth.admin.createUser({ email: interno, password: pass, email_confirm: true })
  if (error) {
    if (error.code === 'weak_password') throw new Fallo('clave_debil')
    throw error
  }
  return { id: data.user.id, interno }
}

async function sesion(interno: string, pass: string) {
  const { data, error } = await createClient(url, publica, opciones).auth.signInWithPassword({ email: interno, password: pass })
  if (error) {
    if (error.code === 'invalid_credentials') throw new Fallo('credenciales')
    if (error.status === 429) throw new Fallo('demasiados_intentos')
    throw error
  }
  return { refresh_token: data.session.refresh_token }
}

// Quién llama, según la sesión que manda la app.
async function quien(req: Request) {
  const jwt = (req.headers.get('authorization') ?? '').replace(/^Bearer\s+/i, '')
  const { data } = await admin.auth.getUser(jwt)
  if (!data.user) throw new Fallo('no_autorizado')
  return data.user.id
}

function exigirCorreo() {
  if (!hayCorreo) throw new Fallo('correo_no_disponible')
}

async function mandar(tipo: Tipo, p: Para) {
  try {
    await enviar(tipo, p)
  } catch (e) {
    console.error(e instanceof Error ? e.message : String(e))
    throw new Fallo('correo_no_enviado')
  }
}

// Sigue después de responder: así el tiempo de respuesta no delata nada ni hace esperar.
// deno-lint-ignore no-explicit-any
const despues = (p: Promise<unknown>) => (globalThis as any).EdgeRuntime.waitUntil(p.catch((e) => console.error(e instanceof Error ? e.message : String(e))))

const acciones: Record<string, (d: Record<string, unknown>, ip: string, req: Request) => Promise<unknown>> = {
  async crear_empresa(d, ip) {
    await limitar(`alta:${ip}`, 10, 60)
    const t = telefono(d.telefono), c = correo(d.correo), pass = contrasena(d.clave)
    const [nombre, ...resto] = texto(d.nombre).split(/\s+/)
    if (!nombre || !texto(d.empresa) || typeof d.sede !== 'object' || !d.sede) throw new Fallo('datos_no_validos')
    await contactoLibre(t, c, null)
    const u = await crearUsuario(pass)
    try {
      await rpc('srv_crear_empresa', {
        p_auth: u.id, p_empresa: texto(d.empresa), p_sede: d.sede, p_nombre: nombre, p_apellidos: resto.join(' '), p_telefono: t, p_correo: c,
      })
    } catch (e) {
      await admin.auth.admin.deleteUser(u.id)
      throw e
    }
    return await sesion(u.interno, pass)
  },

  async iniciar_sesion(d, ip) {
    const bruto = texto(d.identificador)
    const id = bruto.includes('@') ? bruto.toLowerCase() : bruto.replace(/[\s\-().]/g, '')
    const pass = typeof d.clave === 'string' ? d.clave : ''
    if (!id || !pass || pass.length > 200) throw new Fallo('credenciales')
    await limitar(`ip:${ip}`, 100, 15)
    await limitar(`id:${id}`, 10, 15)
    const [p] = (await rpc('srv_buscar', { p_identificador: id })) as { estado: string; correo_interno: string }[]
    // Si no existe se prueba igual con una cuenta falsa: la respuesta no delata qué contactos existen.
    const s = await sesion(p?.correo_interno ?? 'nadie@cuentas.fleetora.invalid', pass)
    if (p.estado !== 'activa') throw new Fallo('cuenta_desactivada')
    await rpc('srv_olvidar_intentos', { p_clave: `id:${id}` })
    return s
  },

  async ver_codigo(d, ip) {
    await limitar(`codigo:${ip}`, 30, 15)
    return await rpc('srv_ver_codigo', { p_codigo: codigo(d.codigo), p_tipo: 'activacion' })
  },

  async activar(d, ip) {
    await limitar(`codigo:${ip}`, 30, 15)
    const cod = codigo(d.codigo), t = telefono(d.telefono), c = correo(d.correo), pass = contrasena(d.clave)
    const p = (await rpc('srv_ver_codigo', { p_codigo: cod, p_tipo: 'activacion' })) as { id: string }
    await contactoLibre(t, c, p.id)
    const u = await crearUsuario(pass)
    try {
      await rpc('srv_activar', { p_codigo: cod, p_auth: u.id, p_telefono: t, p_correo: c })
    } catch (e) {
      await admin.auth.admin.deleteUser(u.id)
      throw e
    }
    return await sesion(u.interno, pass)
  },

  async restablecer(d, ip) {
    await limitar(`codigo:${ip}`, 30, 15)
    const pass = contrasena(d.clave)
    const id = (await rpc('srv_restablecer', { p_codigo: codigo(d.codigo) })) as string
    const { error } = await admin.auth.admin.updateUserById(id, { password: pass })
    if (error) throw error
    if (hayCorreo) despues(rpc('srv_a_quien_avisar', { p_auth: id }).then((p) => p && enviar('cambiada', p as Para)))
    return {}
  },

  // Responde lo mismo exista o no la cuenta.
  async pedir_restablecimiento(d, ip) {
    exigirCorreo()
    const c = correo(d.correo)
    if (!c) throw new Fallo('correo_no_valido')
    await limitar(`pedir:${ip}`, 10, 60)
    await limitar(`buzon:${c}`, 5, 60)
    despues(rpc('srv_pedir_restablecimiento', { p_correo: c }).then((p) => p && enviar('recuperar', p as Para)))
    return {}
  },

  async pedir_confirmacion(_d, _ip, req) {
    exigirCorreo()
    const yo = await quien(req)
    await limitar(`confirmar:${yo}`, 5, 60)
    const p = (await rpc('srv_pedir_confirmacion', { p_auth: yo })) as Para
    await limitar(`buzon:${p.correo}`, 5, 60)
    await mandar('confirmar', p)
    return {}
  },

  async confirmar_correo(d, ip, req) {
    await limitar(`codigo:${ip}`, 30, 15)
    await rpc('srv_confirmar_correo', { p_auth: await quien(req), p_codigo: codigo(d.codigo) })
    return {}
  },

  // El Propietario le manda a su chofer el código que acaba de generar.
  async enviar_codigo(d, _ip, req) {
    exigirCorreo()
    const tipo = d.tipo === 'activacion' || d.tipo === 'restablecimiento' ? d.tipo : null
    if (!tipo || !/^[0-9a-f-]{36}$/i.test(texto(d.perfil))) throw new Fallo('datos_no_validos')
    const p = (await rpc('srv_codigo_para_enviar', { p_auth: await quien(req), p_perfil: texto(d.perfil), p_tipo: tipo })) as Para & { empresa_id: string }
    await limitar(`empresa:${p.empresa_id}`, 40, 1440)
    await limitar(`buzon:${p.correo}`, 5, 60)
    await mandar(tipo, p)
    return {}
  },
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors })
  const responder = (cuerpo: unknown, status = 200) => Response.json(cuerpo, { status, headers: cors })
  try {
    const d = await req.json().catch(() => null)
    const accion = d && typeof d === 'object' && Object.hasOwn(acciones, d.accion) ? acciones[d.accion] : null
    if (!accion) return responder({ error: 'accion_no_valida' }, 400)
    const ip = (req.headers.get('x-forwarded-for') ?? '').split(',')[0].trim() || 'desconocida'
    return responder(await accion(d, ip, req))
  } catch (e) {
    if (e instanceof Fallo) return responder({ error: e.message }, 400)
    console.error(e instanceof Error ? e.message : JSON.stringify(e))
    return responder({ error: 'interno' }, 500)
  }
})
