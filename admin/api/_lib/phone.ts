import crypto from 'node:crypto';

/**
 * Normalizes Pakistani mobile numbers into E.164 (+923XXXXXXXXX).
 * Accepts: 03001234567, 0300-1234567, +923001234567, 923001234567, 3001234567.
 */
export function normalizePkPhone(input: string): string | null {
  const digits = input.replace(/[^\d]/g, '');
  let national = '';

  if (digits.startsWith('92') && digits.length === 12) {
    national = digits.slice(2);
  } else if (digits.startsWith('0') && digits.length === 11) {
    national = digits.slice(1);
  } else if (digits.startsWith('3') && digits.length === 10) {
    national = digits;
  } else {
    return null;
  }

  if (!/^3\d{9}$/.test(national)) {
    return null;
  }
  return `+92${national}`;
}

export function phoneToUidSuffix(e164: string): string {
  return e164.replace(/[^\d]/g, '');
}

export function sha256Hex(value: string): string {
  return crypto.createHash('sha256').update(value).digest('hex');
}

export function getKarachiNow(): Date {
  const now = new Date();
  const utcMs = now.getTime() + now.getTimezoneOffset() * 60_000;
  return new Date(utcMs + 5 * 3_600_000);
}

export function formatDateYmd(date: Date): string {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function addDays(date: Date, days: number): Date {
  const copy = new Date(date.getTime());
  copy.setDate(copy.getDate() + days);
  return copy;
}

export function buildBookingId(date: Date = getKarachiNow()): string {
  const yy = String(date.getFullYear()).slice(-2);
  const mm = String(date.getMonth() + 1).padStart(2, '0');
  const dd = String(date.getDate()).padStart(2, '0');
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let suffix = '';
  for (let i = 0; i < 4; i += 1) {
    suffix += chars[crypto.randomInt(0, chars.length)];
  }
  return `HC-${yy}${mm}${dd}-${suffix}`;
}
