import { uploadFile, removeFiles, resolveStorageUrl, isStoragePath } from './supabase';

const ALLOWED_IMAGE_TYPES = new Set(['image/jpeg', 'image/png', 'image/webp']);
const MAX_IMAGE_BYTES = 5 * 1024 * 1024;
const MAX_DIMENSION = 1024;
const WEBP_QUALITY = 0.82;

const extForType = (type) => (type === 'image/png' ? 'png' : type === 'image/webp' ? 'webp' : 'jpg');

export const validateImageFile = (file) => {
  if (!file) return 'Select an image file.';
  if (!ALLOWED_IMAGE_TYPES.has(file.type)) return 'Use a JPEG, PNG, or WebP image.';
  if (file.size > MAX_IMAGE_BYTES) return 'Image is too large. Use an image under 5 MB.';
  return null;
};

const loadImage = (file) => new Promise((resolve, reject) => {
  const url = URL.createObjectURL(file);
  const img = new Image();
  img.onload = () => { URL.revokeObjectURL(url); resolve(img); };
  img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('Selected file is not a valid image.')); };
  img.src = url;
});

const canvasToBlob = (canvas, type, quality) => new Promise((resolve, reject) => {
  canvas.toBlob((blob) => {
    if (blob) resolve(blob);
    else reject(new Error('Could not process image.'));
  }, type, quality);
});

export async function prepareImageUpload(file, { maxDimension = MAX_DIMENSION, quality = WEBP_QUALITY } = {}) {
  const validationError = validateImageFile(file);
  if (validationError) throw new Error(validationError);

  const img = await loadImage(file);
  const srcW = img.naturalWidth || img.width;
  const srcH = img.naturalHeight || img.height;
  if (!srcW || !srcH) throw new Error('Selected file is not a valid image.');

  const scale = Math.min(1, maxDimension / Math.max(srcW, srcH));
  const width = Math.max(1, Math.round(srcW * scale));
  const height = Math.max(1, Math.round(srcH * scale));
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  if (!ctx) throw new Error('Could not process image.');
  ctx.drawImage(img, 0, 0, width, height);

  let blob;
  let contentType = 'image/webp';
  try {
    blob = await canvasToBlob(canvas, 'image/webp', quality);
  } catch {
    contentType = ALLOWED_IMAGE_TYPES.has(file.type) ? file.type : 'image/jpeg';
    blob = await canvasToBlob(canvas, contentType, 0.92);
  }
  if (!blob?.size) throw new Error('Could not process image.');
  if (blob.size > MAX_IMAGE_BYTES) throw new Error('Image is too large after processing. Use a smaller image.');

  const ext = extForType(contentType);
  return { blob, contentType, ext, width, height };
}

export async function uploadUserImage({ userId, file, folder = 'images', bucket = 'uploads' }) {
  if (!userId) throw new Error('You must be signed in to upload images.');
  const prepared = await prepareImageUpload(file);
  const id = typeof crypto !== 'undefined' && crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
  const path = `${userId}/${folder}/${id}.${prepared.ext}`;
  await uploadFile(bucket, path, prepared.blob, { contentType: prepared.contentType, upsert: false, cacheControl: '3600' });
  return {
    path,
    bucket,
    url: resolveStorageUrl(path, { bucket }),
    contentType: prepared.contentType,
  };
}

export async function replaceUserImage({ userId, file, folder, bucket = 'uploads', previousPath }) {
  const uploaded = await uploadUserImage({ userId, file, folder, bucket });
  const prev = previousPath && isStoragePath(previousPath, bucket) ? previousPath.replace(/^\/+/, '') : '';
  const next = uploaded.path.replace(/^\/+/, '');
  if (prev && prev !== next && prev.startsWith(`${userId}/`)) {
    try { await removeFiles(bucket, [prev]); } catch { /* non-fatal; orphan cleanup can be handled separately */ }
  }
  return uploaded;
}

export { resolveStorageUrl };
