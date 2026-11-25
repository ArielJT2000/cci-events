/** Logo CCI gris oscuro. HTTPS público: Gmail bloquea data:image en correos. */
const LOGO_URL =
  "https://cci-event.web.app/brand/logo_email_gris.png?v=20261030b";
/** Botón oficial “Agregar a Google Wallet” (es-419). */
const GOOGLE_WALLET_BTN_URL =
  "https://cci-event.web.app/brand/add_to_google_wallet.png";
/** Botón “Agregar a Apple Wallet” (hosted; Gmail no usa data:image). */
const APPLE_WALLET_BTN_URL =
  "https://cci-event.web.app/brand/add_to_apple_wallet.png?v=20261125c";

/**
 * HTML del correo de pase — tema claro (Gmail) + logo gris oscuro.
 */
function buildPassEmailHtml({
  name,
  eventName,
  durationDays,
  pdfUrl,
  pkpassUrl,
  googleWalletUrl,
  smartWalletUrl,
  calendarUrl,
  tokenLabel,
  startsAtLabel,
  location,
  logoUrl,
}) {
  const firstName = String(name || "").trim().split(/\s+/)[0] || "amigo";
  const eventLine = [
    eventName,
    startsAtLabel,
    durationDays > 1 ? `${durationDays} días` : null,
  ]
    .filter(Boolean)
    .join(" · ");

  const daysHint =
    durationDays > 1
      ? " El mismo QR sirve cada día del evento."
      : " Presenta el QR en la entrada.";

  const calendarHref = calendarUrl || pdfUrl || "#";
  const downloadHref = pdfUrl || "#";
  // Solo HTTPS: Gmail/Apple Mail no muestran data:image (queda el ícono roto).
  const logoSrc = logoUrl || LOGO_URL;

  // CTA con badge nativo Apple; al abrir detecta iOS/Android y redirige.
  const walletHref = smartWalletUrl || pkpassUrl || googleWalletUrl || null;
  const appleBadge = walletHref
    ? `<a href="${escapeHtml(walletHref)}" style="display:inline-block;margin:0 0 8px 0;text-decoration:none;border:0;line-height:0;">
                  <img
                    src="${escapeHtml(APPLE_WALLET_BTN_URL)}"
                    width="180"
                    height="54"
                    alt="Agregar a Apple Wallet"
                    style="display:block;width:180px;height:auto;max-width:100%;border:0;outline:none;text-decoration:none;"
                  />
                </a>`
    : "";
  const googleBadge = googleWalletUrl
    ? `<a href="${escapeHtml(smartWalletUrl || googleWalletUrl)}" style="display:inline-block;margin:0 0 12px 0;text-decoration:none;border:0;line-height:0;">
                  <img
                    src="${escapeHtml(GOOGLE_WALLET_BTN_URL)}"
                    width="220"
                    height="29"
                    alt="Agregar a Google Wallet"
                    style="display:block;width:220px;height:auto;max-width:100%;border:0;outline:none;text-decoration:none;"
                  />
                </a>`
    : "";
  const walletButton = appleBadge || googleBadge
    ? `${appleBadge}${googleBadge}
                <p style="margin:0 0 16px;font-size:12px;color:#888888;line-height:1.4;">
                  En el teléfono se abre el Wallet de tu sistema.
                </p>`
    : "";

  return `<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <meta name="color-scheme" content="light" />
  <meta name="supported-color-schemes" content="light" />
  <title>Tu pase · ${escapeHtml(eventName)}</title>
</head>
<body style="margin:0;padding:0;background:#e8e8e8;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Helvetica,Arial,sans-serif;color:#222222;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#e8e8e8;padding:24px 12px;">
    <tr>
      <td align="center">
        <table role="presentation" width="100%" style="max-width:520px;background:#ffffff;border-radius:16px;overflow:hidden;">
          <tr>
            <td style="background:#f2f2f2;padding:32px 24px;text-align:center;">
              <img
                src="${escapeHtml(logoSrc)}"
                width="112"
                height="131"
                alt="CCI"
                style="display:block;margin:0 auto 14px;width:112px;height:auto;border:0;outline:none;text-decoration:none;"
              />
              <div style="font-size:13px;letter-spacing:2px;color:#222222;font-weight:700;">CCI EVENTOS</div>
              <div style="margin-top:10px;height:2px;width:48px;background:#ff6a00;margin-left:auto;margin-right:auto;"></div>
            </td>
          </tr>
          <tr>
            <td style="padding:28px 24px 10px;background:#ffffff;">
              <p style="margin:0 0 14px;font-size:18px;color:#111111;">Hola ${escapeHtml(firstName)},</p>
              <p style="margin:0 0 18px;font-size:15px;line-height:1.55;color:#444444;">
                Tu entrada para el evento
                <strong style="color:#111111;text-decoration:underline;">${escapeHtml(eventLine)}</strong>
                se adjunta a este correo electrónico.${escapeHtml(daysHint)}
              </p>
              <p style="margin:0 0 8px;font-size:13px;color:#666666;">
                Código manual:
                <strong style="color:#111111;letter-spacing:1px;">${escapeHtml(tokenLabel)}</strong>
              </p>
              ${
                location
                  ? `<p style="margin:0 0 22px;font-size:13px;color:#666666;">📍 ${escapeHtml(location)}</p>`
                  : `<div style="height:14px;"></div>`
              }
              <div style="text-align:center;padding:4px 0 8px;">
                ${walletButton}
              </div>
              <div style="text-align:center;padding:0 0 18px;">
                <a href="${escapeHtml(calendarHref)}" style="display:inline-block;padding:13px 22px;background:#1a73e8;border-radius:999px;color:#ffffff;text-decoration:none;font-size:14px;font-weight:700;margin:0 6px 10px 0;">
                  Agregar al Calendario
                </a>
              </div>
              <p style="margin:0 0 6px;font-size:12px;line-height:1.45;color:#777777;text-align:center;">
                Si no puedes abrir el adjunto,
                <a href="${escapeHtml(downloadHref)}" style="color:#111111;text-decoration:underline;">Descargar PDF</a>
                o el archivo <strong style="color:#111111;">event.ics</strong> para el calendario.
              </p>
            </td>
          </tr>
          <tr>
            <td style="padding:18px 24px 24px;background:#f7f7f7;border-top:1px solid #e5e5e5;">
              <p style="margin:0;font-size:12px;color:#777777;text-align:center;">
                CCI Eventos · Centro Cristiano Internacional · San Pedro Sula
              </p>
              <p style="margin:8px 0 0;font-size:11px;color:#999999;text-align:center;">
                eventos@ccisanpedrosula.org
              </p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>`;
}

function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function tokenLabel(token) {
  const value = String(token || "");
  if (value.length !== 10) return value;
  return `${value.slice(0, 5)}-${value.slice(5)}`;
}

function formatStartsAtLabel(raw) {
  if (!raw) return null;
  const date = new Date(raw);
  if (Number.isNaN(date.getTime())) return null;
  const months = [
    "ENE",
    "FEB",
    "MAR",
    "ABR",
    "MAY",
    "JUN",
    "JUL",
    "AGO",
    "SEP",
    "OCT",
    "NOV",
    "DIC",
  ];
  const day = String(date.getUTCDate()).padStart(2, "0");
  const month = months[date.getUTCMonth()];
  const year = date.getUTCFullYear();
  return `${day} ${month} ${year}`;
}

module.exports = {buildPassEmailHtml, tokenLabel, formatStartsAtLabel, LOGO_URL};
