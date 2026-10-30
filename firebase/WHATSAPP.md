# Envío automático por WhatsApp (legacy)

> **Canal actual:** correo + Apple Wallet. Ver [`EMAIL_WALLET.md`](EMAIL_WALLET.md).
> Esta guía queda por si reactivas `sendPassWhatsApp`.

Apple y Android no permiten que una app envíe WhatsApp en silencio.
Por eso existía **WhatsApp Cloud API (Meta)** desde Firebase Functions.

## Requisitos

1. Proyecto Firebase `cci-event` en plan **Blaze** (Functions + Storage).
2. Cuenta **Meta Business** con WhatsApp Business API.
3. Token permanente y **Phone number ID**.

## Configurar secretos

```bash
firebase functions:secrets:set WHATSAPP_TOKEN
firebase functions:secrets:set WHATSAPP_PHONE_NUMBER_ID
```

## Desplegar

```bash
cd functions && npm install && cd ..
firebase deploy --only functions,storage
```

## Nota sobre el primer mensaje

Si la persona nunca te escribió, Meta exige una **plantilla aprobada**.
El envío con PDF directo funciona dentro de la ventana de 24 horas
o con una plantilla de documento/media aprobada.
