const fs = require("fs");
const path = require("path");
const {PKPass} = require("passkit-generator");

const modelPath = path.join(__dirname, "pass-model.pass");

/**
 * Genera un .pkpass firmado. Devuelve null si faltan certificados.
 * Layout tipo referencia VIBE: logo CCI, nombre, ubicación, fecha, hora, QR.
 */
async function buildPkPassBuffer({
  name,
  eventName,
  token,
  qrPayload,
  durationDays,
  startsAt,
  location,
  passTypeId,
  teamId,
  signerCert,
  signerKey,
  wwdr,
  signerKeyPassphrase,
}) {
  const missing =
    !passTypeId ||
    passTypeId === "NONE" ||
    !teamId ||
    teamId === "NONE" ||
    !signerCert ||
    signerCert === "NONE" ||
    !signerKey ||
    signerKey === "NONE" ||
    !wwdr ||
    wwdr === "NONE";
  if (missing) {
    return null;
  }

  const label =
    token.length === 10 ? `${token.slice(0, 5)}-${token.slice(5)}` : token;
  const venue = String(location || "CCI San Pedro Sula").slice(0, 40);
  const {dateLabel, timeLabel} = formatEventWhen(startsAt);
  const daysNote =
    durationDays > 1
      ? `Válido ${durationDays} días · un ingreso por día. Código ${label}.`
      : `Presenta este pase en la entrada. Código ${label}.`;

  const pass = await PKPass.from(
    {
      model: modelPath,
      certificates: {
        wwdr,
        signerCert,
        signerKey,
        signerKeyPassphrase: signerKeyPassphrase || undefined,
      },
    },
    {
      serialNumber: token,
      description: `Pase · ${eventName}`,
      organizationName: "CCI Eventos",
      // logo.png lleva la marca; un espacio evita el texto al lado del logo.
      logoText: " ",
      passTypeIdentifier: passTypeId,
      teamIdentifier: teamId,
      foregroundColor: "rgb(255, 255, 255)",
      backgroundColor: "rgb(42, 42, 42)",
      labelColor: "rgb(180, 180, 180)",
    },
  );

  pass.type = "eventTicket";
  // Código manual solo en header; debajo del QR: Activo / No activo.
  pass.setBarcodes({
    message: qrPayload,
    format: "PKBarcodeFormatQR",
    messageEncoding: "iso-8859-1",
    altText: "Activo",
  });

  const expires = computePassExpiration(startsAt, durationDays);
  if (expires && typeof pass.setExpirationDate === "function") {
    pass.setExpirationDate(expires);
  } else if (expires) {
    pass.expirationDate = expires.toISOString();
  }

  const clear = (fields) => {
    while (fields.length) fields.pop();
  };
  clear(pass.headerFields);
  clear(pass.primaryFields);
  clear(pass.secondaryFields);
  clear(pass.auxiliaryFields);
  clear(pass.backFields);

  pass.headerFields.push({
    key: "code",
    label: "CÓDIGO",
    value: label,
  });

  pass.primaryFields.push({
    key: "guest",
    label: "NOMBRE",
    value: String(name || "Participante").slice(0, 50),
  });

  pass.secondaryFields.push({
    key: "event",
    label: "EVENTO",
    value: String(eventName || "CCI Eventos").slice(0, 36),
  });

  pass.auxiliaryFields.push({
    key: "date",
    label: "FECHA",
    value: dateLabel,
  });
  pass.auxiliaryFields.push({
    key: "start",
    label: "HORA",
    value: timeLabel,
  });

  pass.backFields.push({
    key: "codeBack",
    label: "Código de ingreso",
    value: label,
  });
  pass.backFields.push({
    key: "instructions",
    label: "Instrucciones",
    value: daysNote,
  });
  pass.backFields.push({
    key: "venue",
    label: "Lugar",
    value: venue,
  });

  return pass.getAsBuffer();
}

/**
 * Expira a las 6:00 America/Tegucigalpa del día siguiente al último día del evento.
 * @return {Date|null}
 */
function computePassExpiration(startsAt, durationDays) {
  const days = Math.max(1, Number(durationDays) || 1);
  const start = startsAt ? new Date(startsAt) : null;
  if (!start || Number.isNaN(start.getTime())) {
    return new Date(Date.now() + days * 24 * 60 * 60 * 1000);
  }
  // Honduras = UTC-6 sin DST: 06:00 local = 12:00 UTC.
  const y = start.getUTCFullYear();
  const m = start.getUTCMonth();
  const d = start.getUTCDate();
  return new Date(Date.UTC(y, m, d + days, 12, 0, 0));
}

function formatEventWhen(raw) {
  if (!raw) {
    return {dateLabel: "Por confirmar", timeLabel: "—"};
  }
  const date = new Date(raw);
  if (Number.isNaN(date.getTime())) {
    return {dateLabel: "Por confirmar", timeLabel: "—"};
  }
  const day = String(date.getDate()).padStart(2, "0");
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const year = String(date.getFullYear()).slice(-2);
  let hours = date.getHours();
  const minutes = String(date.getMinutes()).padStart(2, "0");
  const ampm = hours >= 12 ? "PM" : "AM";
  hours = hours % 12;
  if (hours === 0) hours = 12;
  const hourLabel = String(hours).padStart(2, "0");
  return {
    dateLabel: `${day}/${month}/${year}`,
    timeLabel: `${hourLabel}:${minutes} ${ampm}`,
  };
}

function readSecretPem(raw) {
  if (!raw) return null;
  return String(raw).replace(/\\n/g, "\n").trim();
}

function modelExists() {
  return fs.existsSync(path.join(modelPath, "pass.json"));
}

module.exports = {buildPkPassBuffer, readSecretPem, modelExists};
