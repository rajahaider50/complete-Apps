import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const PROJECT_ID = 'homigo-care-rules-test';
const rulesPath = path.resolve(process.cwd(), 'firestore.rules');
const rules = fs.readFileSync(rulesPath, 'utf8');

let testEnv;

test.before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules,
      host: '127.0.0.1',
      port: 8080,
    },
  });
});

test.after(async () => {
  if (testEnv) {
    await testEnv.cleanup();
  }
});

test.beforeEach(async () => {
  await testEnv.clearFirestore();
});

test('professionals: owner creates PENDING; patient cannot approve; admin approves; rejected can reapply', async () => {
  const proCtx = testEnv.authenticatedContext('pro_923017654321', { role: 'professional' });
  const patientCtx = testEnv.authenticatedContext('patient_923001234567', { role: 'patient' });
  const adminCtx = testEnv.authenticatedContext('admin_1', { role: 'admin' });

  const proDb = proCtx.firestore();
  const patientDb = patientCtx.firestore();
  const adminDb = adminCtx.firestore();

  // Professional can transition DRAFT stub (from /api/otp/verify) -> PENDING, but NOT -> APPROVED
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'professionals/pro_923017654321'), {
      id: 'pro_923017654321',
      fullName: '',
      status: 'DRAFT',
      avgRating: 0,
      totalRatings: 0,
      acceptingBookings: true,
    });
  });

  await assertFails(
    updateDoc(doc(proDb, 'professionals/pro_923017654321'), {
      status: 'APPROVED',
      fullName: 'Dr. Ayesha Khan',
    }),
  );

  await assertSucceeds(
    updateDoc(doc(proDb, 'professionals/pro_923017654321'), {
      fullName: 'Dr. Ayesha Khan',
      status: 'PENDING',
    }),
  );

  // Patient cannot read PENDING professional
  await assertFails(getDoc(doc(patientDb, 'professionals/pro_923017654321')));

  // Patient cannot approve a professional
  await assertFails(
    updateDoc(doc(patientDb, 'professionals/pro_923017654321'), {
      status: 'APPROVED',
    }),
  );

  // Professional cannot self-approve
  await assertFails(
    updateDoc(doc(proDb, 'professionals/pro_923017654321'), {
      status: 'APPROVED',
    }),
  );

  // Admin rejects, then professional re-applies (REJECTED -> PENDING)
  await assertSucceeds(
    updateDoc(doc(adminDb, 'professionals/pro_923017654321'), {
      status: 'REJECTED',
      rejectionReason: 'Invalid Photo',
    }),
  );

  await assertSucceeds(
    updateDoc(doc(proDb, 'professionals/pro_923017654321'), {
      status: 'PENDING',
      photoUrl: 'https://res.cloudinary.com/demo/image/upload/v1/new.jpg',
    }),
  );

  // Admin approves -> patient can now read
  await assertSucceeds(
    updateDoc(doc(adminDb, 'professionals/pro_923017654321'), {
      status: 'APPROVED',
    }),
  );
  const snap = await assertSucceeds(getDoc(doc(patientDb, 'professionals/pro_923017654321')));
  assert.equal(snap.data().status, 'APPROVED');
});

test('patients & privacy: owner/admin read only; others denied; secrets/otpSessions denied', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'patients/patient_1'), {
      id: 'patient_1',
      fullName: 'Ali Raza',
      status: 'ACTIVE',
    });
    await setDoc(doc(db, 'secrets/whatsapp'), { token: 'secret' });
    await setDoc(doc(db, 'otpSessions/hash1'), { codeHash: 'abc' });
  });

  const patient1 = testEnv.authenticatedContext('patient_1', { role: 'patient' }).firestore();
  const patient2 = testEnv.authenticatedContext('patient_2', { role: 'patient' }).firestore();
  const admin = testEnv.authenticatedContext('admin_1', { role: 'admin' }).firestore();

  await assertSucceeds(getDoc(doc(patient1, 'patients/patient_1')));
  await assertSucceeds(getDoc(doc(admin, 'patients/patient_1')));
  await assertFails(getDoc(doc(patient2, 'patients/patient_1')));

  // Patient owner can soft-delete ACTIVE -> DELETED; cannot delete another patient
  await assertFails(updateDoc(doc(patient2, 'patients/patient_1'), { status: 'DELETED' }));
  await assertSucceeds(updateDoc(doc(patient1, 'patients/patient_1'), { status: 'DELETED' }));

  // Secrets & OTP sessions blocked for everyone including admin client SDK
  await assertFails(getDoc(doc(admin, 'secrets/whatsapp')));
  await assertFails(setDoc(doc(admin, 'secrets/whatsapp'), { token: 'hack' }));
  await assertFails(getDoc(doc(patient1, 'otpSessions/hash1')));
});

test('appointments, slotLocks, anti-double-booking, and immutable reviews', async () => {
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'professionals/pro_1'), {
      id: 'pro_1',
      fullName: 'Dr. Bilal',
      status: 'APPROVED',
      acceptingBookings: true,
    });
  });

  const p1 = testEnv.authenticatedContext('patient_1', { role: 'patient' }).firestore();
  const p2 = testEnv.authenticatedContext('patient_2', { role: 'patient' }).firestore();
  const pro = testEnv.authenticatedContext('pro_1', { role: 'professional' }).firestore();

  // Patient 1 books via batch (appointment + slotLock)
  const batch1 = writeBatch(p1);
  batch1.set(doc(p1, 'appointments/appt_1'), {
    id: 'appt_1',
    bookingId: 'HC-261211-AB12',
    patientId: 'patient_1',
    professionalId: 'pro_1',
    date: '2026-12-12',
    slotTime: '10:00',
    status: 'PENDING',
  });
  batch1.set(doc(p1, 'slotLocks/pro_1_20261212_1000'), {
    professionalId: 'pro_1',
    date: '2026-12-12',
    slotTime: '10:00',
    appointmentId: 'appt_1',
    patientId: 'patient_1',
  });
  await assertSucceeds(batch1.commit());

  // Patient 2 cannot double-book same slot
  const batch2 = writeBatch(p2);
  batch2.set(doc(p2, 'appointments/appt_2'), {
    id: 'appt_2',
    bookingId: 'HC-261211-CD34',
    patientId: 'patient_2',
    professionalId: 'pro_1',
    date: '2026-12-12',
    slotTime: '10:00',
    status: 'PENDING',
  });
  batch2.set(doc(p2, 'slotLocks/pro_1_20261212_1000'), {
    professionalId: 'pro_1',
    date: '2026-12-12',
    slotTime: '10:00',
    appointmentId: 'appt_2',
    patientId: 'patient_2',
  });
  await assertFails(batch2.commit());

  // Patient 2 cannot read Patient 1's appointment
  await assertFails(getDoc(doc(p2, 'appointments/appt_1')));

  // Patient cannot review before COMPLETED
  await assertFails(
    setDoc(doc(p1, 'reviews/appt_1'), {
      id: 'appt_1',
      appointmentId: 'appt_1',
      patientId: 'patient_1',
      professionalId: 'pro_1',
      stars: 5,
      comment: 'Great!',
    }),
  );

  // Professional confirms then completes
  await assertSucceeds(updateDoc(doc(pro, 'appointments/appt_1'), { status: 'CONFIRMED' }));
  await assertSucceeds(updateDoc(doc(pro, 'appointments/appt_1'), { status: 'COMPLETED' }));

  // Patient reviews once (batch with appointment rating field + pro aggregate update)
  const reviewBatch = writeBatch(p1);
  reviewBatch.set(doc(p1, 'reviews/appt_1'), {
    id: 'appt_1',
    appointmentId: 'appt_1',
    patientId: 'patient_1',
    professionalId: 'pro_1',
    stars: 5,
    comment: 'Very caring, on time',
    createdAt: serverTimestamp(),
  });
  reviewBatch.update(doc(p1, 'appointments/appt_1'), {
    rating: { stars: 5, comment: 'Very caring, on time' },
  });
  reviewBatch.update(doc(p1, 'professionals/pro_1'), {
    avgRating: 5.0,
    totalRatings: 1,
    updatedAt: serverTimestamp(),
  });
  await assertSucceeds(reviewBatch.commit());

  // Patient cannot tamper with unrelated professional fields
  await assertFails(updateDoc(doc(p1, 'professionals/pro_1'), { feePKR: 100 }));

  // Review is immutable
  await assertFails(updateDoc(doc(p1, 'reviews/appt_1'), { stars: 1 }));
  await assertFails(deleteDoc(doc(p1, 'reviews/appt_1')));
});

test('auditLogs are append-only and notifications are recipient-scoped', async () => {
  const p1 = testEnv.authenticatedContext('patient_1', { role: 'patient' }).firestore();
  const p2 = testEnv.authenticatedContext('patient_2', { role: 'patient' }).firestore();
  const admin = testEnv.authenticatedContext('admin_1', { role: 'admin' }).firestore();

  await assertSucceeds(
    setDoc(doc(p1, 'auditLogs/log_1'), {
      actorUid: 'patient_1',
      action: 'BOOKING_CREATED',
    }),
  );
  await assertFails(updateDoc(doc(admin, 'auditLogs/log_1'), { action: 'TAMPERED' }));
  await assertFails(deleteDoc(doc(admin, 'auditLogs/log_1')));

  await assertSucceeds(
    setDoc(doc(p1, 'notifications/notif_1'), {
      toUid: 'pro_1',
      fromUid: 'patient_1',
      read: false,
    }),
  );
  await assertFails(getDoc(doc(p2, 'notifications/notif_1')));
});
