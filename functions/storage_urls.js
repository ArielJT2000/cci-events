const {randomUUID} = require("crypto");
const logger = require("firebase-functions/logger");

/**
 * Sube un archivo y devuelve URL de descarga Firebase (token en metadata).
 * Más fiable que getSignedUrl en Functions Gen2.
 */
async function saveWithDownloadUrl(file, buffer, {
  contentType,
  fileName,
  cacheControl = "private, max-age=3600",
}) {
  const token = randomUUID();
  await file.save(buffer, {
    contentType,
    resumable: false,
    metadata: {
      contentType,
      cacheControl,
      contentDisposition: fileName
        ? `attachment; filename="${fileName}"`
        : undefined,
      metadata: {
        firebaseStorageDownloadTokens: token,
      },
    },
  });

  const encoded = encodeURIComponent(file.name);
  const url =
    `https://firebasestorage.googleapis.com/v0/b/${file.bucket.name}` +
    `/o/${encoded}?alt=media&token=${token}`;
  return url;
}

/**
 * Intenta signed URL; si falla, download token; si falla, public URL.
 */
async function resolveReadableUrl(file, {
  contentType,
  fileName,
  buffer,
  ttlMs = 7 * 24 * 60 * 60 * 1000,
}) {
  if (buffer) {
    try {
      return await saveWithDownloadUrl(file, buffer, {contentType, fileName});
    } catch (error) {
      logger.warn("saveWithDownloadUrl failed", error);
      throw error;
    }
  }

  try {
    const [signedUrl] = await file.getSignedUrl({
      action: "read",
      expires: Date.now() + ttlMs,
    });
    return signedUrl;
  } catch (signError) {
    logger.warn("signed URL failed", signError);
    try {
      const [meta] = await file.getMetadata();
      let token = meta.metadata?.firebaseStorageDownloadTokens;
      if (!token) {
        token = randomUUID();
        await file.setMetadata({
          metadata: {firebaseStorageDownloadTokens: token},
        });
      } else if (String(token).includes(",")) {
        token = String(token).split(",")[0].trim();
      }
      const encoded = encodeURIComponent(file.name);
      return (
        `https://firebasestorage.googleapis.com/v0/b/${file.bucket.name}` +
        `/o/${encoded}?alt=media&token=${token}`
      );
    } catch (tokenError) {
      logger.warn("download token URL failed; public URL", tokenError);
      try {
        await file.makePublic();
      } catch (_) {
        // ignore
      }
      return `https://storage.googleapis.com/${file.bucket.name}/${file.name}`;
    }
  }
}

module.exports = {saveWithDownloadUrl, resolveReadableUrl};
