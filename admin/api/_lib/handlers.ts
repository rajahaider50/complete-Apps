import type { DecodedIdToken } from 'firebase-admin/auth';
import { FieldValue } from 'firebase-admin/firestore';
import {
  buildSignedPrivateDocUrl,
  getCloudinaryCreds,
  pingCloudinary,
  signCloudinaryParams,
} from './cloudinary.js';
import { sendEmailViaEmailJS } from './emailjs.js';
import { getAdminAuth, getAdminDb, getAdminRtdb } from './firebaseAdmin.js';
import { sendWhatsAppMessage } from './whatsapp.js';

export interface ApiActionResult {
  status: number;
  body: Record<string, unknown>;
}

export async function handleUploadSign(
  user: DecodedIdToken,
  body: { purpose?: string; docType?: string },
): Promise<ApiActionResult> {
  const purpose = body.purpose;
  if (purpose !== 'photo' && purpose !== 'avatar' && purpose !== 'doc') {
    return {
      status: 400,
      body: { ok: false, error: { code: 'INVALID_PURPOSE', message: 'Invalid upload purpose.' } },
    };
  }

  const role = user.role as string | undefined;
  if (purpose === 'avatar' && role !== 'patient' && role !== 'admin') {
    return {
      status: 403,
      body: { ok: false, error: { code: 'FORBIDDEN', message: 'Only patients can sign avatar uploads.' } },
    };
  }
  if ((purpose === 'photo' || purpose === 'doc') && role !== 'professional' && role !== 'admin') {
    return {
      status: 403,
      body: { ok: false, error: { code: 'FORBIDDEN', message: 'Only professionals can sign profile/doc uploads.' } },
    };
  }

  const creds = await getCloudinaryCreds();
  if (!creds) {
    return {
      status: 503,
      body: { ok: false, error: { code: 'CLOUDINARY_UNCONFIGURED', message: 'Cloudinary is not configured.' } },
    };
  }

  const timestamp = Math.floor(Date.now() / 1000);
  let folder = '';
  let publicId = '';
  let type: 'upload' | 'authenticated' = 'upload';

  if (purpose === 'photo') {
    folder = `homigo/professionals/${user.uid}`;
    publicId = 'photo';
  } else if (purpose === 'avatar') {
    folder = `homigo/patients/${user.uid}`;
    publicId = 'avatar';
  } else {
    const docType = (body.docType || 'CNIC').toUpperCase();
    if (!['CNIC', 'LICENSE', 'DEGREE'].includes(docType)) {
      return {
        status: 400,
        body: { ok: false, error: { code: 'INVALID_DOC_TYPE', message: 'docType must be CNIC, LICENSE, or DEGREE.' } },
      };
    }
    folder = `homigo/docs/${user.uid}`;
    publicId = docType;
    type = 'authenticated';
  }

  const paramsToSign: Record<string, string | number> = {
    folder,
    overwrite: 'true',
    public_id: publicId,
    timestamp,
    type,
  };

  const signature = signCloudinaryParams(paramsToSign, creds.apiSecret);

  return {
    status: 200,
    body: {
      ok: true,
      timestamp,
      signature,
      apiKey: creds.apiKey,
      cloudName: creds.cloudName,
      folder,
      publicId,
      type,
      overwrite: true,
    },
  };
}

export async function handleNotify(
  user: DecodedIdToken,
  body: { event?: string; refId?: string },
): Promise<ApiActionResult> {
  const event = body.event?.trim();
  const refId = body.refId?.trim();
  if (!event || !refId) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'INVALID_BODY', message: 'event and refId are required.' } },
    };
  }

  const db = getAdminDb();
  const appSnap = await db.collection('settings').doc('app').get();
  const notifyEmail = appSnap.data()?.notifyEmail !== false;
  const notifyWhatsapp = appSnap.data()?.notifyWhatsapp === true;

  const isAdmin = user.role === 'admin';

  if (event === 'BOOKING_CONFIRMED' || event === 'BOOKING_CANCELLED' || event === 'BOOKING_DECLINED') {
    const apptSnap = await db.collection('appointments').doc(refId).get();
    if (!apptSnap.exists) {
      return {
        status: 404,
        body: { ok: false, error: { code: 'NOT_FOUND', message: 'Appointment not found.' } },
      };
    }
    const appt = apptSnap.data()!;
    const isParty = appt.patientId === user.uid || appt.professionalId === user.uid;
    if (!isAdmin && !isParty) {
      return {
        status: 403,
        body: { ok: false, error: { code: 'FORBIDDEN', message: 'Caller is not a party to this appointment.' } },
      };
    }

    const [patSnap, proSnap] = await Promise.all([
      db.collection('patients').doc(String(appt.patientId)).get(),
      db.collection('professionals').doc(String(appt.professionalId)).get(),
    ]);

    const patientEmail = patSnap.data()?.email as string | undefined;
    const patientPhone = patSnap.data()?.phone as string | undefined;
    const proEmail = proSnap.data()?.email as string | undefined;
    const proPhone = proSnap.data()?.phone as string | undefined;

    const subject = `HOMIGO CARE — ${event.replace('_', ' ')} (${appt.bookingId})`;
    const msg = `Booking ${appt.bookingId}: ${appt.professionalName} on ${appt.date} at ${appt.slotTime}. Status: ${appt.status}.`;

    const results: Record<string, unknown> = {};
    if (notifyEmail) {
      if (patientEmail) {
        results.patientEmail = await sendEmailViaEmailJS({
          toEmail: patientEmail,
          toName: String(appt.patientName || 'Patient'),
          subject,
          title: subject,
          message: msg,
        });
      }
      if (proEmail) {
        results.proEmail = await sendEmailViaEmailJS({
          toEmail: proEmail,
          toName: String(appt.professionalName || 'Professional'),
          subject,
          title: subject,
          message: msg,
        });
      }
    }

    if (notifyWhatsapp) {
      if (patientPhone) {
        results.patientWhatsapp = await sendWhatsAppMessage(patientPhone, msg);
      }
      if (proPhone) {
        results.proWhatsapp = await sendWhatsAppMessage(proPhone, msg);
      }
    }

    await db.collection('auditLogs').add({
      actorUid: user.uid,
      actorRole: (user.role as string) || 'user',
      action: `NOTIFY_${event}`,
      targetType: 'appointment',
      targetId: refId,
      summary: `Notification dispatched for ${appt.bookingId}`,
      meta: { notifyEmail, notifyWhatsapp },
      createdAt: FieldValue.serverTimestamp(),
    });

    return { status: 200, body: { ok: true, results } };
  }

  return {
    status: 400,
    body: { ok: false, error: { code: 'UNSUPPORTED_EVENT', message: `Unsupported event: ${event}` } },
  };
}

export async function handleProfessionalStatus(
  admin: DecodedIdToken,
  body: { professionalId?: string; action?: string; reason?: string },
): Promise<ApiActionResult> {
  const proId = body.professionalId?.trim();
  const action = body.action?.toUpperCase().trim();
  const reason = body.reason?.trim() || '';

  if (!proId || !action) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'INVALID_BODY', message: 'professionalId and action are required.' } },
    };
  }

  const statusMap: Record<string, string> = {
    APPROVE: 'APPROVED',
    REJECT: 'REJECTED',
    SUSPEND: 'SUSPENDED',
    UNSUSPEND: 'APPROVED',
    DELETE: 'DELETED',
  };
  const nextStatus = statusMap[action];
  if (!nextStatus) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'INVALID_ACTION', message: 'Unsupported action.' } },
    };
  }

  if ((action === 'REJECT' || action === 'SUSPEND') && !reason) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'REASON_REQUIRED', message: 'A reason is required for Reject or Suspend.' } },
    };
  }

  const db = getAdminDb();
  const auth = getAdminAuth();
  const rtdb = getAdminRtdb();

  const proRef = db.collection('professionals').doc(proId);
  const proSnap = await proRef.get();
  if (!proSnap.exists) {
    return {
      status: 404,
      body: { ok: false, error: { code: 'NOT_FOUND', message: 'Professional not found.' } },
    };
  }

  const proData = proSnap.data()!;
  const nowIso = new Date().toISOString();
  const prevHistory = Array.isArray(proData.statusHistory) ? proData.statusHistory : [];
  const nextHistory = [
    ...prevHistory,
    {
      status: nextStatus,
      at: nowIso,
      by: admin.uid,
      ...(reason ? { reason } : {}),
    },
  ];

  const batch = db.batch();
  const updateFields: Record<string, unknown> = {
    status: nextStatus,
    statusHistory: nextHistory,
    updatedAt: FieldValue.serverTimestamp(),
  };

  if (action === 'REJECT') {
    updateFields.rejectionReason = reason;
  } else if (action === 'APPROVE' || action === 'UNSUSPEND') {
    updateFields.rejectionReason = FieldValue.delete();
    updateFields.suspendReason = FieldValue.delete();
  } else if (action === 'SUSPEND') {
    updateFields.suspendReason = reason;
    updateFields.acceptingBookings = false;
  } else if (action === 'DELETE') {
    updateFields.acceptingBookings = false;
    updateFields.deletedAt = FieldValue.serverTimestamp();
  }

  batch.update(proRef, updateFields);

  // In-app notification for the professional
  const notifTitle =
    nextStatus === 'APPROVED'
      ? { en: 'You are live!', ur: 'آپ لائیو ہیں!' }
      : nextStatus === 'REJECTED'
        ? { en: 'Application needs fixes', ur: 'درخواست میں ترمیم درکار ہے' }
        : { en: 'Account status updated', ur: 'اکاؤنٹ کی حیثیت تبدیل ہو گئی' };

  const notifBody =
    nextStatus === 'APPROVED'
      ? {
          en: 'Your profile is approved. Patients can now find and book you.',
          ur: 'آپ کی پروفائل منظور ہو گئی ہے۔ مریض اب آپ کو تلاش کر سکتے ہیں۔',
        }
      : {
          en: reason ? `Status: ${nextStatus}. Reason: ${reason}` : `Status updated to ${nextStatus}.`,
          ur: reason ? `حیثیت: ${nextStatus}۔ وجہ: ${reason}` : `حیثیت ${nextStatus} کر دی گئی ہے۔`,
        };

  batch.set(db.collection('notifications').doc(), {
    toUid: proId,
    toRole: 'professional',
    fromUid: admin.uid,
    type:
      nextStatus === 'APPROVED'
        ? 'PRO_APPROVED'
        : nextStatus === 'REJECTED'
          ? 'PRO_REJECTED'
          : 'PRO_SUSPENDED',
    title: notifTitle,
    body: notifBody,
    refType: 'professional',
    refId: proId,
    read: false,
    createdAt: FieldValue.serverTimestamp(),
  });

  // If suspending or deleting: flag open appointments proUnavailable=true & notify patients
  let flaggedCount = 0;
  if (action === 'SUSPEND' || action === 'DELETE') {
    const openAppts = await db
      .collection('appointments')
      .where('professionalId', '==', proId)
      .where('status', 'in', ['PENDING', 'CONFIRMED'])
      .get();

    for (const apptDoc of openAppts.docs) {
      const appt = apptDoc.data();
      batch.update(apptDoc.ref, {
        proUnavailable: true,
        updatedAt: FieldValue.serverTimestamp(),
      });
      batch.set(db.collection('notifications').doc(), {
        toUid: appt.patientId,
        toRole: 'patient',
        fromUid: admin.uid,
        type: 'PRO_UNAVAILABLE',
        title: {
          en: 'Professional Unavailable — Please Rebook',
          ur: 'پروفیشنل دستیاب نہیں — براہ کرم دوبارہ بک کریں',
        },
        body: {
          en: `${proData.fullName} is currently unavailable for ${appt.date} ${appt.slotTime}. You can cancel and rebook.`,
          ur: `${proData.fullName} فی الحال ${appt.date} ${appt.slotTime} کے لیے دستیاب نہیں ہیں۔`,
        },
        refType: 'appointment',
        refId: apptDoc.id,
        read: false,
        createdAt: FieldValue.serverTimestamp(),
      });
      flaggedCount += 1;
    }
  }

  batch.set(db.collection('auditLogs').doc(), {
    actorUid: admin.uid,
    actorRole: 'admin',
    action: `PRO_${action}`,
    targetType: 'professionals',
    targetId: proId,
    summary: `Admin ${action.toLowerCase()}ed ${proData.fullName || proId}${reason ? `: ${reason}` : ''}`,
    meta: { nextStatus, flaggedAppointments: flaggedCount },
    createdAt: FieldValue.serverTimestamp(),
  });

  await batch.commit();

  // Auth side effects on suspend/delete/unsuspend
  try {
    if (action === 'SUSPEND' || action === 'DELETE') {
      await auth.updateUser(proId, { disabled: true });
      await auth.revokeRefreshTokens(proId);
    } else if (action === 'UNSUSPEND') {
      await auth.updateUser(proId, { disabled: false });
    }
  } catch {
    // Seeded demo users might not have an Auth record yet until first OTP login
  }

  if (rtdb) {
    await rtdb.ref('liveActivity').push({
      text: `Admin ${action.toLowerCase()}ed ${proData.fullName || proId}`,
      type: `PRO_${action}`,
      at: Date.now(),
    });
  }

  // Optional EmailJS + WhatsApp notification
  const appSnap = await db.collection('settings').doc('app').get();
  if (appSnap.data()?.notifyEmail !== false && proData.email && (action === 'APPROVE' || action === 'REJECT')) {
    await sendEmailViaEmailJS({
      toEmail: String(proData.email),
      toName: String(proData.fullName || 'Professional'),
      subject:
        action === 'APPROVE'
          ? 'HOMIGO CARE — Your profile is approved!'
          : 'HOMIGO CARE — Application review update',
      title: notifTitle.en,
      message: notifBody.en,
    });
  }
  if (appSnap.data()?.notifyWhatsapp === true && proData.phone && (action === 'APPROVE' || action === 'REJECT')) {
    await sendWhatsAppMessage(String(proData.phone), `${notifTitle.en}: ${notifBody.en}`);
  }

  return {
    status: 200,
    body: { ok: true, professionalId: proId, status: nextStatus, flaggedAppointments: flaggedCount },
  };
}

export async function handlePatientStatus(
  admin: DecodedIdToken,
  body: { patientId?: string; action?: string; reason?: string },
): Promise<ApiActionResult> {
  const patientId = body.patientId?.trim();
  const action = body.action?.toUpperCase().trim();
  const reason = body.reason?.trim() || '';

  if (!patientId || !action) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'INVALID_BODY', message: 'patientId and action are required.' } },
    };
  }

  const statusMap: Record<string, string> = {
    SUSPEND: 'SUSPENDED',
    UNSUSPEND: 'ACTIVE',
    DELETE: 'DELETED',
  };
  const nextStatus = statusMap[action];
  if (!nextStatus) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'INVALID_ACTION', message: 'Unsupported action.' } },
    };
  }

  const db = getAdminDb();
  const auth = getAdminAuth();
  const patRef = db.collection('patients').doc(patientId);
  const patSnap = await patRef.get();
  if (!patSnap.exists) {
    return {
      status: 404,
      body: { ok: false, error: { code: 'NOT_FOUND', message: 'Patient not found.' } },
    };
  }

  const batch = db.batch();
  batch.update(patRef, {
    status: nextStatus,
    ...(action === 'DELETE' ? { deletedAt: FieldValue.serverTimestamp() } : {}),
    updatedAt: FieldValue.serverTimestamp(),
  });
  batch.set(db.collection('auditLogs').doc(), {
    actorUid: admin.uid,
    actorRole: 'admin',
    action: `PATIENT_${action}`,
    targetType: 'patients',
    targetId: patientId,
    summary: `Admin ${action.toLowerCase()}ed patient ${patSnap.data()?.fullName || patientId}${reason ? `: ${reason}` : ''}`,
    meta: { nextStatus },
    createdAt: FieldValue.serverTimestamp(),
  });
  await batch.commit();

  try {
    if (action === 'SUSPEND' || action === 'DELETE') {
      await auth.updateUser(patientId, { disabled: true });
      await auth.revokeRefreshTokens(patientId);
    } else if (action === 'UNSUSPEND') {
      await auth.updateUser(patientId, { disabled: false });
    }
  } catch {
    // Ignore if Auth user doesn't exist yet
  }

  return { status: 200, body: { ok: true, patientId, status: nextStatus } };
}

export async function handleAdminSecrets(
  admin: DecodedIdToken,
  body: { emailjsPrivateKey?: string; whatsappToken?: string },
): Promise<ApiActionResult> {
  const db = getAdminDb();
  const updated: string[] = [];

  if (typeof body.emailjsPrivateKey === 'string' && body.emailjsPrivateKey.trim()) {
    await db.collection('secrets').doc('emailjs').set(
      {
        privateKey: body.emailjsPrivateKey.trim(),
        updatedAt: FieldValue.serverTimestamp(),
        updatedBy: admin.uid,
      },
      { merge: true },
    );
    await db.collection('settings').doc('integrations').set(
      { emailjs: { hasPrivateKey: true } },
      { merge: true },
    );
    updated.push('emailjs');
  }

  if (typeof body.whatsappToken === 'string' && body.whatsappToken.trim()) {
    await db.collection('secrets').doc('whatsapp').set(
      {
        token: body.whatsappToken.trim(),
        updatedAt: FieldValue.serverTimestamp(),
        updatedBy: admin.uid,
      },
      { merge: true },
    );
    await db.collection('settings').doc('integrations').set(
      { whatsapp: { hasToken: true } },
      { merge: true },
    );
    updated.push('whatsapp');
  }

  if (updated.length === 0) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'NO_SECRETS', message: 'Provide at least one non-empty secret to update.' } },
    };
  }

  await db.collection('auditLogs').add({
    actorUid: admin.uid,
    actorRole: 'admin',
    action: 'SECRETS_UPDATED',
    targetType: 'secrets',
    targetId: updated.join(','),
    summary: `Updated write-only secrets for: ${updated.join(', ')}`,
    meta: { updated },
    createdAt: FieldValue.serverTimestamp(),
  });

  return { status: 200, body: { ok: true, updated } };
}

export async function handleDocUrl(
  admin: DecodedIdToken,
  publicId: string,
): Promise<ApiActionResult> {
  if (!publicId) {
    return {
      status: 400,
      body: { ok: false, error: { code: 'MISSING_PUBLIC_ID', message: 'publicId query param is required.' } },
    };
  }

  // Demo placeholder docs return local static banner note
  if (publicId.startsWith('homigo/demo/')) {
    return {
      status: 200,
      body: {
        ok: true,
        isDemoPlaceholder: true,
        url: '/admin/homigo_logo_stacked.png',
        note: 'Demo documents — not verified',
        expiresInSec: 300,
      },
    };
  }

  const creds = await getCloudinaryCreds();
  if (!creds) {
    return {
      status: 503,
      body: { ok: false, error: { code: 'CLOUDINARY_UNCONFIGURED', message: 'Cloudinary is not configured.' } },
    };
  }

  const url = buildSignedPrivateDocUrl(creds, publicId, 300);

  await getAdminDb().collection('auditLogs').add({
    actorUid: admin.uid,
    actorRole: 'admin',
    action: 'DOC_SIGNED_URL',
    targetType: 'document',
    targetId: publicId,
    summary: `Generated 5-minute signed URL for private document`,
    meta: {},
    createdAt: FieldValue.serverTimestamp(),
  });

  return {
    status: 200,
    body: {
      ok: true,
      isDemoPlaceholder: false,
      url,
      note: 'Demo documents — not verified',
      expiresInSec: 300,
    },
  };
}

export async function handleHealthCheck(): Promise<ApiActionResult> {
  const db = getAdminDb();
  const auth = getAdminAuth();
  const rtdb = getAdminRtdb();

  const checks: Record<string, { name: string; status: 'connected' | 'not_configured' | 'error'; detail: string }> = {
    firebaseAuth: { name: 'Firebase Auth Admin', status: 'error', detail: 'Not checked' },
    firestore: { name: 'Cloud Firestore', status: 'error', detail: 'Not checked' },
    rtdb: { name: 'Realtime Database', status: 'not_configured', detail: 'FIREBASE_DATABASE_URL not set' },
    cloudinary: { name: 'Cloudinary', status: 'not_configured', detail: 'Credentials missing' },
    emailjs: { name: 'EmailJS', status: 'not_configured', detail: 'Config missing' },
    whatsapp: { name: 'WhatsApp OTP Server', status: 'not_configured', detail: 'Using Demo Mode mock adapter' },
  };

  try {
    await auth.listUsers(1);
    checks.firebaseAuth = { name: 'Firebase Auth Admin', status: 'connected', detail: 'Auth Admin reachable' };
  } catch (err) {
    checks.firebaseAuth = {
      name: 'Firebase Auth Admin',
      status: 'error',
      detail: err instanceof Error ? err.message : 'Auth check failed',
    };
  }

  let intData: Record<string, unknown> = {};
  let appData: Record<string, unknown> = {};
  try {
    const [appSnap, intSnap] = await Promise.all([
      db.collection('settings').doc('app').get(),
      db.collection('settings').doc('integrations').get(),
    ]);
    appData = appSnap.data() ?? {};
    intData = intSnap.data() ?? {};
    checks.firestore = {
      name: 'Cloud Firestore',
      status: 'connected',
      detail: appSnap.exists ? 'Firestore reachable & initialized' : 'Firestore reachable (not initialized yet)',
    };
  } catch (err) {
    checks.firestore = {
      name: 'Cloud Firestore',
      status: 'error',
      detail: err instanceof Error ? err.message : 'Firestore check failed',
    };
  }

  if (rtdb) {
    try {
      await rtdb.ref('.info/connected').once('value');
      checks.rtdb = { name: 'Realtime Database', status: 'connected', detail: 'RTDB reachable' };
    } catch (err) {
      checks.rtdb = {
        name: 'Realtime Database',
        status: 'error',
        detail: err instanceof Error ? err.message : 'RTDB check failed',
      };
    }
  }

  const cloudCreds = await getCloudinaryCreds();
  if (cloudCreds) {
    const ping = await pingCloudinary(cloudCreds);
    checks.cloudinary = {
      name: 'Cloudinary',
      status: ping.ok ? 'connected' : 'error',
      detail: ping.detail,
    };
  }

  const ejs = (intData.emailjs ?? {}) as Record<string, unknown>;
  const ejsReady =
    Boolean(ejs.serviceId || process.env.EMAILJS_SERVICE_ID) &&
    Boolean(ejs.templateId || process.env.EMAILJS_TEMPLATE_ID) &&
    Boolean(ejs.publicKey || process.env.EMAILJS_PUBLIC_KEY);
  if (ejsReady) {
    checks.emailjs = {
      name: 'EmailJS',
      status: 'connected',
      detail: `Service ${(ejs.serviceId as string) || process.env.EMAILJS_SERVICE_ID} configured`,
    };
  }

  const wa = (intData.whatsapp ?? {}) as Record<string, unknown>;
  const waUrl = String(wa.baseUrl || process.env.WHATSAPP_BASE_URL || '').trim();
  if (waUrl && !waUrl.includes('example.com')) {
    checks.whatsapp = {
      name: 'WhatsApp OTP Server',
      status: 'connected',
      detail: `Server configured (${waUrl})`,
    };
  } else if (appData.demoMode !== false) {
    checks.whatsapp = {
      name: 'WhatsApp OTP Server',
      status: 'not_configured',
      detail: 'Mock adapter active (Demo Mode ON: OTP 123456)',
    };
  }

  const checklist = [
    { key: 'auth', label: 'Firebase Auth Admin', ok: checks.firebaseAuth.status === 'connected', detail: checks.firebaseAuth.detail },
    { key: 'firestore', label: 'Cloud Firestore & Settings', ok: checks.firestore.status === 'connected', detail: checks.firestore.detail },
    { key: 'rtdb', label: 'Realtime Database', ok: checks.rtdb.status === 'connected', detail: checks.rtdb.detail },
    { key: 'cloudinary', label: 'Cloudinary Signed Uploads', ok: checks.cloudinary.status === 'connected', detail: checks.cloudinary.detail },
    { key: 'emailjs', label: 'EmailJS Notifications', ok: checks.emailjs.status === 'connected', detail: checks.emailjs.detail },
    { key: 'whatsapp', label: 'WhatsApp OTP Server (or Demo Mode)', ok: checks.whatsapp.status === 'connected' || appData.demoMode !== false, detail: checks.whatsapp.detail },
    { key: 'otp_salt', label: 'OTP_SALT & BOOTSTRAP_SECRET configured', ok: Boolean(process.env.OTP_SALT && process.env.BOOTSTRAP_SECRET), detail: process.env.OTP_SALT ? 'Configured' : 'Set in Vercel env vars' },
  ];

  return {
    status: 200,
    body: {
      ok: checks.firebaseAuth.status === 'connected' && checks.firestore.status === 'connected',
      checkedAt: new Date().toISOString(),
      services: checks,
      checklist,
    },
  };
}
