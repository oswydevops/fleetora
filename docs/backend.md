# Backend de Fleetora

Proyecto de Supabase: `fleetora` (`dwytvietzbedubiltzch`, us-east-1, plan gratuito).
La app habla directamente con Supabase; no hay servidor aparte.

## Decisiones
- **Aislamiento:** cada empresa ve solo lo suyo y cada chofer solo sus viajes. Lo impone la base de datos (RLS).
- **Precio del viaje:** en `viajes_precio`, que solo lee el Propietario.
- **Estados de un viaje:** solo cambian con `asignar_viaje` y `accion_viaje`. Repetir una acción no falla,
  para poder reenviarla cuando el teléfono recupera la señal.
- **Cuentas:** teléfono o correo, códigos de activación (7 días) y de restablecimiento (24 h). Sin SMS.
- **Correo:** sale de fleetoratrucks@gmail.com por Gmail, desde Supabase. (Mailtrap se descartó: no puede enviar desde una dirección de Gmail.)
- **Avisos:** se guardan en `notificaciones` (tipo + datos, la app los traduce) y de ahí sale el push. Se borran a los 90 días.
- **Fotos:** bucket privado `archivos`, máximo 5 MB, en `<empresa>/perfiles/<perfil>/` y `<empresa>/viajes/<viaje>/`.
- **Claves secretas:** solo en el panel de Supabase, nunca en la app ni en el repositorio.

## Cómo está hecho en la app
- `lib/datos/servidor.dart`: lo único que conoce las librerías de Supabase.
- `lib/datos/cuentas_nube.dart`: cuentas. El alta, el inicio de sesión y los códigos pasan por la función
  `supabase/functions/cuentas`; todo eso necesita conexión.
- `lib/datos/nube.dart`: cada cambio se ve al momento y entra en una cola guardada en el teléfono, que se envía
  en orden. Después se descargan los datos: el servidor manda siempre. Si rechaza un cambio, se avisa y se deshace.
- Escucha los cambios en tiempo real y, por si se pierde alguno, vuelve a mirar cada 5 minutos.
- Demostración sin servidor (TransCaribe): `flutter run --dart-define=DEMO=true`.

## Correos
Los envía la función `cuentas` (`correo.ts`) en el idioma de cada persona. Llevan códigos, no enlaces.
- Confirmar el correo (1 hora), recuperar la contraseña (1 hora), código que da la empresa y aviso de contraseña cambiada.
- Solo un correo **confirmado** sirve para recuperar la contraseña: una dirección mal escrita no da acceso a otro.
- El Propietario tiene que confirmar el suyo antes de enviar correos a sus choferes. Máximo 40 al día por empresa.

Secretos (Edge Functions > Secrets):
| Nombre | Qué es |
|---|---|
| `GMAIL_CLAVE` | Contraseña de aplicación de `fleetoratrucks@gmail.com` (16 letras; exige la verificación en dos pasos) |

Se envían por `smtp.gmail.com:465` (Supabase bloquea el 25 y el 587). Sin la clave, la app dice que el envío no está disponible.
Gmail admite unos 500 al día. Si se cambia la contraseña de la cuenta, Google anula la clave y hay que crear otra.
Con un dominio propio se podría pasar a un servicio de envío; solo cambia `correo.ts`.

## Push
Supabase decide y manda; Firebase solo entrega en el teléfono.
1. Al crearse un aviso, la base llama a la función `avisos` (sin datos ni claves). Un repaso cada 5 minutos repite lo que falló,
   hasta 5 intentos y 6 horas. El estado del envío está en `privado.envios`.
2. La función manda un texto corto en el idioma de la persona, solo con el código del viaje.
3. Cada teléfono queda atado a su sesión: al cerrarla, cambiar la contraseña o desactivar la cuenta deja de recibir.

La campana de la app muestra los 100 últimos avisos, llegue o no el push.

Para activarlo:
- `android/app/google-services.json`: se descarga de Firebase (app Android `com.fleetora.fleetora`). Sin él, la app compila sin push.
- Secreto `FIREBASE_CUENTA` en Supabase: el JSON entero de una cuenta de servicio. **Ese archivo es una clave: nunca en el repositorio.**

## APK para repartir
`flutter build apk --release` deja `build/app/outputs/flutter-apk/fleetora-beta.apk`, firmado con la clave propia:
`android/fleetora.jks` y `android/key.properties` (contraseña). No van a Git: **hay que guardar una copia fuera del ordenador**.
Sin esa clave no se pueden publicar actualizaciones de la app ya instalada.

## Etapas
1. Base de datos y permisos — hecha.
2. Cuentas y datos en la app, con copia local para trabajar sin conexión — hecha.
3. Correos desde fleetoratrucks@gmail.com — hechos; Gmail acepta los envíos (30/12/2026).
4. Push con Firebase (Android) — funciona en el emulador (30/12/2026, hora UTC); falta probarlo en un móvil y con internet de Cuba.
5. Prueba completa en un móvil real, también con internet de Cuba y sin VPN.

Fuera de estas etapas: ubicación en vivo y push en iPhone.

## Probar los permisos
Ejecutar `supabase/tests/permisos.sql` en el editor SQL. No deja datos.
