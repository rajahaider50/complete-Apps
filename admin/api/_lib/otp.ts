import crypto from 'node:crypto';
import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { getAdminAuth, getAdminDb } from './firebaseAdmin.js';
import { normalizePkPhone, phoneToUidSuffix, sha256Hex } from './phone.js';
import { sendWhatsAppMessage } from './whatsapp.js';

export type OtpRole = 'patient' | 'professional';

const DEMO_CODE = '123456';
const RESEND_COOLDOWN_MS = 30_000;
const HOURLY_WINDOW_MS = 3_600_000;
const MAX_SENDS_PER_HOUR = 5;
const MAX_VERIFY_ATTEMPTS = 5;
const LOCK_DURATION_MS = 15 * 60_000;
const OTP_EXPIRY_MS = 5 * 60_000;

export interface OtpRuleResult {
  ok: boolean;
  status: number;
  code?: string;
  message?: string;
  data?: Record<string, unknown>;
}

function getOtpSalt(): string {
  return process.env.OTP_SALT?.trim() || 'homigo-care-dev-otp-salt-change-in-prod';
}

export function hashOtpSessionId(phoneE164: string, role: OtpRole): string {
  return sha256Hex(`${phoneE164}:${role}`);
}

export function hashOtpCode(
  code: string,
  phoneE164: string,
  role: OtpRole,
  salt = getOtpSalt(),
): string {
  return sha256Hex(`${code}:${salt}:${phoneE164}:${role}`);
}

export function isDemoPhoneWhitelisted(
  phoneE164: string,
  demoPhones: string[],
): boolean {
  const normalizedList = demoPhones
    .map((p) => normalizePkPhone(p))
    .filter((p): p is string => p !== null);
  return normalizedList.includes(phoneE164);
}

export async function handleOtpSend(
  rawPhone: string,
  role: OtpRole,
): Promise<OtpRuleResult> {
  const phoneE164 = normalizePkPhone(rawPhone);
  if (!phoneE164) {
    return {
      ok: false,
      status: 400,
      code: 'INVALID_PHONE',
      message: 'Please enter a valid Pakistani mobile number (03XX-XXXXXXX).',
    };
  }

  if (role !== 'patient' && role !== 'professional') {
    return {
      ok: false,
      status: 400,
      code: 'INVALID_ROLE',
      message: 'Role must be patient or professional.',
    };
  }

  const db = getAdminDb();
  const [appSettingsSnap, intSettingsSnap] = await Promise.all([
    db.collection('settings').doc('app').get(),
    db.collection('settings').doc('integrations').get(),
  ]);

  const demoMode = appSettingsSnap.data()?.demoMode !== false; // Default ON
  const sendWhatsappInDemo =
    intSettingsSnap.data()?.whatsapp?.sendWhatsappInDemo === true;

  const sessionId = hashOtpSessionId(phoneE164, role);
  const sessionRef = db.collection('otpSessions').doc(sessionId);
  const nowMs = Date.now();

  const existing = await sessionRef.get();
  const data = existing.data() as
    | {
        lastSentAtMs?: number;
        windowStartMs?: number;
        sentCount?: number;
        lockedUntilMs?: number;
      }
    | undefined;

  if (data?.lockedUntilMs && data.lockedUntilMs > nowMs) {
    return {
      ok: false,
      status: 429,
      code: 'OTP_LOCKED',
      message: 'Too many wrong attempts. Please wait 15 minutes and try again.',
    };
  }

  if (data?.lastSentAtMs && nowMs - data.lastSentAtMs < RESEND_COOLDOWN_MS) {
    return {
      ok: false,
      status: 429,
      code: 'OTP_COOLDOWN',
      message: 'Please wait 30 seconds before requesting another OTP.',
    };
  }

  const inSameWindow =
    typeof data?.windowStartMs === 'number' &&
    nowMs - data.windowStartMs < HOURLY_WINDOW_MS;
  const currentSentCount = inSameWindow ? Number(data?.sentCount ?? 0) : 0;

  if (currentSentCount >= MAX_SENDS_PER_HOUR) {
    return {
      ok: false,
      status: 429,
      code: 'OTP_RATE_LIMIT',
      message: 'Hourly OTP limit reached (5/hour). Please try again later.',
    };
  }

  const otpCode = demoMode
    ? DEMO_CODE
    : String(crypto.randomInt(100000, 1000000));
  const codeHash = hashOtpCode(otpCode, phoneE164, role);

  if (!demoMode || sendWhatsappInDemo) {
    const waTemplate =
      (intSettingsSnap.data()?.whatsapp?.template as string | undefined) ||
      'Your HOMIGO CARE verification code is {{code}}. Valid for 5 minutes.';
    const message = waTemplate.replace('{{code}}', otpCode);
    const waRes = await sendWhatsAppMessage(phoneE164, message);
    if (!waRes.ok) {
      return {
        ok: false,
        status: 502,
        code: 'WHATSAPP_DELIVERY_FAILED',
        message: 'Could not deliver on WhatsApp. Try again.',
      };
    }
  }

  await sessionRef.set({
    phoneE164,
    role,
    codeHash,
    attempts: 0,
    sentCount: currentSentCount + 1,
    windowStartMs: inSameWindow ? data?.windowStartMs : nowMs,
    lastSentAtMs: nowMs,
    lockedUntilMs: null,
    expiresAt: Timestamp.fromMillis(nowMs + OTP_EXPIRY_MS),
    updatedAt: FieldValue.serverTimestamp(),
  });

  await db.collection('auditLogs').add({
    actorUid: `${role === 'patient' ? 'patient' : 'pro'}_${phoneToUidSuffix(phoneE164)}`,
    actorRole: role,
    action: 'OTP_SENT',
    targetType: 'otpSession',
    targetId: sessionId,
    summary: `OTP requested for ${role} (${phoneE164.slice(0, 6)}****${phoneE164.slice(-2)})`,
    meta: { demoMode },
    createdAt: FieldValue.serverTimestamp(),
  });

  return {
    ok: true,
    status: 200,
    data: demoMode
      ? { ok: true, demo: true, hint: DEMO_CODE, expiresInSec: 300 }
      : { ok: true, demo: false, expiresInSec: 300 },
  };
}

export async function handleOtpVerify(
  rawPhone: string,
  rawCode: string,
  role: OtpRole,
): Promise<OtpRuleResult> {
  const phoneE164 = normalizePkPhone(rawPhone);
  if (!phoneE164) {
    return {
      ok: false,
      status: 400,
      code: 'INVALID_PHONE',
      message: 'Invalid Pakistani mobile number.',
    };
  }
  const code = rawCode.trim();
  if (!/^\d{6}$/.test(code)) {
    return {
      ok: false,
      status: 400,
      code: 'OTP_INVALID',
      message: 'Please enter the 6-digit verification code.',
    };
  }
  if (role !== 'patient' && role !== 'professional') {
    return {
      ok: false,
      status: 400,
      code: 'INVALID_ROLE',
      message: 'Role must be patient or professional.',
    };
  }

  const db = getAdminDb();
  const appSnap = await db.collection('settings').doc('app').get();
  const demoMode = appSnap.data()?.demoMode !== false;
  const demoPhones = (appSnap.data()?.demoPhones as string[] | undefined) ?? [
    '0300-1234567',
    '0301-7654321',
    '0302-1112223',
  ];

  const sessionId = hashOtpSessionId(phoneE164, role);
  const sessionRef = db.collection('otpSessions').doc(sessionId);
  const nowMs = Date.now();
  const sessionSnap = await sessionRef.get();
  const session = sessionSnap.data() as
    | {
        codeHash?: string;
        attempts?: number;
        lockedUntilMs?: number | null;
        expiresAt?: Timestamp;
      }
    | undefined;

  if (session?.lockedUntilMs && session.lockedUntilMs > nowMs) {
    return {
      ok: false,
      status: 429,
      code: 'OTP_LOCKED',
      message: 'Too many wrong attempts. Locked for 15 minutes.',
    };
  }

  const isWhitelistedDemo =
    (demoMode || isDemoPhoneWhitelisted(phoneE164, demoPhones)) &&
    code === DEMO_CODE;

  if (!isWhitelistedDemo) {
    if (!sessionSnap.exists || !session?.codeHash || !session.expiresAt) {
      return {
        ok: false,
        status: 400,
        code: 'OTP_EXPIRED',
        message: 'OTP expired or not requested. Please request a new code.',
      };
    }

    if (session.expiresAt.toMillis() < nowMs) {
      return {
        ok: false,
        status: 400,
        code: 'OTP_EXPIRED',
        message: 'Your OTP has expired. Please request a new code.',
      };
    }

    const expectedHash = hashOtpCode(code, phoneE164, role);
    if (expectedHash !== session.codeHash) {
      const nextAttempts = Number(session.attempts ?? 0) + 1;
      const lockedUntilMs =
        nextAttempts >= MAX_VERIFY_ATTEMPTS ? nowMs + LOCK_DURATION_MS : null;
      await sessionRef.set(
        {
          attempts: nextAttempts,
          lockedUntilMs,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
      if (lockedUntilMs) {
        return {
          ok: false,
          status: 429,
          code: 'OTP_LOCKED',
          message: 'Too many wrong attempts. Account locked for 15 minutes.',
        };
      }
      return {
        ok: false,
        status: 400,
        code: 'OTP_INVALID',
        message: `Incorrect OTP. ${MAX_VERIFY_ATTEMPTS - nextAttempts} attempts left.`,
      };
    }
  }

  const uidPrefix = role === 'patient' ? 'patient' : 'pro';
  const uid = `${uidPrefix}_${phoneToUidSuffix(phoneE164)}`;
  const collectionName = role === 'patient' ? 'patients' : 'professionals';
  const profileRef = db.collection(collectionName).doc(uid);
  const profileSnap = await profileRef.get();

  const existingStatus = profileSnap.data()?.status as string | undefined;
  if (existingStatus === 'SUSPENDED' || existingStatus === 'DELETED') {
    return {
      ok: false,
      status: 403,
      code: 'ACCOUNT_SUSPENDED',
      message: 'This account is suspended or removed. Please contact support.',
    };
  }

  let isNewUser = false;
  if (!profileSnap.exists) {
    isNewUser = true;
    // Create minimal stub so phone uniqueness & role binding exist cleanly
    if (role === 'patient') {
      await profileRef.set({
        id: uid,
        phone: phoneE164,
        fullName: '',
        age: 0,
        gender: 'MALE',
        city: 'Lahore',
        languagePref: 'en',
        status: 'ACTIVE',
        profileComplete: false,
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    } else {
      await profileRef.set({
        id: uid,
        phone: phoneE164,
        fullName: '',
        gender: 'FEMALE',
        city: 'Lahore',
        age: 0,
        photoUrl: '',
        photoPublicId: '',
        professionType: 'DOCTOR',
        specialty: 'General Physician',
        experienceYears: 0,
        workMode: 'HOME',
        availability: {
          days: [1, 2, 3, 4, 5, 6],
          startTime: '10:00',
          endTime: '18:00',
          slotMinutes: 30,
          offDates: [],
        },
        acceptingBookings: true,
        documents: [],
        status: 'DRAFT',
        statusHistory: [],
        avgRating: 0,
        totalRatings: 0,
        searchName: '',
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
  } else if (role === 'patient' && !profileSnap.data()?.fullName) {
    isNewUser = true;
  } else if (role === 'professional' && profileSnap.data()?.status === 'DRAFT') {
    isNewUser = true;
  }

  // Clear OTP session on success
  await sessionRef.delete().catch(() => undefined);

  const auth = getAdminAuth();
  try {
    const existingAuthUser = await auth.getUser(uid);
    if (existingAuthUser.disabled) {
      await auth.updateUser(uid, { disabled: false });
    }
  } catch {
    await auth.createUser({
      uid,
      phoneNumber: phoneE164,
    });
  }

  await auth.setCustomUserClaims(uid, { role });
  const customToken = await auth.createCustomToken(uid, { role });

  await db.collection('auditLogs').add({
    actorUid: uid,
    actorRole: role,
    action: 'OTP_VERIFIED',
    targetType: collectionName,
    targetId: uid,
    summary: `${role} verified via OTP (${isNewUser ? 'new profile' : 'existing'})`,
    meta: { isNewUser },
    createdAt: FieldValue.serverTimestamp(),
  });

  return {
    ok: true,
    status: 200,
    data: {
      ok: true,
      customToken,
      uid,
      role,
      isNewUser,
      status: existingStatus ?? (role === 'patient' ? 'ACTIVE' : 'DRAFT'),
    },
  };
}
