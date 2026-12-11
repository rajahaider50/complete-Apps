import crypto from 'node:crypto';
import type { DecodedIdToken } from 'firebase-admin/auth';
import { initializeApp as initializeClientApp } from 'firebase/app';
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
  where,
} from 'firebase/firestore';
import { describe, expect, it } from 'vitest';
import { runBootstrap } from '../api/_lib/bootstrap';
import { getAdminDb } from '../api/_lib/firebaseAdmin';
import {
  handleNotify,
  handleProfessionalStatus,
  handleUploadSign,
} from '../api/_lib/handlers';
import { handleOtpSend, handleOtpVerify } from '../api/_lib/otp';

const PROJECT_ID = 'homigo-care-rules-test';

function makeFakeDecodedToken(uid: string, role: string): DecodedIdToken {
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

const hasEmulator = Boolean(process.env.FIRESTORE_EMULATOR_HOST);

describe.skipIf(!hasEmulator)(
  'Stage 1 E2E Emulator Proof: Bootstrap -> OTP -> Custom Token -> Firestore Access',
  () => {
    it('completes bootstrap/seed, OTP rules, custom-token sign-in, upload-sign, notify 403, and approval flow', async () => {
      // Generate ephemeral RSA test key solely for local Firebase Auth Emulator custom-token minting
      const { privateKey } = crypto.generateKeyPairSync('rsa', {
        modulusLength: 2048,
        publicKeyEncoding: { type: 'spki', format: 'pem' },
        privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
      });

      process.env.FIREBASE_PROJECT_ID = PROJECT_ID;
      process.env.FIREBASE_CLIENT_EMAIL = `firebase-adminsdk@${PROJECT_ID}.iam.gserviceaccount.com`;
      process.env.FIREBASE_PRIVATE_KEY = privateKey;
      process.env.FIREBASE_DATABASE_URL = `http://127.0.0.1:9000/?ns=${PROJECT_ID}-default-rtdb`;
      process.env.OTP_SALT = 'test-otp-salt-emulator';
      process.env.CLOUDINARY_CLOUD_NAME = 'demo-cloud';
      process.env.CLOUDINARY_API_KEY = '123456';
      process.env.CLOUDINARY_API_SECRET = 'demo-secret';

      // 1. Bootstrap + seed
      const boot = await runBootstrap({ seed: true });
      expect(boot.ok).toBe(true);

      const adminDb = getAdminDb();
      const seededPros = await adminDb.collection('professionals').get();
      expect(seededPros.size).toBe(13);

      // 2. OTP Send (Demo Mode ON) + Resend Cooldown
      const send1 = await handleOtpSend('0309-5551122', 'professional');
      expect(send1.ok).toBe(true);
      expect(send1.data?.demo).toBe(true);
      expect(send1.data?.hint).toBe('123456');

      const send2 = await handleOtpSend('0309-5551122', 'professional');
      expect(send2.ok).toBe(false);
      expect(send2.code).toBe('OTP_COOLDOWN');

      // 3. OTP Live Mode wrong attempts -> OTP_INVALID -> OTP_LOCKED
      await adminDb
        .collection('settings')
        .doc('app')
        .set({ demoMode: false }, { merge: true });
      const liveSend = await handleOtpSend('0308-4443322', 'patient');
      expect(liveSend.ok).toBe(true);
      expect(liveSend.data?.hint).toBeUndefined();

      for (let i = 0; i < 4; i += 1) {
        const wrong = await handleOtpVerify('0308-4443322', '000000', 'patient');
        expect(wrong.ok).toBe(false);
        expect(wrong.code).toBe('OTP_INVALID');
      }
      const locked = await handleOtpVerify('0308-4443322', '000000', 'patient');
      expect(locked.ok).toBe(false);
      expect(locked.code).toBe('OTP_LOCKED');

      // Switch back to Demo Mode ON for pitch flow test
      await adminDb
        .collection('settings')
        .doc('app')
        .set({ demoMode: true }, { merge: true });

      // 4. Verify Demo Pending Professional (0302-1112223) -> custom token -> Auth Emulator signInWithCustomToken -> Firestore access
      const verifyRes = await handleOtpVerify('0302-1112223', '123456', 'professional');
      expect(verifyRes.ok).toBe(true);
      const customToken = String(verifyRes.data?.customToken || '');
      expect(customToken.length).toBeGreaterThan(20);
      expect(verifyRes.data?.uid).toBe('pro_923021112223');

      const clientApp = initializeClientApp({
        apiKey: 'demo-api-key',
        projectId: PROJECT_ID,
        authDomain: `${PROJECT_ID}.firebaseapp.com`,
      });
      const clientAuth = getClientAuth(clientApp);
      connectAuthEmulator(clientAuth, 'http://127.0.0.1:9099', {
        disableWarnings: true,
      });

      const clientDb = getFirestore(clientApp);
      connectFirestoreEmulator(clientDb, '127.0.0.1', 8080);

      const cred = await signInWithCustomToken(clientAuth, customToken);
      expect(cred.user.uid).toBe('pro_923021112223');

      // Professional reads own PENDING profile from Firestore Emulator
      const ownSnap = await getDoc(
        doc(clientDb, 'professionals', 'pro_923021112223'),
      );
      expect(ownSnap.exists()).toBe(true);
      expect(ownSnap.data()?.status).toBe('PENDING');

      // 5. Upload sign role check: patient cannot sign pro 'photo', professional can
      const badUpload = await handleUploadSign(
        makeFakeDecodedToken('patient_1', 'patient'),
        { purpose: 'photo' },
      );
      expect(badUpload.status).toBe(403);

      const goodUpload = await handleUploadSign(
        makeFakeDecodedToken('pro_923021112223', 'professional'),
        { purpose: 'doc', docType: 'CNIC' },
      );
      expect(goodUpload.status).toBe(200);
      expect(goodUpload.body.type).toBe('authenticated');

      // 6. Notify 403 check: caller not a party to appt_demo_1
      const notifyForbidden = await handleNotify(
        makeFakeDecodedToken('patient_intruder', 'patient'),
        { event: 'BOOKING_CONFIRMED', refId: 'appt_demo_1' },
      );
      expect(notifyForbidden.status).toBe(403);

      // 7. Admin approves Dr. Sara Malik -> approved count increases and patient query finds her
      const approveOut = await handleProfessionalStatus(
        makeFakeDecodedToken(String(boot.adminUid), 'admin'),
        { professionalId: 'pro_923021112223', action: 'APPROVE' },
      );
      expect(approveOut.status).toBe(200);

      const approvedSnap = await getDocs(
        query(collection(clientDb, 'professionals'), where('status', '==', 'APPROVED')),
      );
      expect(approvedSnap.size).toBe(11);
    });
  },
);
