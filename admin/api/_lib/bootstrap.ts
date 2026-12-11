import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import {
  CITIES,
  DEFAULT_DISCLAIMER,
  SPECIALTIES_BY_TYPE,
} from '../../src/types.js';
import { getAdminAuth, getAdminDb, getAdminRtdb } from './firebaseAdmin.js';
import { addDays, formatDateYmd, getKarachiNow } from './phone.js';

export interface BootstrapOptions {
  seed?: boolean;
  reset?: boolean;
  confirm?: string;
  actorUid?: string;
}

const DEMO_PHOTO_URLS = [
  '/admin/homigo_logo_stacked.png',
];

function buildDefaultAvailability() {
  return {
    days: [1, 2, 3, 4, 5, 6], // Mon-Sat
    startTime: '10:00',
    endTime: '18:00',
    slotMinutes: 30,
    offDates: [] as string[],
  };
}

/**
 * Computes a Karachi date today or upcoming where today still has >= 3 free 30-min slots
 * (or tomorrow if current Karachi time is past 16:00).
 */
export function computeUpcomingSlotsForSeed(nowKarachi: Date = getKarachiNow()): {
  todayYmd: string;
  tomorrowYmd: string;
  yesterdayYmd: string;
  todaySlotStart: string;
} {
  const todayYmd = formatDateYmd(nowKarachi);
  const tomorrowYmd = formatDateYmd(addDays(nowKarachi, 1));
  const yesterdayYmd = formatDateYmd(addDays(nowKarachi, -1));
  const hour = nowKarachi.getHours();
  // Ensure slots listed in sample bookings don't block >=3 free slots today
  const todaySlotStart = hour < 14 ? '16:30' : '17:00';
  return { todayYmd, tomorrowYmd, yesterdayYmd, todaySlotStart };
}

async function clearDemoCollections(): Promise<number> {
  const db = getAdminDb();
  const collections = [
    'professionals',
    'patients',
    'appointments',
    'slotLocks',
    'reviews',
    'notifications',
  ];
  let deleted = 0;

  for (const col of collections) {
    const snap = await db.collection(col).limit(500).get();
    if (snap.empty) continue;
    const batch = db.batch();
    for (const docSnap of snap.docs) {
      if (col === 'patients') {
        const famSnap = await docSnap.ref.collection('familyMembers').get();
        famSnap.docs.forEach((f) => batch.delete(f.ref));
      }
      batch.delete(docSnap.ref);
      deleted += 1;
    }
    await batch.commit();
  }

  const rtdb = getAdminRtdb();
  if (rtdb) {
    await rtdb.ref('presence').set({});
    await rtdb.ref('liveActivity').set({});
  }

  return deleted;
}

export async function runBootstrap(
  opts: BootstrapOptions,
): Promise<Record<string, unknown>> {
  const db = getAdminDb();
  const auth = getAdminAuth();
  const rtdb = getAdminRtdb();

  if (opts.reset) {
    if (opts.confirm !== 'RESET') {
      throw new Error('Reset requires confirm: "RESET".');
    }
    await clearDemoCollections();
  }

  // 1. Create or update Admin user
  const adminEmail = (process.env.ADMIN_EMAIL || 'admin@homigocare.pk').trim();
  const adminPassword = (process.env.ADMIN_PASSWORD || 'Admin@123').trim();
  let adminUid = '';
  try {
    const existing = await auth.getUserByEmail(adminEmail);
    adminUid = existing.uid;
    await auth.updateUser(adminUid, {
      password: adminPassword,
      displayName: 'HOMIGO Admin',
      disabled: false,
    });
  } catch {
    try {
      const created = await auth.createUser({
        email: adminEmail,
        password: adminPassword,
        displayName: 'HOMIGO Admin',
      });
      adminUid = created.uid;
    } catch {
      const existing = await auth.getUserByEmail(adminEmail);
      adminUid = existing.uid;
    }
  }

  await auth.setCustomUserClaims(adminUid, { role: 'admin' });

  await db.collection('admins').doc(adminUid).set(
    {
      id: adminUid,
      name: 'HOMIGO Admin',
      email: adminEmail,
      role: 'ADMIN',
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  // 2. Write settings/app (preserve existing edits on re-run unless reset)
  const appRef = db.collection('settings').doc('app');
  const appSnap = await appRef.get();
  if (!appSnap.exists || opts.reset) {
    await appRef.set({
      demoMode: true,
      demoPhones: ['0300-1234567', '0301-7654321', '0302-1112223'],
      allowEarlyComplete: true,
      defaultLanguage: 'en',
      disclaimer: DEFAULT_DISCLAIMER,
      emergencyNumber: '1122',
      maintenanceMessage: '',
      notifyEmail: true,
      notifyWhatsapp: false,
      updatedAt: FieldValue.serverTimestamp(),
    });
  }

  // 3. Write settings/integrations (non-secret only)
  const intRef = db.collection('settings').doc('integrations');
  const intSnap = await intRef.get();
  if (!intSnap.exists || opts.reset) {
    await intRef.set({
      cloudinary: {
        cloudName: process.env.CLOUDINARY_CLOUD_NAME?.trim() || '',
        presets: 'signed-upload',
      },
      emailjs: {
        serviceId: process.env.EMAILJS_SERVICE_ID?.trim() || '',
        templateId: process.env.EMAILJS_TEMPLATE_ID?.trim() || '',
        publicKey: process.env.EMAILJS_PUBLIC_KEY?.trim() || '',
        dailyCap: 20,
        events: {
          proApproved: true,
          proRejected: true,
          bookingConfirmed: true,
          bookingCancelled: true,
          appointmentDeclined: true,
        },
      },
      whatsapp: {
        baseUrl: process.env.WHATSAPP_BASE_URL?.trim() || '',
        path: '/send-message',
        authHeader: 'Authorization',
        senderNumber: '+923000000000',
        template:
          'Your HOMIGO CARE verification code is {{code}}. Valid for 5 minutes.',
        sendWhatsappInDemo: false,
      },
      firebase: {
        projectId: process.env.FIREBASE_PROJECT_ID?.trim() || '',
      },
      updatedAt: FieldValue.serverTimestamp(),
    });
  }

  // 4. Write config/cities and config/specialties (§13.1)
  await db.collection('config').doc('cities').set({
    items: CITIES,
    updatedAt: FieldValue.serverTimestamp(),
  });

  const specialtyItems = Object.entries(SPECIALTIES_BY_TYPE).flatMap(
    ([professionType, list]) =>
      list.map((name) => ({
        id: name.toLowerCase().replace(/[^a-z0-9]+/g, '_'),
        en: name,
        ur: name,
        icon: 'stethoscope',
        professionType,
      })),
  );
  await db.collection('config').doc('specialties').set({
    items: specialtyItems,
    byType: SPECIALTIES_BY_TYPE,
    updatedAt: FieldValue.serverTimestamp(),
  });

  let seededCounts: Record<string, number> | null = null;

  if (opts.seed || opts.reset) {
    seededCounts = await seedDemoDataset(adminUid);
  }

  if (rtdb) {
    const presenceRef = rtdb.ref('presence/admin_system');
    await presenceRef.set({ online: true, lastSeen: Date.now() });
    await rtdb.ref('liveActivity').push({
      text: opts.seed
        ? 'System initialized & demo data seeded'
        : 'System configuration initialized',
      type: 'SYSTEM',
      at: Date.now(),
    });
  }

  await db.collection('auditLogs').add({
    actorUid: opts.actorUid || adminUid,
    actorRole: 'admin',
    action: opts.reset ? 'DEMO_RESET' : opts.seed ? 'DEMO_SEEDED' : 'SYSTEM_INIT',
    targetType: 'system',
    targetId: 'bootstrap',
    summary: opts.reset
      ? 'Reset & re-seeded demo data'
      : opts.seed
        ? 'Initialized system & loaded demo seed data'
        : 'Initialized system config and admin claim',
    meta: { seed: Boolean(opts.seed), reset: Boolean(opts.reset) },
    createdAt: FieldValue.serverTimestamp(),
  });

  return {
    ok: true,
    adminUid,
    adminEmail,
    seeded: seededCounts,
    photoFallbackNote: DEMO_PHOTO_URLS[0],
  };
}

async function seedDemoDataset(adminUid: string): Promise<Record<string, number>> {
  const db = getAdminDb();
  const rtdb = getAdminRtdb();
  const nowIso = new Date().toISOString();
  const { todayYmd, tomorrowYmd, yesterdayYmd, todaySlotStart } =
    computeUpcomingSlotsForSeed();

  const pros = [
    {
      id: 'pro_923017654321',
      fullName: 'Dr. Ayesha Khan',
      phone: '+923017654321',
      email: 'ayesha.demo@homigocare.pk',
      gender: 'FEMALE',
      city: 'Lahore',
      age: 34,
      professionType: 'DOCTOR',
      specialty: 'General Physician',
      licenseNo: 'PMDC-48120-P (DEMO)',
      experienceYears: 8,
      workMode: 'BOTH',
      feePKR: 2500,
      bio: 'DEMO profile: General Physician offering calm, thorough home consultations in Lahore.',
      status: 'APPROVED',
      avgRating: 4.8,
      totalRatings: 2,
    },
    {
      id: 'pro_923002223344',
      fullName: 'Dr. Bilal Ahmed',
      phone: '+923002223344',
      email: 'bilal.demo@homigocare.pk',
      gender: 'MALE',
      city: 'Karachi',
      age: 41,
      professionType: 'DOCTOR',
      specialty: 'Cardiologist',
      licenseNo: 'PMDC-31904-S (DEMO)',
      experienceYears: 12,
      workMode: 'HOME',
      feePKR: 4000,
      bio: 'DEMO profile: Senior Cardiologist providing home cardiac follow-ups in Karachi.',
      status: 'APPROVED',
      avgRating: 4.9,
      totalRatings: 2,
    },
    {
      id: 'pro_923331112233',
      fullName: 'Nurse Fatima Raza',
      phone: '+923331112233',
      gender: 'FEMALE',
      city: 'Islamabad',
      age: 30,
      professionType: 'NURSE',
      specialty: 'Home Care Nurse',
      licenseNo: 'PNC-22918 (DEMO)',
      experienceYears: 6,
      workMode: 'HOME',
      feePKR: 1800,
      bio: 'DEMO profile: Registered Home Care Nurse for post-operative care and vitals.',
      status: 'APPROVED',
      avgRating: 4.7,
      totalRatings: 1,
    },
    {
      id: 'pro_923215556677',
      fullName: 'Dr. Usman Ali',
      phone: '+923215556677',
      gender: 'MALE',
      city: 'Rawalpindi',
      age: 31,
      professionType: 'PHYSIOTHERAPIST',
      specialty: 'Sports Physio',
      licenseNo: 'PPTA-11820 (DEMO)',
      experienceYears: 5,
      workMode: 'BOTH',
      feePKR: 2200,
      bio: 'DEMO profile: Sports & orthopedic rehabilitation specialist.',
      status: 'APPROVED',
      avgRating: 4.6,
      totalRatings: 1,
    },
    {
      id: 'pro_923451234001',
      fullName: 'Dr. Sana Tariq',
      phone: '+923451234001',
      gender: 'FEMALE',
      city: 'Lahore',
      age: 36,
      professionType: 'DOCTOR',
      specialty: 'Pediatrician',
      licenseNo: 'PMDC-52011-P (DEMO)',
      experienceYears: 9,
      workMode: 'HOME',
      feePKR: 2800,
      bio: 'DEMO profile: Pediatric home visits for newborn and child wellness checks.',
      status: 'APPROVED',
      avgRating: 4.9,
      totalRatings: 1,
    },
    {
      id: 'pro_923009998877',
      fullName: 'Dr. Kamran Qureshi',
      phone: '+923009998877',
      gender: 'MALE',
      city: 'Karachi',
      age: 38,
      professionType: 'DOCTOR',
      specialty: 'Orthopedic',
      licenseNo: 'PMDC-44810-S (DEMO)',
      experienceYears: 10,
      workMode: 'CLINIC',
      feePKR: 3500,
      bio: 'DEMO profile: Joint, mobility, and fracture recovery consultations.',
      status: 'APPROVED',
      avgRating: 4.7,
      totalRatings: 1,
    },
    {
      id: 'pro_923124445566',
      fullName: 'Nurse Zainab Bibi',
      phone: '+923124445566',
      gender: 'FEMALE',
      city: 'Rawalpindi',
      age: 33,
      professionType: 'NURSE',
      specialty: 'Elderly Care Nurse',
      licenseNo: 'PNC-34019 (DEMO)',
      experienceYears: 7,
      workMode: 'HOME',
      feePKR: 1600,
      bio: 'DEMO profile: Dedicated elderly home nursing & medication management.',
      status: 'APPROVED',
      avgRating: 4.8,
      totalRatings: 1,
    },
    {
      id: 'pro_923347778899',
      fullName: 'Dr. Hira Siddiqui',
      phone: '+923347778899',
      gender: 'FEMALE',
      city: 'Islamabad',
      age: 35,
      professionType: 'DOCTOR',
      specialty: 'Dermatologist',
      licenseNo: 'PMDC-60231-I (DEMO)',
      experienceYears: 8,
      workMode: 'BOTH',
      feePKR: 3000,
      bio: 'DEMO profile: Clinical dermatology & skin allergy consultations.',
      status: 'APPROVED',
      avgRating: 4.5,
      totalRatings: 1,
    },
    {
      id: 'pro_923046667788',
      fullName: 'Amna Farooq',
      phone: '+923046667788',
      gender: 'FEMALE',
      city: 'Lahore',
      age: 29,
      professionType: 'PHYSIOTHERAPIST',
      specialty: 'Neuro Physio',
      licenseNo: 'PPTA-20911 (DEMO)',
      experienceYears: 4,
      workMode: 'HOME',
      feePKR: 2000,
      bio: 'DEMO profile: Stroke & neurological home physiotherapy sessions.',
      status: 'APPROVED',
      avgRating: 4.7,
      totalRatings: 0,
    },
    {
      id: 'pro_923158889900',
      fullName: 'Sadia Noor',
      phone: '+923158889900',
      gender: 'FEMALE',
      city: 'Karachi',
      age: 37,
      professionType: 'MIDWIFE',
      specialty: 'Midwife',
      licenseNo: 'PNC-MW-7712 (DEMO)',
      experienceYears: 11,
      workMode: 'HOME',
      feePKR: 2200,
      bio: 'DEMO profile: Antenatal & postnatal maternal support at home.',
      status: 'APPROVED',
      avgRating: 4.9,
      totalRatings: 0,
    },
    // 2 PENDING (including demo pending account 0302-1112223)
    {
      id: 'pro_923021112223',
      fullName: 'Dr. Sara Malik',
      phone: '+923021112223',
      email: 'sara.malik.demo@homigocare.pk',
      gender: 'FEMALE',
      city: 'Lahore',
      age: 32,
      professionType: 'DOCTOR',
      specialty: 'Gynecologist',
      licenseNo: 'PMDC-67890-P (DEMO)',
      experienceYears: 6,
      workMode: 'HOME',
      feePKR: 3200,
      bio: 'DEMO pending profile: Gynecologist awaiting live Admin approval in pitch.',
      status: 'PENDING',
      avgRating: 0,
      totalRatings: 0,
    },
    {
      id: 'pro_923112223344',
      fullName: 'Imran Hassan',
      phone: '+923112223344',
      gender: 'MALE',
      city: 'Islamabad',
      age: 28,
      professionType: 'HOME_CARE_ASSISTANT',
      specialty: 'Home Care Assistant',
      experienceYears: 3,
      workMode: 'HOME',
      feePKR: 1200,
      bio: 'DEMO pending profile: Home care assistant for daily mobility support.',
      status: 'PENDING',
      avgRating: 0,
      totalRatings: 0,
    },
    // 1 REJECTED
    {
      id: 'pro_923449990011',
      fullName: 'Tariq Mahmood',
      phone: '+923449990011',
      gender: 'MALE',
      city: 'Rawalpindi',
      age: 27,
      professionType: 'NURSE',
      specialty: 'General Nurse',
      experienceYears: 2,
      workMode: 'HOME',
      feePKR: 1500,
      bio: 'DEMO rejected profile for testing Fix & Re-apply workflow.',
      status: 'REJECTED',
      rejectionReason: 'Invalid Photo',
      avgRating: 0,
      totalRatings: 0,
    },
  ];

  const batch = db.batch();

  for (const pro of pros) {
    batch.set(db.collection('professionals').doc(pro.id), {
      ...pro,
      photoUrl: '',
      photoPublicId: '',
      availability: buildDefaultAvailability(),
      acceptingBookings: true,
      documents: [
        {
          type: 'CNIC',
          fileName: 'demo_cnic_placeholder.png',
          publicId: `homigo/demo/doc_cnic_${pro.id}`,
          uploadedAt: nowIso,
        },
        {
          type: 'LICENSE',
          fileName: 'demo_license_placeholder.png',
          publicId: `homigo/demo/doc_license_${pro.id}`,
          uploadedAt: nowIso,
        },
      ],
      statusHistory: [
        { status: 'PENDING', at: nowIso, by: pro.id },
        ...(pro.status !== 'PENDING'
          ? [
              {
                status: pro.status,
                at: nowIso,
                by: adminUid,
                ...(pro.rejectionReason ? { reason: pro.rejectionReason } : {}),
              },
            ]
          : []),
      ],
      searchName: pro.fullName.toLowerCase(),
      isDemo: true,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }

  // 4 Demo Patients
  const patients = [
    {
      id: 'patient_923001234567',
      fullName: 'Ali Raza',
      phone: '+923001234567',
      age: 28,
      gender: 'MALE',
      city: 'Lahore',
      medicalNotes: 'Mild seasonal allergies (DEMO)',
      emergencyContact: { name: 'Zain Raza', phone: '+923001119988' },
      avatarStyle: 'avatar_01',
      totalBookings: 2,
    },
    {
      id: 'patient_923219876543',
      fullName: 'Mahnoor Fatima',
      phone: '+923219876543',
      age: 32,
      gender: 'FEMALE',
      city: 'Karachi',
      medicalNotes: 'Routine family care (DEMO)',
      emergencyContact: { name: 'Salma Fatima', phone: '+923219870000' },
      avatarStyle: 'avatar_02',
      totalBookings: 2,
    },
    {
      id: 'patient_923334567890',
      fullName: 'Hamza Khan',
      phone: '+923334567890',
      age: 24,
      gender: 'MALE',
      city: 'Islamabad',
      medicalNotes: '',
      avatarStyle: 'avatar_03',
      totalBookings: 1,
    },
    {
      id: 'patient_923456789012',
      fullName: 'Ayesha Bibi',
      phone: '+923456789012',
      age: 55,
      gender: 'FEMALE',
      city: 'Rawalpindi',
      medicalNotes: 'Diabetes',
      emergencyContact: { name: 'Farhan Ahmed', phone: '+923456780001' },
      avatarStyle: 'avatar_04',
      totalBookings: 1,
    },
  ];

  for (const pat of patients) {
    batch.set(db.collection('patients').doc(pat.id), {
      ...pat,
      languagePref: 'en',
      consents: { terms: true, privacy: true, at: nowIso },
      status: 'ACTIVE',
      profileComplete: true,
      isDemo: true,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  }

  // Family member for Mahnoor Fatima (and Ali Raza for pitch flexibility)
  batch.set(
    db
      .collection('patients')
      .doc('patient_923219876543')
      .collection('familyMembers')
      .doc('fam_mother_1'),
    {
      name: 'Mother (Razia Begum)',
      relation: 'Mother',
      age: 62,
      createdAt: FieldValue.serverTimestamp(),
    },
  );
  batch.set(
    db
      .collection('patients')
      .doc('patient_923001234567')
      .collection('familyMembers')
      .doc('fam_mother_ali'),
    {
      name: 'Mother (Nasreen Begum)',
      relation: 'Mother',
      age: 58,
      createdAt: FieldValue.serverTimestamp(),
    },
  );

  // 6 Appointments (2 CONFIRMED, 1 PENDING, 1 COMPLETED, 1 CANCELLED, 1 DECLINED)
  const appointments = [
    {
      id: 'appt_demo_1',
      bookingId: 'HC-261211-1001',
      patientId: 'patient_923001234567',
      patientName: 'Ali Raza',
      patientAge: 28,
      patientGender: 'MALE',
      medicalNotes: 'Mild seasonal allergies (DEMO)',
      professionalId: 'pro_923017654321',
      professionalName: 'Dr. Ayesha Khan',
      specialty: 'General Physician',
      forWhom: 'SELF',
      date: tomorrowYmd,
      slotTime: '11:00',
      notes: 'Follow-up checkup at home (DEMO)',
      status: 'CONFIRMED',
      feePKR: 2500,
      lock: true,
    },
    {
      id: 'appt_demo_2',
      bookingId: 'HC-261211-1002',
      patientId: 'patient_923219876543',
      patientName: 'Mahnoor Fatima',
      patientAge: 32,
      patientGender: 'FEMALE',
      professionalId: 'pro_923002223344',
      professionalName: 'Dr. Bilal Ahmed',
      specialty: 'Cardiologist',
      forWhom: 'FAMILY',
      familyName: 'Mother (Razia Begum)',
      date: tomorrowYmd,
      slotTime: '14:00',
      notes: 'Blood pressure & ECG review (DEMO)',
      status: 'CONFIRMED',
      feePKR: 4000,
      lock: true,
    },
    {
      id: 'appt_demo_3',
      bookingId: 'HC-261211-1003',
      patientId: 'patient_923001234567',
      patientName: 'Ali Raza',
      patientAge: 28,
      patientGender: 'MALE',
      professionalId: 'pro_923017654321',
      professionalName: 'Dr. Ayesha Khan',
      specialty: 'General Physician',
      forWhom: 'FAMILY',
      familyName: 'Mother (Nasreen Begum)',
      date: todayYmd,
      slotTime: todaySlotStart,
      notes: 'Fever & BP check (DEMO pending request)',
      status: 'PENDING',
      feePKR: 2500,
      lock: true,
    },
    {
      id: 'appt_demo_4',
      bookingId: 'HC-261211-1004',
      patientId: 'patient_923334567890',
      patientName: 'Hamza Khan',
      patientAge: 24,
      patientGender: 'MALE',
      professionalId: 'pro_923331112233',
      professionalName: 'Nurse Fatima Raza',
      specialty: 'Home Care Nurse',
      forWhom: 'SELF',
      date: yesterdayYmd,
      slotTime: '12:00',
      notes: 'Dressing change (DEMO)',
      status: 'COMPLETED',
      rating: { stars: 5, comment: 'Very caring, on time' },
      feePKR: 1800,
      lock: false,
    },
    {
      id: 'appt_demo_5',
      bookingId: 'HC-261211-1005',
      patientId: 'patient_923456789012',
      patientName: 'Ayesha Bibi',
      patientAge: 55,
      patientGender: 'FEMALE',
      medicalNotes: 'Diabetes',
      professionalId: 'pro_923215556677',
      professionalName: 'Dr. Usman Ali',
      specialty: 'Sports Physio',
      forWhom: 'SELF',
      date: yesterdayYmd,
      slotTime: '15:00',
      status: 'CANCELLED',
      cancelReason: 'Schedule conflict',
      cancelledBy: 'patient_923456789012',
      feePKR: 2200,
      lock: false,
    },
    {
      id: 'appt_demo_6',
      bookingId: 'HC-261211-1006',
      patientId: 'patient_923219876543',
      patientName: 'Mahnoor Fatima',
      patientAge: 32,
      patientGender: 'FEMALE',
      professionalId: 'pro_923002223344',
      professionalName: 'Dr. Bilal Ahmed',
      specialty: 'Cardiologist',
      forWhom: 'SELF',
      date: yesterdayYmd,
      slotTime: '16:00',
      status: 'DECLINED',
      declineReason: 'Out of city on that day',
      feePKR: 4000,
      lock: false,
    },
  ];

  for (const appt of appointments) {
    const { lock, ...apptDoc } = appt;
    batch.set(db.collection('appointments').doc(appt.id), {
      ...apptDoc,
      proUnavailable: false,
      statusHistory: [{ status: appt.status, at: nowIso, by: appt.patientId }],
      isDemo: true,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });

    if (lock) {
      const lockId = `${appt.professionalId}_${appt.date.replace(/-/g, '')}_${appt.slotTime.replace(':', '')}`;
      batch.set(db.collection('slotLocks').doc(lockId), {
        professionalId: appt.professionalId,
        date: appt.date,
        slotTime: appt.slotTime,
        appointmentId: appt.id,
        patientId: appt.patientId,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
  }

  // 10 Reviews consistent with professional averages
  const reviews = [
    { id: 'appt_demo_4', appointmentId: 'appt_demo_4', patientId: 'patient_923334567890', patientName: 'Hamza Khan', professionalId: 'pro_923331112233', stars: 5, comment: 'Very caring, on time' },
    { id: 'rev_demo_2', appointmentId: 'rev_demo_2', patientId: 'patient_923001234567', patientName: 'Ali Raza', professionalId: 'pro_923017654321', stars: 5, comment: 'Explained everything clearly' },
    { id: 'rev_demo_3', appointmentId: 'rev_demo_3', patientId: 'patient_923219876543', patientName: 'Mahnoor Fatima', professionalId: 'pro_923017654321', stars: 5, comment: 'Calm and professional consultation' },
    { id: 'rev_demo_4', appointmentId: 'rev_demo_4', patientId: 'patient_923219876543', patientName: 'Mahnoor Fatima', professionalId: 'pro_923002223344', stars: 5, comment: 'Thorough cardiac assessment at home' },
    { id: 'rev_demo_5', appointmentId: 'rev_demo_5', patientId: 'patient_923456789012', patientName: 'Ayesha Bibi', professionalId: 'pro_923002223344', stars: 5, comment: 'Very respectful with elders' },
    { id: 'rev_demo_6', appointmentId: 'rev_demo_6', patientId: 'patient_923456789012', patientName: 'Ayesha Bibi', professionalId: 'pro_923215556677', stars: 5, comment: 'Helpful mobility exercises' },
    { id: 'rev_demo_7', appointmentId: 'rev_demo_7', patientId: 'patient_923001234567', patientName: 'Ali Raza', professionalId: 'pro_923451234001', stars: 5, comment: 'Great with children' },
    { id: 'rev_demo_8', appointmentId: 'rev_demo_8', patientId: 'patient_923334567890', patientName: 'Hamza Khan', professionalId: 'pro_923009998877', stars: 5, comment: 'Clear recovery plan' },
    { id: 'rev_demo_9', appointmentId: 'rev_demo_9', patientId: 'patient_923456789012', patientName: 'Ayesha Bibi', professionalId: 'pro_923124445566', stars: 5, comment: 'Kind and punctual' },
    { id: 'rev_demo_10', appointmentId: 'rev_demo_10', patientId: 'patient_923219876543', patientName: 'Mahnoor Fatima', professionalId: 'pro_923347778899', stars: 4, comment: 'Practical skincare guidance' },
  ];

  for (const rev of reviews) {
    batch.set(db.collection('reviews').doc(rev.id), {
      ...rev,
      isDemo: true,
      createdAt: Timestamp.now(),
    });
  }

  // Notifications for demo accounts
  const notifications = [
    {
      id: 'notif_pat_1',
      toUid: 'patient_923001234567',
      toRole: 'patient',
      fromUid: 'pro_923017654321',
      type: 'BOOKING_CONFIRMED',
      title: { en: 'Booking confirmed', ur: 'بکنگ کی تصدیق ہو گئی' },
      body: {
        en: 'Dr. Ayesha Khan confirmed your home visit for tomorrow at 11:00.',
        ur: 'ڈاکٹر عائشہ خان نے کل 11:00 بجے آپ کی ہوم وزٹ کی تصدیق کر دی ہے۔',
      },
      refType: 'appointment',
      refId: 'appt_demo_1',
      read: false,
    },
    {
      id: 'notif_pat_2',
      toUid: 'patient_923001234567',
      toRole: 'patient',
      fromUid: 'system',
      type: 'REMINDER',
      title: { en: 'Welcome to HOMIGO CARE (Demo)', ur: 'ہوم گو کیئر (ڈیمو) میں خوش آمدید' },
      body: {
        en: 'Explore verified demo professionals across 4 Pakistani cities.',
        ur: 'پاکستان کے 4 شہروں میں ڈیمو پروفیشنلز دیکھیں۔',
      },
      refType: 'system',
      refId: 'demo',
      read: true,
    },
    {
      id: 'notif_pro_1',
      toUid: 'pro_923017654321',
      toRole: 'professional',
      fromUid: 'patient_923001234567',
      type: 'NEW_REQUEST',
      title: { en: 'New booking request', ur: 'نئی بکنگ کی درخواست' },
      body: {
        en: 'Ali Raza requested a home visit for Mother today.',
        ur: 'علی رضا نے آج والدہ کے لیے ہوم وزٹ کی درخواست کی ہے۔',
      },
      refType: 'appointment',
      refId: 'appt_demo_3',
      read: false,
    },
    {
      id: 'notif_pro_2',
      toUid: 'pro_923017654321',
      toRole: 'professional',
      fromUid: adminUid,
      type: 'PRO_APPROVED',
      title: { en: 'Profile approved (Demo)', ur: 'پروفائل منظور ہو گئی (ڈیمو)' },
      body: {
        en: 'Your profile is live in the HOMIGO CARE patient directory.',
        ur: 'آپ کی پروفائل اب مریضوں کو نظر آ رہی ہے۔',
      },
      refType: 'professional',
      refId: 'pro_923017654321',
      read: true,
    },
  ];

  for (const n of notifications) {
    batch.set(db.collection('notifications').doc(n.id), {
      ...n,
      createdAt: FieldValue.serverTimestamp(),
    });
  }

  batch.set(db.collection('counters').doc('stats'), {
    totalPatients: patients.length,
    approvedProfessionals: pros.filter((p) => p.status === 'APPROVED').length,
    pendingProfessionals: pros.filter((p) => p.status === 'PENDING').length,
    totalAppointments: appointments.length,
    updatedAt: FieldValue.serverTimestamp(),
  });

  await batch.commit();

  if (rtdb) {
    await rtdb.ref('presence/pro_923017654321').set({
      online: true,
      lastSeen: Date.now(),
    });
    await rtdb.ref('presence/pro_923002223344').set({
      online: true,
      lastSeen: Date.now(),
    });
    await rtdb.ref('liveActivity').push({
      text: 'New Professional: Dr. Sara Malik — Pending',
      type: 'PRO_PENDING',
      at: Date.now() - 120_000,
    });
    await rtdb.ref('liveActivity').push({
      text: 'New Booking: Ali Raza → Dr. Ayesha Khan',
      type: 'BOOKING_CREATED',
      at: Date.now() - 60_000,
    });
  }

  return {
    professionals: pros.length,
    patients: patients.length,
    appointments: appointments.length,
    reviews: reviews.length,
    notifications: notifications.length,
  };
}
