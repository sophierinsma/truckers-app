import * as Location from 'expo-location';
import { Coordinate, Place } from './types';

// Photon is a free search service built on OpenStreetMap. It also finds businesses
// by name (like a café), and copes with small typos.
const PHOTON_URL = 'https://photon.komoot.io/api/';

const TIMEOUT_MS = 10000;

// What Photon sends back for each place (only the parts we use).
type PhotonFeature = {
  geometry: { coordinates: [number, number] }; // [longitude, latitude]
  properties: {
    osm_type?: string;
    osm_id?: number;
    name?: string;
    street?: string;
    housenumber?: string;
    city?: string;
  };
};

// Small words that stay lowercase inside a name, like "Laan van Meerdervoort".
const SMALL_WORDS = ['van', 'de', 'der', 'den', 'het', 'aan', 'op', 'von', 'la', 'le', 'du', 'des'];

// Fix the capitals of typed text: "amaliastraat 5, bolsward" → "Amaliastraat 5, Bolsward".
export function capitalize(text: string): string {
  return text
    .split(' ')
    .map((word, index) => {
      const lower = word.toLowerCase();
      if (index > 0 && SMALL_WORDS.includes(lower)) return lower;
      return lower.charAt(0).toUpperCase() + lower.slice(1);
    })
    .join(' ')
    .replace(/, ([a-zà-ÿ])/g, (_, letter: string) => `, ${letter.toUpperCase()}`);
}

// A readable name, e.g. "Eetcafé 55, Bolsward" or "Stationsweg 1, Utrecht".
function describe(p: PhotonFeature['properties'], typed: string): string {
  const street = [p.street, p.housenumber].filter(Boolean).join(' ');
  const main = p.name ?? (street || capitalize(typed));
  return p.city && p.city !== main ? `${main}, ${p.city}` : main;
}

async function searchPhoton(text: string, near: Coordinate | null): Promise<Place | null> {
  let query = `q=${encodeURIComponent(text)}&limit=1`;
  // Prefer results close to the driver.
  if (near) {
    query += `&lat=${near.latitude}&lon=${near.longitude}`;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const response = await fetch(`${PHOTON_URL}?${query}`, {
      headers: { Accept: 'application/json', 'User-Agent': 'TruckersApp/0.1 (prototype)' },
      signal: controller.signal,
    });
    if (!response.ok) throw new Error(`status ${response.status}`);
    const data: { features: PhotonFeature[] } = await response.json();
    const feature = data.features[0];
    if (!feature) return null;
    const [longitude, latitude] = feature.geometry.coordinates;
    return {
      id: `${feature.properties.osm_type}/${feature.properties.osm_id}/${Date.now()}`,
      name: describe(feature.properties, text),
      latitude,
      longitude,
    };
  } finally {
    clearTimeout(timer);
  }
}

// The phone's own map service. Good at plain addresses, not at business names.
async function searchPhone(text: string): Promise<Place | null> {
  const results = await Location.geocodeAsync(text);
  if (results.length === 0) return null;
  const { latitude, longitude } = results[0];

  // Ask the phone for the official address at that spot, so the name is written correctly.
  let name = capitalize(text);
  try {
    const [address] = await Location.reverseGeocodeAsync({ latitude, longitude });
    if (address?.street) {
      const street = [address.street, address.streetNumber].filter(Boolean).join(' ');
      name = address.city ? `${street}, ${address.city}` : street;
    }
  } catch {
    // Keep the capitalized text we already have.
  }
  return { id: `${Date.now()}`, name, latitude, longitude };
}

// Find a place by name or address. Returns null if nothing was found.
//
// We try, in order:
// 1. Photon with the text as typed
// 2. Photon with a space between letters and numbers ("eetcafe55" → "eetcafe 55")
// 3. The phone's own map service
export async function searchPlace(text: string, near: Coordinate | null): Promise<Place | null> {
  const attempts: (() => Promise<Place | null>)[] = [() => searchPhoton(text, near)];
  const spaced = text.replace(/([a-zA-Z])(\d)/g, '$1 $2');
  if (spaced !== text) attempts.push(() => searchPhoton(spaced, near));
  attempts.push(() => searchPhone(text));

  for (const attempt of attempts) {
    try {
      const place = await attempt();
      if (place) return place;
    } catch (error) {
      // Shows up in the Terminal on the Mac, so we can see what went wrong.
      console.warn(`Place search failed: ${String(error)}`);
    }
  }
  return null;
}
