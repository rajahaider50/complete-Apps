import crypto from 'node:crypto';
import type { DecodedIdToken } from 'firebase-admin/auth';
import { deleteApp, initializeApp as initializeClientApp } from 'firebase/app';
import {
  connectAuthEmulator,
  getAuth as getClientAuth,
  signInWithCustomToken,
} from 'firebase/auth';
import {
  collection,
  connectFirestoreEmulator,
  doc,
  getDoc,
  getDocs,
  getFirestore,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';
import { describe, expect, it } from 'vitest';
import { runBootstrap } from '../api/_lib/bootstrap';
import { getAdminDb } from '../api/_lib/firebaseAdmin';
import {
  handleProfessionalStatus,
  handleUploadSign,
} from '../api/_lib/handlers';
import { handleOtpSend, handleOtpVerify } from '../api/_lib/otp';

const PROJECT_ID = 'homigo-care-rules-test';

function makeDecodedToken(uid: string, role: string): DecodedIdToken {
  return {
    aud: PROJECT_ID,
    auth_time: Math.floor(Date.now() / 1000),
    exp: Math.floor(Date.now() / 1000) + 3600,
    firebase: { identities: {}, sign_in_provider: 'custom' },
    iat: Math.floor(Date.now() / 1000),
    iss: `https://securetoken.google.com/${PROJECT_ID}`,
    sub: uid,
    uid,
    role,
  };
}

function createEmulatorClient(name: string) {
  const app = initializeClientApp(
    {
      apiKey: 'demo-api-key',
      projectId: PROJECT_ID,
      authDomain: `${PROJECT_ID}.firebaseapp.com`,
    },
    name,
  );
  const auth = getClientAuth(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', {
    disableWarnings: true,
  });
  const db = getFirestore(app);
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
  return { app, auth, db };
}

const hasEmulator = Boolean(process.env.FIRESTORE_EMULATOR_HOST);

describe.skipIf(!hasEmulator)(
  'Stage 4 Full 10-Minute Pitch Flow Integration QA (Admin + Pro + Patient)',
  () => {
    it(
      'executes bootstrap -> pro signup/approval -> patient consent/discovery -> booking/conflict/reschedule -> complete/review -> soft-delete -> demo reset',
      async () => {
        const { privateKey } = crypto.generateKeyPairSync('rsa', {
          modulusLength: 2048,
          publicKeyEncoding: { type: 'spki', format: 'pem' },
          privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
        });

        process.env.FIREBASE_PROJECT_ID = PROJECT_ID;
        process.env.FIREBASE_CLIENT_EMAIL = `firebase-adminsdk@${PROJECT_ID}.iam.gserviceaccount.com`;
        process.env.FIREBASE_PRIVATE_KEY = privateKey;
        process.env.FIREBASE_DATABASE_URL = `http://127.0.0.1:9000/?ns=${PROJECT_ID}-default-rtdb`;
        process.env.OTP_SALT = 'stage4-pitch-flow-salt';
        process.env.CLOUDINARY_CLOUD_NAME = 'demo-cloud';
        process.env.CLOUDINARY_API_KEY = '123456';
        process.env.CLOUDINARY_API_SECRET = 'demo-secret';

        // 1. Admin Bootstrap + Demo Seed
        const boot = await runBootstrap({ seed: true });
        expect(boot.ok).toBe(true);
        const adminDb = getAdminDb();

        // Ensure Demo Mode ON
        await adminDb
          .collection('settings')
          .doc('app')
          .set({ demoMode: true }, { merge: true });

        const proClient = createEmulatorClient('stage4-pro');
        const patient1Client = createEmulatorClient('stage4-patient-1');
        const patient2Client = createEmulatorClient('stage4-patient-2');

        try {
          // 2. Professional OTP -> Sign in -> DRAFT -> PENDING -> Admin APPROVE
          const proSend = await handleOtpSend('0309-7778899', 'professional');
          expect(proSend.ok).toBe(true);
          const proVerify = await handleOtpVerify(
            '0309-7778899',
            '123456',
            'professional',
          );
          expect(proVerify.ok).toBe(true);
          const proUid = String(proVerify.data?.uid);
          expect(proUid).toBe('pro_923097778899');

          await signInWithCustomToken(
            proClient.auth,
            String(proVerify.data?.customToken),
          );

          const uploadSignRes = await handleUploadSign(
            makeDecodedToken(proUid, 'professional'),
            { purpose: 'doc', docType: 'CNIC' },
          );
          expect(uploadSignRes.status).toBe(200);

          await updateDoc(doc(proClient.db, 'professionals', proUid), {
            fullName: 'Dr. Hina Zafar',
            city: 'Lahore',
            gender: 'female',
            age: 31,
            professionType: 'doctor',
            specialty: 'General Physician',
            feePKR: 2200,
            experienceYears: 6,
            workMode: 'home',
            status: 'PENDING',
            acceptingBookings: true,
            availability: {
              days: [1, 2, 3, 4, 5, 6, 7],
              startTime: '09:00',
              endTime: '18:00',
              slotMinutes: 30,
              offDates: [],
            },
          });

          // Admin approves Dr. Hina Zafar
          const approveRes = await handleProfessionalStatus(
            makeDecodedToken(String(boot.adminUid), 'admin'),
            { professionalId: proUid, action: 'APPROVE' },
          );
          expect(approveRes.status).toBe(200);

          // 3. Patient 1 OTP -> Consent -> Profile + Family Member -> Discovery
          const p1Send = await handleOtpSend('0300-8889900', 'patient');
          expect(p1Send.ok).toBe(true);
          const p1Verify = await handleOtpVerify(
            '0300-8889900',
            '123456',
            'patient',
          );
          expect(p1Verify.ok).toBe(true);
          const p1Uid = String(p1Verify.data?.uid);

          await signInWithCustomToken(
            patient1Client.auth,
            String(p1Verify.data?.customToken),
          );

          await updateDoc(doc(patient1Client.db, 'patients', p1Uid), {
            consents: {
              terms: true,
              privacy: true,
              at: new Date().toISOString(),
            },
            fullName: 'Usman Tariq',
            city: 'Lahore',
            age: 36,
            gender: 'male',
            avatarStyle: 'avatar_02',
            medicalNotes: 'Mild hypertension',
            emergencyContact: { name: 'Tariq Sahib', phone: '+923001119999' },
          });

          await setDoc(
            doc(patient1Client.db, 'patients', p1Uid, 'familyMembers', 'fm_1'),
            {
              id: 'fm_1',
              name: 'Amna Bibi',
              relation: 'Mother',
              age: 64,
              gender: 'female',
            },
          );

          const approvedPros = await getDocs(
            query(
              collection(patient1Client.db, 'professionals'),
              where('status', '==', 'APPROVED'),
            ),
          );
          expect(approvedPros.docs.some((d) => d.id === proUid)).toBe(true);

          // 4. Patient 1 books 14:00 slot; Patient 2 hits slotLock conflict
          const dateYmd = '2026-12-20';
          const lock1400 = `${proUid}_20261220_1400`;
          const bookBatch = writeBatch(patient1Client.db);
          bookBatch.set(doc(patient1Client.db, 'appointments', 'appt_pitch_1'), {
            id: 'appt_pitch_1',
            bookingId: 'HC-261220-PT01',
            patientId: p1Uid,
            professionalId: proUid,
            date: dateYmd,
            slotTime: '14:00',
            status: 'PENDING',
            forWhom: 'family',
            familyName: 'Amna Bibi',
            feePKR: 2200,
          });
          bookBatch.set(doc(patient1Client.db, 'slotLocks', lock1400), {
            professionalId: proUid,
            date: dateYmd,
            slotTime: '14:00',
            appointmentId: 'appt_pitch_1',
            patientId: p1Uid,
          });
          await bookBatch.commit();

          // Patient 2 OTP + sign-in + double-booking rejection
          await handleOtpSend('0301-9990011', 'patient');
          const p2Verify = await handleOtpVerify(
            '0301-9990011',
            '123456',
            'patient',
          );
          const p2Uid = String(p2Verify.data?.uid);
          await signInWithCustomToken(
            patient2Client.auth,
            String(p2Verify.data?.customToken),
          );

          const conflictBatch = writeBatch(patient2Client.db);
          conflictBatch.set(
            doc(patient2Client.db, 'appointments', 'appt_pitch_conflict'),
            {
              id: 'appt_pitch_conflict',
              bookingId: 'HC-261220-PT02',
              patientId: p2Uid,
              professionalId: proUid,
              date: dateYmd,
              slotTime: '14:00',
              status: 'PENDING',
            },
          );
          conflictBatch.set(doc(patient2Client.db, 'slotLocks', lock1400), {
            professionalId: proUid,
            date: dateYmd,
            slotTime: '14:00',
            appointmentId: 'appt_pitch_conflict',
            patientId: p2Uid,
          });
          await expect(conflictBatch.commit()).rejects.toThrow();

          // 5. Patient 1 reschedules 14:00 -> 15:00
          const lock1500 = `${proUid}_20261220_1500`;
          const rescheduleBatch = writeBatch(patient1Client.db);
          rescheduleBatch.delete(doc(patient1Client.db, 'slotLocks', lock1400));
          rescheduleBatch.set(doc(patient1Client.db, 'slotLocks', lock1500), {
            professionalId: proUid,
            date: dateYmd,
            slotTime: '15:00',
            appointmentId: 'appt_pitch_1',
            patientId: p1Uid,
          });
          rescheduleBatch.update(
            doc(patient1Client.db, 'appointments', 'appt_pitch_1'),
            {
              slotTime: '15:00',
              status: 'PENDING',
            },
          );
          await rescheduleBatch.commit();

          // 6. Professional accepts then completes
          await updateDoc(doc(proClient.db, 'appointments', 'appt_pitch_1'), {
            status: 'CONFIRMED',
          });
          await updateDoc(doc(proClient.db, 'appointments', 'appt_pitch_1'), {
            status: 'COMPLETED',
          });

          // 7. Patient 1 rates 5 stars + verifies pro aggregate updated
          const rateBatch = writeBatch(patient1Client.db);
          rateBatch.set(doc(patient1Client.db, 'reviews', 'appt_pitch_1'), {
            id: 'appt_pitch_1',
            appointmentId: 'appt_pitch_1',
            patientId: p1Uid,
            professionalId: proUid,
            stars: 5,
            comment: 'Prompt and very caring home visit.',
            createdAt: serverTimestamp(),
          });
          rateBatch.update(
            doc(patient1Client.db, 'appointments', 'appt_pitch_1'),
            {
              rating: {
                stars: 5,
                comment: 'Prompt and very caring home visit.',
              },
            },
          );
          rateBatch.update(doc(patient1Client.db, 'professionals', proUid), {
            avgRating: 5.0,
            totalRatings: 1,
            updatedAt: serverTimestamp(),
          });
          await rateBatch.commit();

          const updatedProSnap = await getDoc(
            doc(patient1Client.db, 'professionals', proUid),
          );
          expect(updatedProSnap.data()?.avgRating).toBe(5.0);
          expect(updatedProSnap.data()?.totalRatings).toBe(1);

          // 8. Patient 1 books 16:00 -> cancels (releases lock) -> soft deletes account
          const lock1600 = `${proUid}_20261220_1600`;
          const book2 = writeBatch(patient1Client.db);
          book2.set(doc(patient1Client.db, 'appointments', 'appt_pitch_2'), {
            id: 'appt_pitch_2',
            bookingId: 'HC-261220-PT03',
            patientId: p1Uid,
            professionalId: proUid,
            date: dateYmd,
            slotTime: '16:00',
            status: 'PENDING',
          });
          book2.set(doc(patient1Client.db, 'slotLocks', lock1600), {
            professionalId: proUid,
            date: dateYmd,
            slotTime: '16:00',
            appointmentId: 'appt_pitch_2',
            patientId: p1Uid,
          });
          await book2.commit();

          const cancelBatch = writeBatch(patient1Client.db);
          cancelBatch.update(
            doc(patient1Client.db, 'appointments', 'appt_pitch_2'),
            { status: 'CANCELLED' },
          );
          cancelBatch.delete(doc(patient1Client.db, 'slotLocks', lock1600));
          await cancelBatch.commit();

          await updateDoc(doc(patient1Client.db, 'patients', p1Uid), {
            status: 'DELETED',
          });
          const deletedPatient = await getDoc(
            doc(patient1Client.db, 'patients', p1Uid),
          );
          expect(deletedPatient.data()?.status).toBe('DELETED');

          // 9. Admin Reset Demo Data restores clean baseline
          const resetRes = await runBootstrap({
            reset: true,
            confirm: 'RESET',
            seed: true,
          });
          expect(resetRes.ok).toBe(true);
          const restoredPros = await adminDb.collection('professionals').get();
          expect(restoredPros.size).toBe(13);
        } finally {
          await Promise.all([
            deleteApp(proClient.app),
            deleteApp(patient1Client.app),
            deleteApp(patient2Client.app),
          ]);
        }
      },
      30000,
    );
  },
);
