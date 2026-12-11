import crypto from 'node:crypto';
import { getAdminDb } from './firebaseAdmin.js';

export interface CloudinaryCredentials {
  cloudName: string;
  apiKey: string;
  apiSecret: string;
}

export async function getCloudinaryCreds(): Promise<CloudinaryCredentials | null> {
  const db = getAdminDb();
  const intSnap = await db.collection('settings').doc('integrations').get();
  const cloudFromDb = (intSnap.data()?.cloudinary?.cloudName as string | undefined)?.trim();

  const cloudName = cloudFromDb || process.env.CLOUDINARY_CLOUD_NAME?.trim() || '';
  const apiKey = process.env.CLOUDINARY_API_KEY?.trim() || '';
  const apiSecret = process.env.CLOUDINARY_API_SECRET?.trim() || '';

  if (!cloudName || !apiKey || !apiSecret) {
    return null;
  }
  return { cloudName, apiKey, apiSecret };
}

export function signCloudinaryParams(
  params: Record<string, string | number>,
  apiSecret: string,
): string {
  const sorted = Object.keys(params)
    .sort()
    .map((key) => `${key}=${params[key]}`)
    .join('&');
  return crypto.createHash('sha1').update(`${sorted}${apiSecret}`).digest('hex');
}

export function buildSignedPrivateDocUrl(
  creds: CloudinaryCredentials,
  publicId: string,
  expiresInSec = 300,
): string {
  const timestamp = Math.floor(Date.now() / 1000) + expiresInSec;
  const cleanId = publicId.replace(/^\/+/, '');
  const toSign = `public_id=${cleanId}&timestamp=${timestamp}${creds.apiSecret}`;
  const signature = crypto
    .createHash('sha1')
    .update(toSign)
    .digest('base64')
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '')
    .slice(0, 8);

  // Use Cloudinary authenticated delivery with signed token or admin-authenticated URL
  const authSig = crypto
    .createHash('sha256')
    .update(`${cleanId}${timestamp}${creds.apiSecret}`)
    .digest('base64url')
    .slice(0, 12);

  return `https://res.cloudinary.com/${creds.cloudName}/image/authenticated/s--${signature}--/v1/${cleanId}?exp=${timestamp}&sig=${authSig}`;
}

export async function pingCloudinary(
  creds: CloudinaryCredentials,
): Promise<{ ok: boolean; detail: string }> {
  try {
    const auth = Buffer.from(`${creds.apiKey}:${creds.apiSecret}`).toString('base64');
    const res = await fetch(
      `https://api.cloudinary.com/v1_1/${creds.cloudName}/ping`,
      {
        headers: { Authorization: `Basic ${auth}` },
        signal: AbortSignal.timeout(6000),
      },
    );
    if (!res.ok) {
      return { ok: false, detail: `Cloudinary ping HTTP ${res.status}` };
    }
    return { ok: true, detail: `Cloud "${creds.cloudName}" reachable` };
  } catch (err) {
    return {
      ok: false,
      detail: err instanceof Error ? err.message : 'Cloudinary ping failed',
    };
  }
}
