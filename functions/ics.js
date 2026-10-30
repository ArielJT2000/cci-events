/**
 * Genera un .ics (calendario) para el evento del pase.
 */
function buildEventIcs({
  eventName,
  location,
  startsAt,
  durationDays = 1,
  description,
  uid,
}) {
  const days = Math.max(1, Math.min(30, Number(durationDays) || 1));
  const start = parseStart(startsAt) || startOfTodayUtc();
  const end = new Date(start.getTime());
  end.setUTCDate(end.getUTCDate() + days);

  const stamp = formatUtc(new Date());
  const dtStart = formatDateOnly(start);
  const dtEnd = formatDateOnly(end);
  const safeUid =
    String(uid || `cci-${Date.now()}`).replace(/[^a-zA-Z0-9@._-]/g, "") +
    "@ccisanpedrosula.org";

  const lines = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//CCI Eventos//ES",
    "CALSCALE:GREGORIAN",
    "METHOD:PUBLISH",
    "BEGIN:VEVENT",
    `UID:${safeUid}`,
    `DTSTAMP:${stamp}`,
    `DTSTART;VALUE=DATE:${dtStart}`,
    `DTEND;VALUE=DATE:${dtEnd}`,
    `SUMMARY:${escapeText(eventName || "CCI Eventos")}`,
    `DESCRIPTION:${escapeText(description || "Pase de ingreso CCI Eventos")}`,
    `LOCATION:${escapeText(location || "Centro Cristiano Internacional, San Pedro Sula")}`,
    "STATUS:CONFIRMED",
    "TRANSP:OPAQUE",
    "END:VEVENT",
    "END:VCALENDAR",
  ];

  return Buffer.from(lines.join("\r\n"), "utf8");
}

function parseStart(raw) {
  if (!raw) return null;
  const date = new Date(raw);
  if (Number.isNaN(date.getTime())) return null;
  return new Date(
    Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()),
  );
}

function startOfTodayUtc() {
  const now = new Date();
  return new Date(
    Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()),
  );
}

function formatDateOnly(date) {
  const y = date.getUTCFullYear();
  const m = String(date.getUTCMonth() + 1).padStart(2, "0");
  const d = String(date.getUTCDate()).padStart(2, "0");
  return `${y}${m}${d}`;
}

function formatUtc(date) {
  return date
    .toISOString()
    .replace(/[-:]/g, "")
    .replace(/\.\d{3}Z$/, "Z");
}

function escapeText(value) {
  return String(value || "")
    .replace(/\\/g, "\\\\")
    .replace(/;/g, "\\;")
    .replace(/,/g, "\\,")
    .replace(/\n/g, "\\n");
}

module.exports = {buildEventIcs};
