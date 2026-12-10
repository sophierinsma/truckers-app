// All text that drivers see in the app, in every language we support.
// English is the base language: every key must exist in `en`.
// The other languages must have exactly the same keys.

const en = {
  locationPermissionTitle: 'Location needed',
  locationPermissionText:
    'The app needs your location to show where you are on the map. You can allow this in Settings.',
  locationLoading: 'Finding your location…',
};

export type TranslationKey = keyof typeof en;
type Translations = Record<TranslationKey, string>;

const nl: Translations = {
  locationPermissionTitle: 'Locatie nodig',
  locationPermissionText:
    'De app heeft je locatie nodig om te laten zien waar je bent op de kaart. Je kunt dit toestaan in Instellingen.',
  locationLoading: 'Je locatie wordt gezocht…',
};

const de: Translations = {
  locationPermissionTitle: 'Standort benötigt',
  locationPermissionText:
    'Die App braucht deinen Standort, um dir auf der Karte zu zeigen, wo du bist. Du kannst das in den Einstellungen erlauben.',
  locationLoading: 'Dein Standort wird gesucht…',
};

const fr: Translations = {
  locationPermissionTitle: 'Position requise',
  locationPermissionText:
    "L'application a besoin de ta position pour te montrer où tu es sur la carte. Tu peux l'autoriser dans les Réglages.",
  locationLoading: 'Recherche de ta position…',
};

export const translations = { en, nl, de, fr };
export type Language = keyof typeof translations;
