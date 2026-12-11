import { FieldValue } from 'firebase-admin/firestore';
import { getAdminDb } from './firebaseAdmin.js';
import { formatDateYmd, getKarachiNow } from './phone.js';

export interface EmailPayload {
  toEmail?: string | null;
  toName: string;
  subject: string;
  title: string;
  message: string;
  ctaText?: string;
  ctaUrl?: string;
}

export interface EmailSendResult {
  ok: boolean;
  skipped?: boolean;
  reason?: string;
}

export async function sendEmailViaEmailJS(
  payload: EmailPayload,
): Promise<EmailSendResult> {
  const toEmail = payload.toEmail?.trim();
  if (!toEmail) {
    return { ok: true, skipped: true, reason: 'Recipient email absent' };
  }

  const db = getAdminDb();
  const [intSnap, secSnap] = await Promise.all([
    db.collection('settings').doc('integrations').get(),
    db.collection('secrets').doc('emailjs').get(),
  ]);

  const ejsConfig = (intSnap.data()?.emailjs ?? {}) as {
    serviceId?: string;
    templateId?: string;
    publicKey?: string;
    dailyCap?: number;
  };
  const ejsSecret = (secSnap.data() ?? {}) as { privateKey?: string };

  const serviceId = (ejsConfig.serviceId || process.env.EMAILJS_SERVICE_ID || '').trim();
  const templateId = (ejsConfig.templateId || process.env.EMAILJS_TEMPLATE_ID || '').trim();
  const publicKey = (ejsConfig.publicKey || process.env.EMAILJS_PUBLIC_KEY || '').trim();
  const privateKey = (ejsSecret.privateKey || process.env.EMAILJS_PRIVATE_KEY || '').trim();
  const dailyCap = typeof ejsConfig.dailyCap === 'number' && ejsConfig.dailyCap > 0
    ? ejsConfig.dailyCap
    : 20;

  if (!serviceId || !templateId || !publicKey || !privateKey) {
    return { ok: false, reason: 'EmailJS credentials not configured' };
  }

  // Enforce daily free-tier cap
  const today = formatDateYmd(getKarachiNow());
  const counterRef = db.collection('rateLimits').doc(`emailjs_${today}`);
  const allowed = await db.runTransaction(async (tx) => {
    const snap = await tx.get(counterRef);
    const current = Number(snap.data()?.count ?? 0);
    if (current >= dailyCap) {
      return false;
    }
    tx.set(
      counterRef,
      {
        count: current + 1,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
    return true;
  });

  if (!allowed) {
    return { ok: true, skipped: true, reason: `Daily EmailJS cap (${dailyCap}) reached` };
  }

  try {
    const res = await fetch('https://api.emailjs.com/api/v1.0/email/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        service_id: serviceId,
        template_id: templateId,
        user_id: publicKey,
        accessToken: privateKey,
        template_params: {
          to_email: toEmail,
          to_name: payload.toName,
          subject: payload.subject,
          title: payload.title,
          message: payload.message,
          cta_text: payload.ctaText || 'Open HOMIGO CARE',
          cta_url: payload.ctaUrl || 'https://homigocare.pk',
        },
      }),
      signal: AbortSignal.timeout(8000),
    });

    if (!res.ok) {
      const errText = await res.text().catch(() => '');
      return { ok: false, reason: `EmailJS HTTP ${res.status}: ${errText.slice(0, 120)}` };
    }
    return { ok: true };
  } catch (err) {
    return {
      ok: false,
      reason: err instanceof Error ? err.message : 'EmailJS request failed',
    };
  }
}
