import type { IncomingMessage, ServerResponse } from 'node:http';
import { runBootstrap } from './_lib/bootstrap.js';
import { sendEmailViaEmailJS } from './_lib/emailjs.js';
import { requireAdmin, verifyBearerToken } from './_lib/firebaseAdmin.js';
import {
  handleAdminSecrets,
  handleDocUrl,
  handleHealthCheck,
  handleNotify,
  handlePatientStatus,
  handleProfessionalStatus,
  handleUploadSign,
} from './_lib/handlers.js';
import { readJsonBody, sendError, sendJson } from './_lib/http.js';
import { handleOtpSend, handleOtpVerify, type OtpRole } from './_lib/otp.js';
import { normalizePkPhone } from './_lib/phone.js';
import { sendWhatsAppMessage } from './_lib/whatsapp.js';

function resolveRoutePath(req: IncomingMessage): string {
  const url = new URL(req.url || '/', 'http://localhost');
  const queryPath = url.searchParams.get('path');
  if (queryPath) {
    return `/api/${queryPath.replace(/^\/+/, '')}`;
  }
  return url.pathname.replace(/\/+$/, '') || '/';
}

export default async function handler(
  req: IncomingMessage,
  res: ServerResponse,
): Promise<void> {
  if (req.method === 'OPTIONS') {
    res.statusCode = 204;
    res.end();
    return;
  }

  const route = resolveRoutePath(req);
  const method = (req.method || 'GET').toUpperCase();

  try {
    // --- Public OTP routes ---
    if (route === '/api/otp/send' && method === 'POST') {
      const body = await readJsonBody<{ phone?: string; role?: OtpRole }>(req);
      const result = await handleOtpSend(
        body.phone || '',
        body.role || 'patient',
      );
      if (!result.ok) {
        sendError(res, result.status, result.code || 'OTP_ERROR', result.message || 'Failed to send OTP');
        return;
      }
      sendJson(res, result.status, result.data || { ok: true });
      return;
    }

    if (route === '/api/otp/verify' && method === 'POST') {
      const body = await readJsonBody<{
        phone?: string;
        code?: string;
        role?: OtpRole;
      }>(req);
      const result = await handleOtpVerify(
        body.phone || '',
        body.code || '',
        body.role || 'patient',
      );
      if (!result.ok) {
        sendError(res, result.status, result.code || 'OTP_VERIFY_ERROR', result.message || 'Verification failed');
        return;
      }
      sendJson(res, result.status, result.data || { ok: true });
      return;
    }

    // --- Bootstrap route (secret header OR authenticated admin) ---
    if (route === '/api/bootstrap' && method === 'POST') {
      const secretHeader = String(req.headers['x-bootstrap-secret'] || '').trim();
      const expectedSecret = process.env.BOOTSTRAP_SECRET?.trim() || '';
      const adminUser = await requireAdmin(req);

      const secretValid = Boolean(expectedSecret && secretHeader && secretHeader === expectedSecret);
      if (!secretValid && !adminUser) {
        sendError(res, 401, 'UNAUTHORIZED', 'Valid admin token or x-bootstrap-secret required.');
        return;
      }

      const body = await readJsonBody<{
        seed?: boolean;
        reset?: boolean;
        confirm?: string;
      }>(req);
      const result = await runBootstrap({
        seed: body.seed,
        reset: body.reset,
        confirm: body.confirm,
        actorUid: adminUser?.uid,
      });
      sendJson(res, 200, result);
      return;
    }

    // --- Authenticated User routes ---
    if (route === '/api/upload/sign' && method === 'POST') {
      const user = await verifyBearerToken(req);
      if (!user) {
        sendError(res, 401, 'UNAUTHORIZED', 'Firebase ID token required.');
        return;
      }
      const body = await readJsonBody<{ purpose?: string; docType?: string }>(req);
      const out = await handleUploadSign(user, body);
      sendJson(res, out.status, out.body);
      return;
    }

    if (route === '/api/notify' && method === 'POST') {
      const user = await verifyBearerToken(req);
      if (!user) {
        sendError(res, 401, 'UNAUTHORIZED', 'Firebase ID token required.');
        return;
      }
      const body = await readJsonBody<{ event?: string; refId?: string }>(req);
      const out = await handleNotify(user, body);
      sendJson(res, out.status, out.body);
      return;
    }

    // --- Admin-only routes ---
    const adminUser = await requireAdmin(req);
    if (!adminUser) {
      sendError(res, 403, 'FORBIDDEN', 'Admin role claim required.');
      return;
    }

    if (route === '/api/admin/professional-status' && method === 'POST') {
      const body = await readJsonBody<{
        professionalId?: string;
        action?: string;
        reason?: string;
      }>(req);
      const out = await handleProfessionalStatus(adminUser, body);
      sendJson(res, out.status, out.body);
      return;
    }

    if (route === '/api/admin/patient-status' && method === 'POST') {
      const body = await readJsonBody<{
        patientId?: string;
        action?: string;
        reason?: string;
      }>(req);
      const out = await handlePatientStatus(adminUser, body);
      sendJson(res, out.status, out.body);
      return;
    }

    if (route === '/api/admin/secrets' && method === 'POST') {
      const body = await readJsonBody<{
        emailjsPrivateKey?: string;
        whatsappToken?: string;
      }>(req);
      const out = await handleAdminSecrets(adminUser, body);
      sendJson(res, out.status, out.body);
      return;
    }

    if (route === '/api/admin/doc-url' && method === 'GET') {
      const url = new URL(req.url || '/', 'http://localhost');
      const publicId = url.searchParams.get('publicId') || '';
      const out = await handleDocUrl(adminUser, publicId);
      sendJson(res, out.status, out.body);
      return;
    }

    if (route === '/api/admin/test-email' && method === 'POST') {
      const body = await readJsonBody<{ toEmail?: string }>(req);
      const out = await sendEmailViaEmailJS({
        toEmail: body.toEmail || adminUser.email || '',
        toName: 'HOMIGO Admin',
        subject: 'HOMIGO CARE — EmailJS Test',
        title: 'EmailJS Test Successful',
        message: 'This is a test message from Admin Integrations & Setup Wizard (A9).',
      });
      sendJson(res, out.ok ? 200 : 400, { ...out });
      return;
    }

    if (route === '/api/admin/test-whatsapp' && method === 'POST') {
      const body = await readJsonBody<{ phone?: string; message?: string }>(req);
      const e164 = normalizePkPhone(body.phone || '');
      if (!e164) {
        sendError(res, 400, 'INVALID_PHONE', 'Enter a valid Pakistani mobile number (03XX-XXXXXXX).');
        return;
      }
      const out = await sendWhatsAppMessage(
        e164,
        body.message || 'HOMIGO CARE test message from Admin Integrations (A9).',
      );
      sendJson(res, out.ok ? 200 : 502, { ...out });
      return;
    }

    if (route === '/api/health' && method === 'GET') {
      const out = await handleHealthCheck();
      sendJson(res, out.status, out.body);
      return;
    }

    sendError(res, 404, 'NOT_FOUND', `Route not found: ${method} ${route}`);
  } catch (err) {
    console.error('[API Error]', route, err);
    sendError(
      res,
      500,
      'INTERNAL_ERROR',
      err instanceof Error ? err.message : 'Unexpected server error',
    );
  }
}
