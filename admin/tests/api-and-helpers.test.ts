import { describe, expect, it } from 'vitest';
import { computeUpcomingSlotsForSeed } from '../api/_lib/bootstrap';
import { signCloudinaryParams } from '../api/_lib/cloudinary';
import { hashOtpCode, hashOtpSessionId, isDemoPhoneWhitelisted } from '../api/_lib/otp';
import {
  buildBookingId,
  normalizePkPhone,
  phoneToUidSuffix,
} from '../api/_lib/phone';
import { ADMIN_DICTIONARY } from '../src/i18n/dictionary';
import {
  buildAppointmentsCsv,
  buildCloudinaryDeliveryUrl,
  validateAdminPassword,
} from '../src/lib/helpers';
import type { Appointment } from '../src/types';

describe('Pakistani phone normalization & booking IDs', () => {
  it('normalizes 03XX-XXXXXXX, 03XXXXXXXXX, and +923XXXXXXXXX to E.164', () => {
    expect(normalizePkPhone('0300-1234567')).toBe('+923001234567');
    expect(normalizePkPhone('03017654321')).toBe('+923017654321');
    expect(normalizePkPhone('+923021112223')).toBe('+923021112223');
    expect(normalizePkPhone('923331112233')).toBe('+923331112233');
    expect(normalizePkPhone('021-1234567')).toBeNull();
    expect(normalizePkPhone('12345')).toBeNull();
  });

  it('derives deterministic UID suffix & HC-YYMMDD-XXXX booking ID', () => {
    expect(phoneToUidSuffix('+923001234567')).toBe('923001234567');
    const bid = buildBookingId(new Date('2026-12-11T10:00:00Z'));
    expect(bid).toMatch(/^HC-261211-[A-Z0-9]{4}$/);
  });
});

describe('OTP hashing, session IDs, and demo whitelist', () => {
  it('hashes OTP deterministically per phone + role + salt', () => {
    const h1 = hashOtpCode('123456', '+923001234567', 'patient', 'saltA');
    const h2 = hashOtpCode('123456', '+923001234567', 'professional', 'saltA');
    expect(h1).not.toBe(h2);
    expect(hashOtpSessionId('+923001234567', 'patient')).not.toBe(
      hashOtpSessionId('+923001234567', 'professional'),
    );
  });

  it('matches whitelisted demo numbers regardless of formatting', () => {
    const whitelist = ['0300-1234567', '0301-7654321', '0302-1112223'];
    expect(isDemoPhoneWhitelisted('+923001234567', whitelist)).toBe(true);
    expect(isDemoPhoneWhitelisted('+923999999999', whitelist)).toBe(false);
  });
});

describe('Cloudinary signing & delivery helpers', () => {
  it('generates deterministic SHA-1 upload signature and delivery URL', () => {
    const sig = signCloudinaryParams(
      { folder: 'homigo/professionals/pro_1', public_id: 'photo', timestamp: 1700000000 },
      'test_secret',
    );
    expect(sig).toHaveLength(40);
    expect(buildCloudinaryDeliveryUrl('demo-cloud', 'homigo/pro/photo', 200, 200)).toBe(
      'https://res.cloudinary.com/demo-cloud/image/upload/f_auto,q_auto,c_fill,g_face,w_200,h_200/homigo/pro/photo',
    );
  });
});

describe('Admin helpers, seed dates, and i18n completeness', () => {
  it('validates >= 8 chars + 1 digit password rule', () => {
    expect(validateAdminPassword('Admin@123')).toBe(true);
    expect(validateAdminPassword('abcdefgh')).toBe(false);
    expect(validateAdminPassword('Pass1')).toBe(false);
  });

  it('exports RFC-4180 escaped CSV rows for appointments', () => {
    const sample: Appointment[] = [
      {
        id: 'a1',
        bookingId: 'HC-261211-1001',
        patientId: 'p1',
        patientName: 'Ali, Raza',
        professionalId: 'pro1',
        professionalName: 'Dr. "Ayesha" Khan',
        specialty: 'General Physician',
        forWhom: 'SELF',
        date: '2026-12-12',
        slotTime: '11:00',
        status: 'CONFIRMED',
        feePKR: 2500,
      },
    ];
    const csv = buildAppointmentsCsv(sample);
    expect(csv).toContain('"Ali, Raza"');
    expect(csv).toContain('"Dr. ""Ayesha"" Khan"');
  });

  it('computes upcoming Karachi seed dates', () => {
    const out = computeUpcomingSlotsForSeed(new Date('2026-12-11T10:00:00Z'));
    expect(out.todayYmd).toMatch(/^\d{4}-\d{2}-\d{2}$/);
    expect(out.tomorrowYmd).not.toBe(out.todayYmd);
  });

  it('has a non-empty Urdu value for every English Admin dictionary key', () => {
    const enKeys = Object.keys(ADMIN_DICTIONARY.en) as Array<
      keyof typeof ADMIN_DICTIONARY.en
    >;
    for (const key of enKeys) {
      expect(ADMIN_DICTIONARY.ur[key]).toBeTruthy();
    }
  });
});
