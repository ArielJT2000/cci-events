const jwt = require("jsonwebtoken");
const {GoogleAuth} = require("google-auth-library");
const logger = require("firebase-functions/logger");

const ISSUER_ID = "3388000000023228389";
const CLASS_SUFFIX = "cciEventos";
const CLASS_ID = `${ISSUER_ID}.${CLASS_SUFFIX}`;
const WALLET_SCOPE = "https://www.googleapis.com/auth/wallet_object.issuer";
const CLASS_URL =
  "https://walletobjects.googleapis.com/walletobjects/v1/eventTicketClass";
const OBJECT_URL =
  "https://walletobjects.googleapis.com/walletobjects/v1/eventTicketObject";

/**
 * @param {string} raw Secret JSON (service account) o "NONE".
 * @return {object|null}
 */
function parseServiceAccount(raw) {
  const value = String(raw || "").trim();
  if (!value || value === "NONE") return null;
  try {
    const json = JSON.parse(value);
    if (!json.client_email || !json.private_key) return null;
    return json;
  } catch (error) {
    logger.warn("GOOGLE_WALLET_SA_JSON inválido", error);
    return null;
  }
}

/**
 * En demo/producción la clase debe salir de "draft".
 * underReview → en demo suele quedar usable de inmediato.
 */
async function ensureClassReady(client) {
  const getRes = await client.request({
    url: `${CLASS_URL}/${CLASS_ID}`,
    method: "GET",
    validateStatus: () => true,
  });
  if (getRes.status !== 200) {
    throw new Error(
      `Clase ${CLASS_ID} no encontrada (${getRes.status}).`,
    );
  }
  const status = String(getRes.data?.reviewStatus || "").toLowerCase();
  if (status === "approved" || status === "underreview") {
    return status;
  }
  const patch = await client.request({
    url: `${CLASS_URL}/${CLASS_ID}`,
    method: "PATCH",
    data: {reviewStatus: "underReview"},
    validateStatus: () => true,
  });
  if (patch.status >= 300) {
    throw new Error(
      `No se pudo publicar la clase (${patch.status}): ${
        patch.data?.error?.message || "error"
      }`,
    );
  }
  return String(patch.data?.reviewStatus || "underReview").toLowerCase();
}

/**
 * Crea (o actualiza) el EventTicketObject y devuelve URL "Add to Google Wallet".
 * @return {Promise<string|null>}
 */
async function buildGoogleWalletSaveUrl({
  serviceAccountJson,
  name,
  eventName,
  token,
  qrPayload,
  location,
  startsAt,
  durationDays,
}) {
  const credentials = parseServiceAccount(serviceAccountJson);
  if (!credentials) return null;

  const safeToken = String(token || "").replace(/[^A-Za-z0-9_-]/g, "");
  if (!safeToken) return null;

  const objectId = `${ISSUER_ID}.${safeToken}`;
  const qr = qrPayload || `cci://pase/${safeToken}`;
  const holder = String(name || "").trim() || "Participante";
  const eventTitle = String(eventName || "CCI Eventos").trim();

  // Máx. ~2 textModules entre class+object; dejamos uno útil.
  const textModulesData = [
    {
      header: "Código",
      body: formatTokenLabel(safeToken),
      id: "code",
    },
  ];
  const dateLabel = startsAt ? formatStartsAt(startsAt, durationDays) : null;
  if (dateLabel) {
    textModulesData.push({
      header: "Fecha",
      body: dateLabel,
      id: "date",
    });
  } else if (location) {
    textModulesData.push({
      header: "Lugar",
      body: String(location).slice(0, 80),
      id: "venue",
    });
  }

  const eventTicketObject = {
    id: objectId,
    classId: CLASS_ID,
    state: "ACTIVE",
    textModulesData,
    barcode: {
      type: "QR_CODE",
      value: qr,
      alternateText: "Activo",
    },
    ticketHolderName: holder,
    ticketNumber: safeToken,
  };

  let objectSynced = false;
  try {
    const auth = new GoogleAuth({
      credentials,
      scopes: [WALLET_SCOPE],
    });
    const client = await auth.getClient();
    await ensureClassReady(client);

    const getRes = await client.request({
      url: `${OBJECT_URL}/${objectId}`,
      method: "GET",
      validateStatus: () => true,
    });

    if (getRes.status === 200) {
      const put = await client.request({
        url: `${OBJECT_URL}/${objectId}`,
        method: "PUT",
        data: eventTicketObject,
        validateStatus: () => true,
      });
      objectSynced = put.status < 300;
      if (!objectSynced) {
        logger.warn("Google Wallet PUT object failed", {
          status: put.status,
          message: put.data?.error?.message,
        });
      }
    } else {
      const post = await client.request({
        url: OBJECT_URL,
        method: "POST",
        data: eventTicketObject,
        validateStatus: () => true,
      });
      objectSynced = post.status < 300;
      if (!objectSynced) {
        logger.warn("Google Wallet POST object failed", {
          status: post.status,
          message: post.data?.error?.message,
        });
      }
    }
  } catch (error) {
    logger.warn(
      "Google Wallet object API falló; se intenta JWT con objeto embebido",
      error?.message || error,
    );
  }

  const claims = {
    iss: credentials.client_email,
    aud: "google",
    typ: "savetowallet",
    iat: Math.floor(Date.now() / 1000),
    origins: [
      "https://cci-event.web.app",
      "https://cci-event.firebaseapp.com",
    ],
    payload: {
      // Si el objeto ya existe en REST, JWT “flaco”; si no, incluye el objeto.
      eventTicketObjects: objectSynced
        ? [{id: objectId}]
        : [eventTicketObject],
    },
  };

  const signed = jwt.sign(claims, credentials.private_key, {
    algorithm: "RS256",
  });
  return `https://pay.google.com/gp/v/save/${signed}`;
}

function formatTokenLabel(token) {
  if (token.length !== 10) return token;
  return `${token.slice(0, 5)}-${token.slice(5)}`;
}

function formatStartsAt(raw, durationDays) {
  const date = new Date(raw);
  if (Number.isNaN(date.getTime())) return null;
  const months = [
    "ENE", "FEB", "MAR", "ABR", "MAY", "JUN",
    "JUL", "AGO", "SEP", "OCT", "NOV", "DIC",
  ];
  const day = String(date.getUTCDate()).padStart(2, "0");
  const month = months[date.getUTCMonth()];
  const year = date.getUTCFullYear();
  const base = `${day} ${month} ${year}`;
  if (durationDays > 1) return `${base} · ${durationDays} días`;
  return base;
}

function objectIdForToken(token) {
  const safeToken = String(token || "").replace(/[^A-Za-z0-9_-]/g, "");
  if (!safeToken) return null;
  return `${ISSUER_ID}.${safeToken}`;
}

async function getWalletClient(serviceAccountJson) {
  const credentials = parseServiceAccount(serviceAccountJson);
  if (!credentials) return null;
  const auth = new GoogleAuth({
    credentials,
    scopes: [WALLET_SCOPE],
  });
  const client = await auth.getClient();
  return {client, credentials};
}

/**
 * Tras check-in: 1 día o último día → COMPLETED; multi-día → No activo.
 */
async function updateWalletAfterCheckIn({
  serviceAccountJson,
  token,
  durationDays = 1,
  day = 1,
}) {
  const objectId = objectIdForToken(token);
  if (!objectId) return {ok: false, reason: "bad_token"};

  const auth = await getWalletClient(serviceAccountJson);
  if (!auth) return {ok: false, reason: "no_sa"};

  const days = Math.max(1, Number(durationDays) || 1);
  const dayNumber = Math.max(1, Number(day) || 1);
  const complete = days <= 1 || dayNumber >= days;

  const current = await auth.client.request({
    url: `${OBJECT_URL}/${objectId}`,
    method: "GET",
    validateStatus: () => true,
  });
  if (current.status !== 200) {
    return {ok: false, status: current.status, reason: "not_found"};
  }

  const barcode = {
    ...(current.data.barcode || {}),
    type: "QR_CODE",
    alternateText: "No activo",
  };
  const patch = {
    barcode,
    state: complete ? "COMPLETED" : "ACTIVE",
  };

  const res = await auth.client.request({
    url: `${OBJECT_URL}/${objectId}`,
    method: "PATCH",
    data: patch,
    validateStatus: () => true,
  });
  if (res.status >= 300) {
    logger.warn("Google Wallet check-in PATCH failed", {
      status: res.status,
      message: res.data?.error?.message,
      objectId,
    });
    return {ok: false, status: res.status};
  }
  return {ok: true, state: patch.state, alternateText: "No activo"};
}

async function patchBarcodeState(auth, objectId, {state, alternateText}) {
  const current = await auth.client.request({
    url: `${OBJECT_URL}/${objectId}`,
    method: "GET",
    validateStatus: () => true,
  });
  if (current.status !== 200) {
    return {ok: false, status: current.status, reason: "not_found"};
  }
  const barcode = {
    ...(current.data.barcode || {}),
    type: "QR_CODE",
    alternateText,
  };
  const res = await auth.client.request({
    url: `${OBJECT_URL}/${objectId}`,
    method: "PATCH",
    data: {state, barcode},
    validateStatus: () => true,
  });
  if (res.status >= 300) {
    return {ok: false, status: res.status};
  }
  return {ok: true};
}

/** Reactiva pases multi-día a las 6am (Activo). */
async function reactivateWalletPass({serviceAccountJson, token}) {
  const objectId = objectIdForToken(token);
  if (!objectId) return {ok: false, reason: "bad_token"};
  const auth = await getWalletClient(serviceAccountJson);
  if (!auth) return {ok: false, reason: "no_sa"};
  const result = await patchBarcodeState(auth, objectId, {
    state: "ACTIVE",
    alternateText: "Activo",
  });
  if (!result.ok) {
    logger.warn("Google Wallet reactivate failed", {objectId, ...result});
  }
  return result;
}

/** Expira / completa el pase cuando el evento terminó. */
async function expireWalletPass({serviceAccountJson, token}) {
  const objectId = objectIdForToken(token);
  if (!objectId) return {ok: false, reason: "bad_token"};
  const auth = await getWalletClient(serviceAccountJson);
  if (!auth) return {ok: false, reason: "no_sa"};
  const result = await patchBarcodeState(auth, objectId, {
    state: "EXPIRED",
    alternateText: "No activo",
  });
  if (!result.ok) {
    logger.warn("Google Wallet expire failed", {objectId, ...result});
  }
  return result;
}

module.exports = {
  buildGoogleWalletSaveUrl,
  updateWalletAfterCheckIn,
  reactivateWalletPass,
  expireWalletPass,
  ISSUER_ID,
  CLASS_ID,
};
