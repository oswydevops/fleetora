// Los correos de Fleetora. Salen de verdad desde su cuenta de Gmail (unos 500 al día como máximo).
// Secreto (panel de Supabase > Edge Functions > Secrets):
//   GMAIL_CLAVE  "contraseña de aplicación" de 16 letras de esa cuenta. No es la contraseña normal.
import nodemailer from 'npm:nodemailer@11.4.1'

const cuenta = 'fleetoratrucks@gmail.com'
const clave = Deno.env.get('GMAIL_CLAVE')?.replace(/\s/g, '')

export const hayCorreo = Boolean(clave)

export type Para = { nombre: string; idioma: string; correo: string; codigo?: string; empresa?: string }
export type Tipo = 'confirmar' | 'recuperar' | 'activacion' | 'restablecimiento' | 'cambiada'

// {n} nombre, {e} empresa. [asunto, texto, nota]
const textos: Record<string, Record<Tipo | 'saludo', string[]>> = {
  es: {
    saludo: ['Hola, {n}:'],
    confirmar: ['Confirma tu correo', 'Escribe este código en Fleetora para confirmar tu correo:', 'Vale 1 hora. Si no lo pediste tú, ignora este mensaje.'],
    recuperar: ['Tu código para cambiar la contraseña', 'Escribe este código en Fleetora para crear una contraseña nueva:', 'Vale 1 hora y una sola vez. Si no lo pediste tú, ignora este mensaje: tu contraseña no cambia.'],
    activacion: ['{e} te invita a Fleetora', '{e} te ha dado de alta como chofer. Abre la app Fleetora, toca «Tengo un código de activación» y escribe:', 'Vale una sola vez y vence a los 7 días de crearse.'],
    restablecimiento: ['Tu código para cambiar la contraseña', '{e} te envía este código para crear una contraseña nueva. En «¿Olvidaste tu contraseña?» elige «Tengo un código»:', 'Vale una sola vez y vence a las 24 horas de crearse.'],
    cambiada: ['Tu contraseña cambió', 'La contraseña de tu cuenta de Fleetora se acaba de cambiar y se cerraron las sesiones abiertas.', 'Si no fuiste tú, responde a este correo cuanto antes.'],
  },
  en: {
    saludo: ['Hi {n},'],
    confirmar: ['Confirm your email', 'Enter this code in Fleetora to confirm your email:', 'Valid for 1 hour. If you did not ask for it, ignore this message.'],
    recuperar: ['Your code to change your password', 'Enter this code in Fleetora to create a new password:', 'Valid for 1 hour, once. If you did not ask for it, ignore this message: your password stays the same.'],
    activacion: ['{e} invites you to Fleetora', '{e} has added you as a driver. Open the Fleetora app, tap “I have an activation code” and enter:', 'Valid once. It expires 7 days after it was created.'],
    restablecimiento: ['Your code to change your password', '{e} sends you this code to create a new password. Under “Forgot your password?” choose “I have a code”:', 'Valid once. It expires 24 hours after it was created.'],
    cambiada: ['Your password was changed', 'The password of your Fleetora account was just changed and all open sessions were closed.', 'If it was not you, reply to this email as soon as possible.'],
  },
  fr: {
    saludo: ['Bonjour {n},'],
    confirmar: ['Confirmez votre e-mail', 'Saisissez ce code dans Fleetora pour confirmer votre e-mail :', "Valable 1 heure. Si vous ne l'avez pas demandé, ignorez ce message."],
    recuperar: ['Votre code pour changer le mot de passe', 'Saisissez ce code dans Fleetora pour créer un nouveau mot de passe :', "Valable 1 heure, une seule fois. Si vous ne l'avez pas demandé, ignorez ce message : votre mot de passe ne change pas."],
    activacion: ['{e} vous invite sur Fleetora', "{e} vous a ajouté comme chauffeur. Ouvrez l'application Fleetora, touchez « J'ai un code d'activation » et saisissez :", 'Valable une seule fois. Il expire 7 jours après sa création.'],
    restablecimiento: ['Votre code pour changer le mot de passe', "{e} vous envoie ce code pour créer un nouveau mot de passe. Dans « Mot de passe oublié ? », choisissez « J'ai un code » :", 'Valable une seule fois. Il expire 24 heures après sa création.'],
    cambiada: ['Votre mot de passe a changé', "Le mot de passe de votre compte Fleetora vient d'être changé et les sessions ouvertes ont été fermées.", "Si ce n'était pas vous, répondez à cet e-mail au plus vite."],
  },
}

// Los nombres los escribe la gente: sin saltos de línea ni nada que parezca un enlace.
const limpio = (t: string) => t.replace(/[\r\n\t]+/g, ' ').replace(/https?:\/\/|www\./gi, '').replace(/[/<>]/g, ' ').replace(/\.(?=[a-z]{2})/gi, '. ').replace(/ +/g, ' ').trim().slice(0, 60)
const html = (t: string) => t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')

export function componer(tipo: Tipo, p: Para) {
  const t = textos[p.idioma] ?? textos.es
  const poner = (x: string) => x.replaceAll('{n}', () => limpio(p.nombre)).replaceAll('{e}', () => limpio(p.empresa ?? ''))
  const saludo = poner(t.saludo[0]), [asunto, cuerpo, nota] = t[tipo].map(poner)
  const codigo = p.codigo ? `${p.codigo.slice(0, 3)}-${p.codigo.slice(3)}` : ''
  return {
    subject: asunto,
    text: [saludo, cuerpo, codigo, nota, 'Fleetora'].filter(Boolean).join('\n\n'),
    html: `<!doctype html><html lang="${p.idioma}"><body style="margin:0;background:#f2f2f4;font-family:Arial,Helvetica,sans-serif;color:#1c1c1e">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:24px 12px">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:480px;background:#ffffff;border-radius:16px">
<tr><td style="background:#141416;border-radius:16px 16px 0 0;padding:20px 28px;color:#ff6b2c;font-size:18px;font-weight:bold;letter-spacing:4px">FLEETORA</td></tr>
<tr><td style="padding:28px;font-size:16px;line-height:24px">
<p style="margin:0 0 12px">${html(saludo)}</p><p style="margin:0 0 20px">${html(cuerpo)}</p>
${codigo ? `<p style="margin:0 0 20px;text-align:center;font-size:34px;line-height:44px;font-weight:bold;letter-spacing:6px;color:#c2410c">${codigo}</p>` : ''}
<p style="margin:0;font-size:14px;line-height:20px;color:#5c5c63">${html(nota)}</p>
</td></tr></table></td></tr></table></body></html>`,
  }
}

// Supabase bloquea los puertos 25 y 587; el 465 va cifrado desde el principio.
const gmail = nodemailer.createTransport({
  host: 'smtp.gmail.com', port: 465, secure: true, auth: { user: cuenta, pass: clave },
  connectionTimeout: 10000, greetingTimeout: 10000, socketTimeout: 15000,
})

// Un rechazo 4xx de Gmail es pasajero y ese correo no salió: se espera y se repite.
export async function enviar(tipo: Tipo, p: Para, esperas = [3000, 8000]): Promise<void> {
  try {
    await gmail.sendMail({ from: { name: 'Fleetora', address: cuenta }, to: { name: '', address: p.correo }, ...componer(tipo, p) })
  } catch (e) {
    const { code, responseCode } = e as { code?: string; responseCode?: number }
    if (responseCode && responseCode >= 400 && responseCode < 500 && esperas.length) {
      await new Promise((listo) => setTimeout(listo, esperas[0]))
      return enviar(tipo, p, esperas.slice(1))
    }
    // Sin la dirección ni el código: los registros no deben llevar datos personales.
    throw new Error(`gmail ${code ?? 'sin_codigo'} ${responseCode ?? ''}`)
  }
}
