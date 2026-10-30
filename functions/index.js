const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {defineSecret} = require("firebase-functions/params");
const {getStorage} = require("firebase-admin/storage");
const {initializeApp} = require("firebase-admin/app");
const logger = require("firebase-functions/logger");
const {buildPassEmailHtml, tokenLabel, formatStartsAtLabel} = require(
  "./email_template",
);
const {buildEventIcs} = require("./ics");
const {buildPkPassBuffer, readSecretPem} = require("./pkpass");
const {buildGoogleWalletSaveUrl} = require("./google_wallet");

initializeApp();

/**
 * Solo personal con email/contraseña (no anónimo).
 * @param {import("firebase-functions/v2/https").CallableRequest} request
 */
function requireStaffAuth(request) {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Debes iniciar sesión.");
  }
  const provider = request.auth.token?.firebase?.sign_in_provider;
  if (provider !== "password") {
    throw new HttpsError(
      "permission-denied",
      "Se requiere una cuenta de personal (email/contraseña).",
    );
  }
}

const whatsappToken = defineSecret("WHATSAPP_TOKEN");
const whatsappPhoneNumberId = defineSecret("WHATSAPP_PHONE_NUMBER_ID");

const resendApiKey = defineSecret("RESEND_API_KEY");
const resendFrom = defineSecret("RESEND_FROM");
const applePassTypeId = defineSecret("APPLE_PASS_TYPE_ID");
const appleTeamId = defineSecret("APPLE_TEAM_ID");
const applePassCert = defineSecret("APPLE_PASS_CERT");
const applePassKey = defineSecret("APPLE_PASS_KEY");
const appleWwdr = defineSecret("APPLE_WWDR");
const applePassKeyPassphrase = defineSecret("APPLE_PASS_KEY_PASSPHRASE");
const googleWalletSaJson = defineSecret("GOOGLE_WALLET_SA_JSON");

/**
 * Legacy: PDF por WhatsApp Cloud API.
 */
exports.sendPassWhatsApp = onCall(
  {
    region: "us-central1",
    secrets: [whatsappToken, whatsappPhoneNumberId],
  },
  async (request) => {
    requireStaffAuth(request);

    const token = whatsappToken.value();
    const phoneNumberId = whatsappPhoneNumberId.value();
    if (!token || !phoneNumberId) {
      throw new HttpsError(
        "failed-precondition",
        "WhatsApp Business no está configurado. Faltan WHATSAPP_TOKEN o WHATSAPP_PHONE_NUMBER_ID.",
      );
    }

    const phone = String(request.data?.phone || "").replace(/\D/g, "");
    const pdfUrl = String(request.data?.pdfUrl || "").trim();
    const caption = String(request.data?.caption || "").trim();
    const fileName = String(request.data?.fileName || "pase.pdf").trim();

    if (phone.length < 8 || phone.length > 15) {
      throw new HttpsError("invalid-argument", "El celular no es válido.");
    }
    if (!pdfUrl.startsWith("https://")) {
      throw new HttpsError("invalid-argument", "La URL del PDF no es válida.");
    }

    const payload = {
      messaging_product: "whatsapp",
      to: phone,
      type: "document",
      document: {
        link: pdfUrl,
        filename: fileName,
        caption: caption.slice(0, 1024),
      },
    };

    const response = await fetch(
      `https://graph.facebook.com/v21.0/${phoneNumberId}/messages`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(payload),
      },
    );

    const body = await response.json().catch(() => ({}));
    if (!response.ok) {
      logger.error("WhatsApp API error", {status: response.status, body});
      const detail =
        body?.error?.message ||
        "Meta rechazó el envío. Revisa el token, el número y la plantilla/ventana de 24h.";
      throw new HttpsError("internal", detail);
    }

    return {
      ok: true,
      messageId: body?.messages?.[0]?.id || null,
    };
  },
);

/**
 * Envía el pase por correo (Resend) con PDF, Apple Wallet (.pkpass) y
 * enlace "Agregar a Google Wallet" (JWT).
 *
 * Secretos:
 *   RESEND_API_KEY, RESEND_FROM
 *   APPLE_PASS_TYPE_ID, APPLE_TEAM_ID, APPLE_PASS_CERT, APPLE_PASS_KEY, APPLE_WWDR
 *   APPLE_PASS_KEY_PASSPHRASE (opcional)
 *   GOOGLE_WALLET_SA_JSON (JSON de la service account emisora)
 */
exports.sendPassEmail = onCall(
  {
    region: "us-central1",
    secrets: [
      resendApiKey,
      resendFrom,
      applePassTypeId,
      appleTeamId,
      applePassCert,
      applePassKey,
      appleWwdr,
      applePassKeyPassphrase,
      googleWalletSaJson,
    ],
    timeoutSeconds: 60,
    memory: "512MiB",
  },
  async (request) => {
    requireStaffAuth(request);

    const apiKey = resendApiKey.value();
    const from = resendFrom.value();
    if (!apiKey || !from) {
      throw new HttpsError(
        "failed-precondition",
        "Correo no configurado. Faltan RESEND_API_KEY o RESEND_FROM. Ver firebase/EMAIL_WALLET.md.",
      );
    }

    const email = String(request.data?.email || "").trim().toLowerCase();
    const name = String(request.data?.name || "").trim();
    const token = String(request.data?.token || "").trim().toUpperCase();
    const qrPayload = String(request.data?.qrPayload || "").trim();
    const pdfUrl = String(request.data?.pdfUrl || "").trim();
    const pdfBase64 = String(request.data?.pdfBase64 || "").trim();
    const eventName = String(request.data?.eventName || "CCI Eventos").trim();
    const durationDays = Number(request.data?.durationDays || 1) || 1;
    const startsAt = String(request.data?.startsAt || "").trim();
    const location = String(
      request.data?.location ||
        "Centro Cristiano Internacional, San Pedro Sula",
    ).trim();

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      throw new HttpsError("invalid-argument", "El correo no es válido.");
    }
    if (!name || token.length < 8) {
      throw new HttpsError("invalid-argument", "Faltan datos del pase.");
    }
    if (!pdfBase64 && !pdfUrl.startsWith("https://")) {
      throw new HttpsError(
        "invalid-argument",
        "Falta el PDF del pase (pdfBase64 o pdfUrl).",
      );
    }

    let pkpassUrl = null;
    let pkpassAttached = false;
    let pkpassBase64 = null;

    try {
      const pkpassBuffer = await buildPkPassBuffer({
        name,
        eventName,
        token,
        qrPayload: qrPayload || `cci://pase/${token}`,
        durationDays,
        startsAt: startsAt || null,
        location: "CCI San Pedro Sula",
        passTypeId: applePassTypeId.value(),
        teamId: appleTeamId.value(),
        signerCert: readSecretPem(applePassCert.value()),
        signerKey: readSecretPem(applePassKey.value()),
        wwdr: readSecretPem(appleWwdr.value()),
        signerKeyPassphrase: applePassKeyPassphrase.value() || undefined,
      });

      if (pkpassBuffer) {
        pkpassBase64 = pkpassBuffer.toString("base64");
        pkpassAttached = true;
        try {
          const fileName = `pase-${token}.pkpass`;
          const bucket = getStorage().bucket();
          const file = bucket.file(`passes/${fileName}`);
          await file.save(pkpassBuffer, {
            contentType: "application/vnd.apple.pkpass",
            metadata: {
              cacheControl: "private, max-age=3600",
              contentDisposition: `attachment; filename="${fileName}"`,
            },
          });
          const [signedUrl] = await file.getSignedUrl({
            action: "read",
            expires: Date.now() + 7 * 24 * 60 * 60 * 1000,
          });
          pkpassUrl = signedUrl;
        } catch (storageError) {
          logger.warn("pkpass Storage upload skipped", storageError);
        }
      } else {
        logger.warn("Apple Wallet omitido: faltan certificados o Pass Type ID.");
      }
    } catch (error) {
      logger.error("pkpass generation failed", error);
    }

    let googleWalletUrl = null;
    try {
      googleWalletUrl = await buildGoogleWalletSaveUrl({
        serviceAccountJson: googleWalletSaJson.value(),
        name,
        email,
        eventName,
        token,
        qrPayload: qrPayload || `cci://pase/${token}`,
        location,
        startsAt: startsAt || null,
        durationDays,
      });
      if (!googleWalletUrl) {
        logger.warn(
          "Google Wallet omitido: falta GOOGLE_WALLET_SA_JSON o token inválido.",
        );
      }
    } catch (error) {
      logger.error("Google Wallet save URL failed", error);
    }

    const icsBuffer = buildEventIcs({
      eventName,
      location,
      startsAt: startsAt || null,
      durationDays,
      description: `Pase CCI Eventos · código ${tokenLabel(token)}. Presenta el QR en la entrada.`,
      uid: `pase-${token}`,
    });
    const icsBase64 = icsBuffer.toString("base64");

    let calendarUrl = null;
    try {
      const icsName = `evento-${token}.ics`;
      const bucket = getStorage().bucket();
      const file = bucket.file(`passes/${icsName}`);
      await file.save(icsBuffer, {
        contentType: "text/calendar; charset=utf-8",
        metadata: {
          cacheControl: "private, max-age=3600",
          contentDisposition: `attachment; filename="event.ics"`,
        },
      });
      const [signedUrl] = await file.getSignedUrl({
        action: "read",
        expires: Date.now() + 30 * 24 * 60 * 60 * 1000,
      });
      calendarUrl = signedUrl;
    } catch (storageError) {
      logger.warn("ICS Storage upload skipped", storageError);
    }

    const html = buildPassEmailHtml({
      name,
      eventName,
      durationDays,
      pdfUrl: pdfUrl.startsWith("https://") ? pdfUrl : null,
      pkpassUrl,
      googleWalletUrl,
      calendarUrl,
      tokenLabel: tokenLabel(token),
      startsAtLabel: formatStartsAtLabel(startsAt),
      location,
      logoUrl:
        "https://cci-event.web.app/brand/logo_email_gris.png?v=20261030b",
    });

    const attachments = [];
    if (pdfBase64) {
      attachments.push({
        filename: `pase-${token}.pdf`,
        content: pdfBase64,
        content_type: "application/pdf",
      });
    }
    attachments.push({
      filename: "event.ics",
      content: icsBase64,
      content_type: "text/calendar",
    });
    if (pkpassAttached && pkpassBase64) {
      attachments.push({
        filename: `pase-${token}.pkpass`,
        content: pkpassBase64,
        content_type: "application/vnd.apple.pkpass",
      });
    }

    const mailPayload = {
      from,
      to: [email],
      subject: `Tu pase · ${eventName}`,
      html,
      attachments: attachments.length ? attachments : undefined,
    };

    const response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(mailPayload),
    });

    const body = await response.json().catch(() => ({}));
    if (!response.ok) {
      logger.error("Resend error", {status: response.status, body, to: email});
      const resendMessage = String(body?.message || "").toLowerCase();
      const testingOnly =
        resendMessage.includes("testing") ||
        resendMessage.includes("own email") ||
        resendMessage.includes("verify a domain");
      throw new HttpsError(
        "failed-precondition",
        testingOnly
          ? "Resend en modo prueba solo envía al correo de la cuenta. Verifica un dominio en resend.com/domains para mandar a cualquier dirección."
          : body?.message ||
            "Resend rechazó el envío. Revisa dominio y API key.",
      );
    }

    return {
      ok: true,
      emailId: body?.id || null,
      walletAttached: pkpassAttached,
      pkpassUrl,
      googleWalletUrl: googleWalletUrl ? true : false,
    };
  },
);
