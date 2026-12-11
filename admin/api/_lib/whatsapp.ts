import { getAdminDb } from './firebaseAdmin.js';

export interface WhatsAppResult {
  ok: boolean;
  error?: string;
}

type WhatsAppRequestMode = 'message' | 'botkeep_otp';

/**
 * Supports both the original generic message adapter and the Bot-Keep OTP
 * endpoint. Bot-Keep accepts only { number } and authenticates with x-api-key.
 */
export async function sendWhatsAppMessage(
  toE164: string,
  text: string,
): Promise<WhatsAppResult> {
  try {
    const db = getAdminDb();
    const [intSnap, secSnap] = await Promise.all([
      db.collection('settings').doc('integrations').get(),
      db.collection('secrets').doc('whatsapp').get(),
    ]);

    const waConfig = (intSnap.data()?.whatsapp ?? {}) as {
      baseUrl?: string;
      path?: string;
      authHeader?: string;
      requestMode?: WhatsAppRequestMode;
    };
    const waSecret = (secSnap.data() ?? {}) as { token?: string };

    const baseUrl = (waConfig.baseUrl || process.env.WHATSAPP_BASE_URL || '').trim();
    const requestMode = waConfig.requestMode || (
      baseUrl.includes('whatsapp-otp.bot-keep.xyz') ? 'botkeep_otp' : 'message'
    );
    const path = (waConfig.path || (
      requestMode === 'botkeep_otp' ? '/api/v1/send-otp' : '/send-message'
    )).trim();
    const authHeader = (waConfig.authHeader || (
      requestMode === 'botkeep_otp' ? 'x-api-key' : 'Authorization'
    )).trim();
    const token = (waSecret.token || process.env.WHATSAPP_TOKEN || '').trim();

    // Mock adapter when no real private server URL is configured
    if (!baseUrl || baseUrl.includes('example.com')) {
      console.info(`[WhatsApp Mock Adapter] To ${toE164}: ${text.slice(0, 60)}`);
      return { ok: true };
    }

    const targetUrl = `${baseUrl.replace(/\/$/, '')}${path.startsWith('/') ? path : `/${path}`}`;
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
    };
    if (token) {
      headers[authHeader] =
        authHeader.toLowerCase() === 'authorization' && !token.startsWith('Bearer ')
          ? `Bearer ${token}`
          : token;
    }

    const requestBody = requestMode === 'botkeep_otp'
      ? { number: toE164.replace(/^\+/, '') }
      : {
          to: toE164,
          phone: toE164,
          message: text,
          text,
        };

    const response = await fetch(targetUrl, {
      method: 'POST',
      headers,
      body: JSON.stringify(requestBody),
      signal: AbortSignal.timeout(8000),
    });

    if (!response.ok) {
      const body = await response.text().catch(() => '');
      return {
        ok: false,
        error: `WhatsApp server HTTP ${response.status}: ${body.slice(0, 120)}`,
      };
    }

    return { ok: true };
  } catch (err) {
    return {
      ok: false,
      error: err instanceof Error ? err.message : 'WhatsApp delivery failed',
    };
  }
}
