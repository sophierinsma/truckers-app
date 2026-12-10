// All text that drivers see in the app, in every language we support.
// English is the base language: every key must exist in `en`.
// The other languages must have exactly the same keys.

const en = {
  locationPermissionTitle: 'Location needed',
  locationPermissionText:
    'The app needs your location to show where you are on the map. You can allow this in Settings.',
  locationLoading: 'Finding your location…',

  routeTitle: 'Plan route',
  start: 'Start',
  yourLocation: 'Your location',
  stops: 'Stops',
  noStops: 'No stops yet. Add the address of a customer.',
  addStopPlaceholder: 'Address, e.g. Stationsweg 1, Utrecht',
  add: 'Add',
  remove: 'Remove',
  addressNotFound: 'Address not found. Try adding the city.',
  endPoint: 'End point',
  chooseTruckStop: 'Choose a truck stop',
  change: 'Change',
  truckStopsNearby: 'Choose your end point',
  searchingTruckStops: 'Looking for truck stops…',
  noTruckStops: 'No truck stops found within 25 km.',
  truckStopsError: "Couldn't load truck stops right now. Try again, or type a name or address above.",
  back: 'Back',
  tabMap: 'Map',
  tabGarage: 'Garage',
  tabCabin: 'Cabin',
  tabSeason: 'Season',
  tabProfile: 'Profile',
  comingSoon: 'Coming soon',
  tryAgain: 'Try again',
  endPointPlaceholder: 'Or type a name or address',
  choose: 'Choose',
};

export type TranslationKey = keyof typeof en;
type Translations = Record<TranslationKey, string>;

const nl: Translations = {
  locationPermissionTitle: 'Locatie nodig',
  locationPermissionText:
    'De app heeft je locatie nodig om te laten zien waar je bent op de kaart. Je kunt dit toestaan in Instellingen.',
  locationLoading: 'Je locatie wordt gezocht…',

  routeTitle: 'Route plannen',
  start: 'Start',
  yourLocation: 'Je locatie',
  stops: 'Stops',
  noStops: 'Nog geen stops. Voeg het adres van een klant toe.',
  addStopPlaceholder: 'Adres, bijv. Stationsweg 1, Utrecht',
  add: 'Toevoegen',
  remove: 'Verwijderen',
  addressNotFound: 'Adres niet gevonden. Probeer de plaatsnaam erbij te zetten.',
  endPoint: 'Eindpunt',
  chooseTruckStop: 'Kies een chauffeurscafé',
  change: 'Wijzigen',
  truckStopsNearby: 'Kies je eindpunt',
  searchingTruckStops: 'Chauffeurscafés zoeken…',
  noTruckStops: 'Geen chauffeurscafés gevonden binnen 25 km.',
  truckStopsError: 'Chauffeurscafés laden lukt nu niet. Probeer het opnieuw, of typ hierboven een naam of adres.',
  back: 'Terug',
  tabMap: 'Kaart',
  tabGarage: 'Garage',
  tabCabin: 'Cabine',
  tabSeason: 'Seizoen',
  tabProfile: 'Profiel',
  comingSoon: 'Komt binnenkort',
  tryAgain: 'Opnieuw proberen',
  endPointPlaceholder: 'Of typ een naam of adres',
  choose: 'Kiezen',
};

const de: Translations = {
  locationPermissionTitle: 'Standort benötigt',
  locationPermissionText:
    'Die App braucht deinen Standort, um dir auf der Karte zu zeigen, wo du bist. Du kannst das in den Einstellungen erlauben.',
  locationLoading: 'Dein Standort wird gesucht…',

  routeTitle: 'Route planen',
  start: 'Start',
  yourLocation: 'Dein Standort',
  stops: 'Stopps',
  noStops: 'Noch keine Stopps. Füge die Adresse eines Kunden hinzu.',
  addStopPlaceholder: 'Adresse, z. B. Hauptstraße 1, Köln',
  add: 'Hinzufügen',
  remove: 'Entfernen',
  addressNotFound: 'Adresse nicht gefunden. Versuche es mit dem Ortsnamen.',
  endPoint: 'Ziel',
  chooseTruckStop: 'Autohof wählen',
  change: 'Ändern',
  truckStopsNearby: 'Wähle dein Ziel',
  searchingTruckStops: 'Autohöfe werden gesucht…',
  noTruckStops: 'Keine Autohöfe im Umkreis von 25 km gefunden.',
  truckStopsError: 'Autohöfe konnten gerade nicht geladen werden. Versuch es noch einmal oder gib oben einen Namen oder eine Adresse ein.',
  back: 'Zurück',
  tabMap: 'Karte',
  tabGarage: 'Garage',
  tabCabin: 'Kabine',
  tabSeason: 'Saison',
  tabProfile: 'Profil',
  comingSoon: 'Kommt bald',
  tryAgain: 'Erneut versuchen',
  endPointPlaceholder: 'Oder Name oder Adresse eingeben',
  choose: 'Wählen',
};

const fr: Translations = {
  locationPermissionTitle: 'Position requise',
  locationPermissionText:
    "L'application a besoin de ta position pour te montrer où tu es sur la carte. Tu peux l'autoriser dans les Réglages.",
  locationLoading: 'Recherche de ta position…',

  routeTitle: 'Planifier',
  start: 'Départ',
  yourLocation: 'Ta position',
  stops: 'Arrêts',
  noStops: "Pas encore d'arrêts. Ajoute l'adresse d'un client.",
  addStopPlaceholder: 'Adresse, ex. 1 rue de la Gare, Lille',
  add: 'Ajouter',
  remove: 'Supprimer',
  addressNotFound: 'Adresse introuvable. Essaie en ajoutant la ville.',
  endPoint: 'Arrivée',
  chooseTruckStop: 'Choisir un relais routier',
  change: 'Modifier',
  truckStopsNearby: 'Choisis ton arrivée',
  searchingTruckStops: 'Recherche de relais routiers…',
  noTruckStops: 'Aucun relais routier trouvé à moins de 25 km.',
  truckStopsError: 'Impossible de charger les relais routiers pour le moment. Réessaie, ou tape un nom ou une adresse ci-dessus.',
  back: 'Retour',
  tabMap: 'Carte',
  tabGarage: 'Garage',
  tabCabin: 'Cabine',
  tabSeason: 'Saison',
  tabProfile: 'Profil',
  comingSoon: 'Bientôt disponible',
  tryAgain: 'Réessayer',
  endPointPlaceholder: 'Ou tape un nom ou une adresse',
  choose: 'Choisir',
};

export const translations = { en, nl, de, fr };
export type Language = keyof typeof translations;
