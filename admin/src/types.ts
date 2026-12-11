/**
 * HOMIGO CARE — Shared Data Model Contract (§5)
 * Kept identical to shared/homigo_core/lib/models (Dart).
 */

export type LanguageCode = 'en' | 'ur';
export type Gender = 'MALE' | 'FEMALE' | 'OTHER';
export type UserRole = 'patient' | 'professional' | 'admin';

export type PatientStatus = 'ACTIVE' | 'SUSPENDED' | 'DELETED';
export type ProfessionalStatus =
  | 'DRAFT'
  | 'PENDING'
  | 'APPROVED'
  | 'REJECTED'
  | 'SUSPENDED'
  | 'DELETED';
export type ProfessionType =
  | 'DOCTOR'
  | 'NURSE'
  | 'PHYSIOTHERAPIST'
  | 'MIDWIFE'
  | 'HOME_CARE_ASSISTANT'
  | 'OTHER';
export type WorkMode = 'HOME' | 'CLINIC' | 'BOTH';
export type DocumentType = 'CNIC' | 'LICENSE' | 'DEGREE';

export type AppointmentStatus =
  | 'PENDING'
  | 'CONFIRMED'
  | 'DECLINED'
  | 'COMPLETED'
  | 'CANCELLED';
export type ForWhom = 'SELF' | 'FAMILY';

export type NotificationType =
  | 'BOOKING_CONFIRMED'
  | 'BOOKING_DECLINED'
  | 'BOOKING_CANCELLED'
  | 'REMINDER'
  | 'PRO_APPROVED'
  | 'PRO_REJECTED'
  | 'PRO_SUSPENDED'
  | 'NEW_REQUEST'
  | 'PRO_UNAVAILABLE';

export interface LocalizedText {
  en: string;
  ur: string;
}

export interface EmergencyContact {
  name: string;
  phone: string;
}

export interface PatientConsents {
  terms: boolean;
  privacy: boolean;
  at: string;
}

export interface Patient {
  id: string;
  fullName: string;
  age: number;
  gender: Gender;
  city: string;
  phone: string;
  medicalNotes?: string;
  emergencyContact?: EmergencyContact;
  avatarUrl?: string;
  avatarStyle?: string;
  languagePref: LanguageCode;
  consents?: PatientConsents;
  status: PatientStatus;
  totalBookings?: number;
  isDemo?: boolean;
  createdAt?: string | number | null;
  updatedAt?: string | number | null;
  deletedAt?: string | number | null;
}

export interface FamilyMember {
  id: string;
  name: string;
  relation: string;
  age: number;
  createdAt?: string | number | null;
}

export interface AvailabilitySchedule {
  days: number[]; // 1 (Mon) .. 7 (Sun)
  startTime: string; // HH:mm
  endTime: string; // HH:mm
  slotMinutes: 15 | 30 | 45 | 60;
  offDates: string[]; // yyyy-MM-dd
}

export interface ProfessionalDocument {
  type: DocumentType;
  fileName: string;
  publicId: string;
  uploadedAt: string;
}

export interface StatusHistoryEntry {
  status: string;
  at: string;
  by: string;
  reason?: string;
}

export interface Professional {
  id: string;
  fullName: string;
  phone: string;
  email?: string;
  gender: Gender;
  city: string;
  age: number;
  photoUrl: string;
  photoPublicId: string;
  professionType: ProfessionType;
  specialty: string;
  licenseNo?: string;
  experienceYears: number;
  workMode: WorkMode;
  feePKR?: number;
  bio?: string;
  availability: AvailabilitySchedule;
  acceptingBookings: boolean;
  documents: ProfessionalDocument[];
  status: ProfessionalStatus;
  rejectionReason?: string;
  suspendReason?: string;
  statusHistory: StatusHistoryEntry[];
  avgRating: number;
  totalRatings: number;
  searchName: string;
  isDemo?: boolean;
  createdAt?: string | number | null;
  updatedAt?: string | number | null;
}

export interface AppointmentRating {
  stars: number;
  comment: string;
}

export interface Appointment {
  id: string;
  bookingId: string; // HC-YYMMDD-XXXX
  patientId: string;
  patientName: string;
  patientAge?: number;
  patientGender?: Gender;
  medicalNotes?: string;
  professionalId: string;
  professionalName: string;
  specialty: string;
  forWhom: ForWhom;
  familyName?: string;
  date: string; // yyyy-MM-dd (Asia/Karachi)
  slotTime: string; // HH:mm
  notes?: string;
  status: AppointmentStatus;
  cancelReason?: string;
  declineReason?: string;
  cancelledBy?: string;
  proUnavailable?: boolean;
  rating?: AppointmentRating;
  feePKR?: number;
  statusHistory?: StatusHistoryEntry[];
  isDemo?: boolean;
  createdAt?: string | number | null;
  updatedAt?: string | number | null;
}

export interface SlotLock {
  professionalId: string;
  date: string;
  slotTime: string;
  appointmentId: string;
  patientId: string;
  createdAt?: string | number | null;
}

export interface Review {
  id: string;
  appointmentId: string;
  patientId: string;
  patientName: string;
  professionalId: string;
  stars: number;
  comment: string;
  isDemo?: boolean;
  createdAt?: string | number | null;
}

export interface AppNotification {
  id: string;
  toUid: string;
  toRole: UserRole;
  fromUid: string;
  type: NotificationType;
  title: LocalizedText;
  body: LocalizedText;
  refType: 'appointment' | 'professional' | 'system';
  refId: string;
  read: boolean;
  createdAt?: string | number | null;
}

export interface AppSettings {
  demoMode: boolean;
  demoPhones: string[];
  allowEarlyComplete: boolean;
  defaultLanguage: LanguageCode;
  disclaimer: LocalizedText;
  emergencyNumber: string;
  maintenanceMessage?: string;
  notifyEmail: boolean;
  notifyWhatsapp: boolean;
}

export interface IntegrationsSettings {
  cloudinary: {
    cloudName: string;
    presets?: string;
  };
  emailjs: {
    serviceId: string;
    templateId: string;
    publicKey: string;
    dailyCap: number;
    events: {
      proApproved: boolean;
      proRejected: boolean;
      bookingConfirmed: boolean;
      bookingCancelled: boolean;
      appointmentDeclined: boolean;
    };
    hasPrivateKey?: boolean;
  };
  whatsapp: {
    baseUrl: string;
    requestMode?: 'message' | 'botkeep_otp';
    path: string;
    authHeader: string;
    senderNumber: string;
    template: string;
    sendWhatsappInDemo: boolean;
    hasToken?: boolean;
  };
  firebase: {
    projectId: string;
  };
}

export interface ConfigItem {
  id: string;
  en: string;
  ur: string;
  icon: string;
  professionType?: ProfessionType;
}

export interface AuditLog {
  id: string;
  actorUid: string;
  actorRole: UserRole | 'system';
  action: string;
  targetType: string;
  targetId: string;
  summary: string;
  meta?: Record<string, string | number | boolean | null>;
  createdAt?: string | number | null;
}

export interface LiveActivityItem {
  id: string;
  text: string;
  type: string;
  at: number;
}

export interface HealthServiceCheck {
  name: string;
  status: 'connected' | 'not_configured' | 'error';
  detail: string;
}

export interface HealthResponse {
  ok: boolean;
  checkedAt: string;
  services: {
    firebaseAuth: HealthServiceCheck;
    firestore: HealthServiceCheck;
    rtdb: HealthServiceCheck;
    cloudinary: HealthServiceCheck;
    emailjs: HealthServiceCheck;
    whatsapp: HealthServiceCheck;
  };
  checklist: Array<{
    key: string;
    label: string;
    ok: boolean;
    detail: string;
  }>;
}

export const CITIES: ReadonlyArray<ConfigItem> = [
  { id: 'Lahore', en: 'Lahore', ur: 'لاہور', icon: 'map-pin' },
  { id: 'Karachi', en: 'Karachi', ur: 'کراچی', icon: 'map-pin' },
  { id: 'Islamabad', en: 'Islamabad', ur: 'اسلام آباد', icon: 'map-pin' },
  { id: 'Rawalpindi', en: 'Rawalpindi', ur: 'راولپنڈی', icon: 'map-pin' },
];

export const SPECIALTIES_BY_TYPE: Record<ProfessionType, ReadonlyArray<string>> = {
  DOCTOR: [
    'General Physician',
    'Pediatrician',
    'Cardiologist',
    'Dermatologist',
    'Gynecologist',
    'Orthopedic',
  ],
  NURSE: ['General Nurse', 'Home Care Nurse', 'ICU Nurse', 'Elderly Care Nurse'],
  PHYSIOTHERAPIST: [
    'Sports Physio',
    'Neuro Physio',
    'Ortho Physio',
    'Geriatric Physio',
  ],
  MIDWIFE: ['Midwife'],
  HOME_CARE_ASSISTANT: ['Home Care Assistant'],
  OTHER: ['Lab Assistant'],
};

export const DEFAULT_DISCLAIMER: LocalizedText = {
  en: 'HOMIGO CARE is a school prototype for a pitching competition. It is NOT a real medical service and does NOT provide real medical advice. For real health issues, please consult a licensed doctor.',
  ur: 'ہوم گو کیئر ایک اسکول پروٹوٹائپ ہے جو پچنگ مقابلے کے لیے بنایا گیا ہے۔ یہ کوئی حقیقی طبی سروس نہیں ہے اور حقیقی طبی مشورہ فراہم نہیں کرتا۔ صحت کے حقیقی مسائل کے لیے براہِ کرم مستند ڈاکٹر سے رجوع کریں۔',
};
