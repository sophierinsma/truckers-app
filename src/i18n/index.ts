import { getLocales } from 'expo-localization';
import { Language, TranslationKey, translations } from './translations';

// Pick the language from the phone's settings.
// If the phone uses a language we don't support, fall back to English.
function detectLanguage(): Language {
  const code = getLocales()[0]?.languageCode ?? 'en';
  return code in translations ? (code as Language) : 'en';
}

const language = detectLanguage();

// Look up a text in the current language.
// Example: t('locationLoading') → "Finding your location…"
//
// Texts can have blanks in curly braces, filled in with `values`:
// t('daysLeft', { days: 6 }) → "6 days left"
export function t(key: TranslationKey, values?: Record<string, string | number>): string {
  let text: string = translations[language][key];
  for (const [name, value] of Object.entries(values ?? {})) {
    text = text.replace(`{${name}}`, String(value));
  }
  return text;
}
