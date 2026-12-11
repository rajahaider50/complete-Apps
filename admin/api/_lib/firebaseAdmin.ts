import { cert, getApps, initializeApp, type App } from 'firebase-admin/app';
import { getAuth, type Auth, type DecodedIdToken } from 'firebase-admin/auth';
import { getDatabase, type Database } from 'firebase-admin/database';
import { getFirestore, type Firestore } from 'firebase-admin/firestore';
import type { IncomingMessage } from 'node:http';

let cachedApp: App | null = null;

export function getFirebaseAdminApp(): App {
  if (cachedApp) {
    return cachedApp;
  }
  const existing = getApps();
  if (existing.length > 0) {
    cachedApp = existing[0];
    return cachedApp;
  }

  const projectId = process.env.FIREBASE_PROJECT_ID?.trim();
  const clientEmail = process.env.FIREBASE_CLIENT_EMAIL?.trim();
  const rawPrivateKey = process.env.FIREBASE_PRIVATE_KEY;
  const databaseURL = process.env.FIREBASE_DATABASE_URL?.trim();

  if (!projectId || !clientEmail || !rawPrivateKey) {
    throw new Error(
      'Missing Firebase Admin SDK environment variables (FIREBASE_PROJECT_ID, FIREBASE_CLIENT_EMAIL, FIREBASE_PRIVATE_KEY).',
    );
  }

  const privateKey = rawPrivateKey.replace(/\\n/g, '\n');

  cachedApp = initializeApp({
    credential: cert({
      projectId,
      clientEmail,
      privateKey,
    }),
    databaseURL: databaseURL || undefined,
  });

  return cachedApp;
}

export function getAdminAuth(): Auth {
  return getAuth(getFirebaseAdminApp());
}

export function getAdminDb(): Firestore {
  const databaseId = process.env.FIREBASE_DATABASE_ID?.trim();
  if (databaseId) {
    return getFirestore(getFirebaseAdminApp(), databaseId);
  }
  return getFirestore(getFirebaseAdminApp());
}

export function getAdminRtdb(): Database | null {
  if (!process.env.FIREBASE_DATABASE_URL?.trim()) {
    return null;
  }
  return getDatabase(getFirebaseAdminApp());
}

export async function verifyBearerToken(
  req: IncomingMessage,
): Promise<DecodedIdToken | null> {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) {
    return null;
  }
  const token = header.slice('Bearer '.length).trim();
  if (!token) {
    return null;
  }
  try {
    return await getAdminAuth().verifyIdToken(token, true);
  } catch {
    return null;
  }
}

export async function requireAdmin(
  req: IncomingMessage,
): Promise<DecodedIdToken | null> {
  const decoded = await verifyBearerToken(req);
  if (!decoded || decoded.role !== 'admin') {
    return null;
  }
  return decoded;
}
