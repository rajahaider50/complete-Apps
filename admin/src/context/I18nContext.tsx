import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { ADMIN_DICTIONARY, type AdminDictKey } from '../i18n/dictionary';
import type { LanguageCode } from '../types';

interface I18nContextValue {
  lang: LanguageCode;
  isRtl: boolean;
  setLang: (lang: LanguageCode) => void;
  toggleLang: () => void;
  t: (key: AdminDictKey) => string;
}

const I18nContext = createContext<I18nContextValue | null>(null);

export function I18nProvider({ children }: { children: ReactNode }) {
  const [lang, setLangState] = useState<LanguageCode>(() => {
    const saved = localStorage.getItem('homigo_admin_lang');
    return saved === 'ur' ? 'ur' : 'en';
  });

  const setLang = (next: LanguageCode) => {
    setLangState(next);
    localStorage.setItem('homigo_admin_lang', next);
  };

  const toggleLang = () => setLang(lang === 'en' ? 'ur' : 'en');

  useEffect(() => {
    document.documentElement.lang = lang;
    document.documentElement.dir = lang === 'ur' ? 'rtl' : 'ltr';
  }, [lang]);

  const t = (key: AdminDictKey): string => {
    return ADMIN_DICTIONARY[lang][key] ?? ADMIN_DICTIONARY.en[key];
  };

  return (
    <I18nContext.Provider
      value={{ lang, isRtl: lang === 'ur', setLang, toggleLang, t }}
    >
      {children}
    </I18nContext.Provider>
  );
}

export function useI18n(): I18nContextValue {
  const ctx = useContext(I18nContext);
  if (!ctx) throw new Error('useI18n must be used inside I18nProvider');
  return ctx;
}
