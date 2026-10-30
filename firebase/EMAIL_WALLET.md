# Correo + Wallet (Apple / Google)

CCI Eventos envía el pase por **correo (Resend)** con PDF, enlace **Agregar a Google Wallet** (JWT) y, si hay certificados Apple, un **`.pkpass`**.

## Flujo

1. Al crear un registro, la app genera el PDF y llama a `sendPassEmail` (el PDF va en base64; Storage es opcional).
2. La function genera el enlace de Google Wallet (si hay `GOOGLE_WALLET_SA_JSON`) y el `.pkpass` (si hay certs Apple).
3. Resend manda el HTML y **adjunta PDF** (+ `.pkpass` si hay certificados).

Sin certificados Apple el correo **sí se envía** (PDF + Google Wallet). Apple Wallet se activa cuando configures los secretos Apple.

## Qué hacer ahora (mínimo para que el correo funcione)

1. Plan **Blaze** en Firebase (proyecto `cci-event`).
2. Cuenta en [resend.com](https://resend.com), verifica dominio y crea API key.
3. En la terminal del proyecto:

```bash
firebase functions:secrets:set RESEND_API_KEY
firebase functions:secrets:set RESEND_FROM
# ejemplo FROM: CCI Eventos <pases@tudominio.com>

# Placeholders Apple (correo funciona igual; Wallet después):
firebase functions:secrets:set APPLE_PASS_TYPE_ID
# valor: NONE
firebase functions:secrets:set APPLE_TEAM_ID
# valor: NONE
firebase functions:secrets:set APPLE_PASS_CERT
# valor: NONE
firebase functions:secrets:set APPLE_PASS_KEY
# valor: NONE
firebase functions:secrets:set APPLE_WWDR
# valor: NONE
firebase functions:secrets:set APPLE_PASS_KEY_PASSPHRASE
# valor: NONE

cd functions && npm install && cd ..
firebase deploy --only functions:sendPassEmail
```

4. Reinicia la app, registra una persona con correo real y revisa la bandeja.

## 1. Resend

1. Crea cuenta en [resend.com](https://resend.com).
2. Verifica tu dominio (ej. `cci.hn`) y crea un remitente `pases@tudominio.com`.
3. Crea un API Key.

```bash
firebase functions:secrets:set RESEND_API_KEY
firebase functions:secrets:set RESEND_FROM
# valor de FROM, ejemplo: CCI Eventos <pases@tudominio.com>
```

## 2. Apple Wallet (Pass Type ID)

Necesitas **Apple Developer Program** ($99/año).

1. En [developer.apple.com](https://developer.apple.com/account) → Certificates, Identifiers & Profiles.
2. **Identifiers** → + → **Pass Type IDs** → ej. `pass.com.cci.eventos`.
3. Crea un **Pass Type ID Certificate** (.cer) y exporta desde Keychain un `.p12` con clave privada.
4. Convierte a PEM:

```bash
# Certificado del pase
openssl pkcs12 -in Certificates.p12 -clcerts -nokeys -out signerCert.pem
# Clave privada (te pedirá la contraseña del .p12)
openssl pkcs12 -in Certificates.p12 -nocerts -out signerKey.pem -nodes
# WWDR (Apple Worldwide Developer Relations)
# Descarga G4 desde Apple y convierte si hace falta:
openssl x509 -inform der -in AppleWWDRCAG4.cer -out wwdr.pem
```

5. Guarda los secretos (puedes pegar el PEM completo; usa `\n` si hace falta):

```bash
firebase functions:secrets:set APPLE_PASS_TYPE_ID   # pass.com.cci.eventos
firebase functions:secrets:set APPLE_TEAM_ID        # 10 caracteres del Team ID
firebase functions:secrets:set APPLE_PASS_CERT      # contenido de signerCert.pem
firebase functions:secrets:set APPLE_PASS_KEY       # contenido de signerKey.pem
firebase functions:secrets:set APPLE_WWDR           # contenido de wwdr.pem
firebase functions:secrets:set APPLE_PASS_KEY_PASSPHRASE  # vacío o la frase si la clave va cifrada
```

Si aún no tienes certificados, pon el valor `NONE` en los secretos Apple para poder desplegar: el correo funcionará sin Apple Wallet.

## 3. Google Wallet (Event tickets)

1. En [Google Pay & Wallet Console](https://pay.google.com/business/console) crea el Issuer (demo OK).
2. Crea la clase de boleto: `cciEventos` (ID completo: `3388000000023228389.cciEventos`).
3. En Google Cloud (proyecto `CCI App`) habilita **Google Wallet API** y crea una **service account** con clave JSON.
4. En Wallet Console → **Usuarios**, invita el `client_email` de esa SA con rol Admin o Developer.
5. Guarda el secreto (JSON completo, una sola línea o archivo):

```bash
firebase functions:secrets:set GOOGLE_WALLET_SA_JSON --data-file=functions/.secrets/google-wallet-sa.json
```

El JSON local vive en `functions/.secrets/` (no se sube a git). El botón del correo apunta a `https://pay.google.com/gp/v/save/...`.

En modo demo, añade cuentas de prueba en Wallet Console → *Cuentas de prueba* para poder guardar el pase.

## 4. Deploy

```bash
cd functions
npm install
cd ..
firebase deploy --only functions:sendPassEmail
```

Asegúrate de que el bucket de Storage exista y que la cuenta de la function pueda firmar URLs (roles Storage Admin / Service Account Token Creator en proyectos nuevos suelen bastar).

## 5. Prueba

**Android / Google Wallet**

1. Registra una persona con un correo de prueba (cuenta añadida en Wallet Console si estás en demo).
2. En el mail toca **Agregar a Google Wallet**.
3. Debe abrirse pay.google.com y guardar el Event Ticket con el QR del pase.

**iPhone / Apple Wallet** (cuando haya certificados)

1. Abre el mail en Mail o Gmail.
2. Toca **Agregar a Apple Wallet** o el adjunto `.pkpass`.
3. Debe aparecer: *Safari / Mail quiere agregar 1 pase a Wallet*.

## Modelo del pase (Apple Wallet)

Plantilla e iconos en `functions/pass-model.pass/` (logo CCI **blanco**).

Campos visibles en Wallet (estilo referencia, sin butaca/fila):

- Logo CCI (sin texto “vibe”)
- EVENTO (nombre del evento)
- NOMBRE DEL CLIENTE
- UBICACIÓN → `CCI San Pedro Sula`
- FECHA / INICIO (desde `startsAt` del evento)
- QR abajo (`cci://pase/{TOKEN}`)

Sin certificados Apple el correo sigue funcionando; el `.pkpass` solo se genera cuando los secretos Apple dejan de ser `NONE`.

## Legacy WhatsApp

`sendPassWhatsApp` sigue en el código pero la app ya no lo usa. Detalle histórico en `WHATSAPP.md`.
