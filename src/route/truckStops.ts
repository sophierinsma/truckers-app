import { distanceKm } from './geo';
import { Coordinate, Place } from './types';

// We get truck stops from OpenStreetMap, through the free Overpass API.
// There are several public Overpass servers. If one is busy or down, we try the next.
const OVERPASS_SERVERS = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.private.coffee/api/interpreter',
  'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
];

// How long we wait for one server before trying the next (in milliseconds).
const TIMEOUT_MS = 20000;

// How far around a point we look for truck stops.
const SEARCH_RADIUS_METERS = 25000;

// How many truck stops we show at most.
const MAX_RESULTS = 15;

// The kinds of places in OpenStreetMap that are useful for truck drivers:
// - motorway service areas
// - truck stops
// - restaurants, cafés and fuel stations marked as suitable for trucks (hgv = heavy goods vehicle)
function buildQuery({ latitude, longitude }: Coordinate): string {
  const around = `(around:${SEARCH_RADIUS_METERS},${latitude},${longitude})`;
  return `
    [out:json][timeout:25];
    (
      nwr["highway"="services"]${around};
      nwr["amenity"="truck_stop"]${around};
      nwr["amenity"~"^(restaurant|cafe|fast_food|fuel)$"]["hgv"~"^(yes|designated)$"]${around};
    );
    out center 60;
  `;
}

// What the Overpass API sends back for each place.
type OverpassElement = {
  type: string;
  id: number;
  lat?: number;
  lon?: number;
  center?: { lat: number; lon: number };
  tags?: { name?: string };
};

// Ask one Overpass server. Throws an error if it doesn't answer properly.
async function askServer(url: string, query: string): Promise<OverpassElement[]> {
  // Stop waiting after TIMEOUT_MS, so a slow server doesn't keep the app waiting forever.
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        Accept: 'application/json',
        // The Overpass servers ask apps to say who they are.
        'User-Agent': 'TruckersApp/0.1 (prototype)',
      },
      body: `data=${encodeURIComponent(query)}`,
      signal: controller.signal,
    });
    if (!response.ok) {
      throw new Error(`answered with status ${response.status}`);
    }
    const data: { elements: OverpassElement[] } = await response.json();
    return data.elements;
  } finally {
    clearTimeout(timer);
  }
}

// Find truck stops near a point, sorted from nearest to farthest.
// Places without a name are skipped, because a driver can't recognize them.
export async function findTruckStops(near: Coordinate): Promise<Place[]> {
  const query = buildQuery(near);

  let elements: OverpassElement[] | null = null;
  for (const url of OVERPASS_SERVERS) {
    try {
      elements = await askServer(url, query);
      break;
    } catch (error) {
      // Shows up in the Terminal on the Mac, so we can see what went wrong.
      console.warn(`Truck stops: ${url} failed: ${String(error)}`);
    }
  }
  if (elements === null) {
    throw new Error('All Overpass servers failed');
  }

  const places: Place[] = [];
  for (const element of elements) {
    // Points have lat/lon; areas (like a service area) have a center.
    const latitude = element.lat ?? element.center?.lat;
    const longitude = element.lon ?? element.center?.lon;
    const name = element.tags?.name;
    if (latitude === undefined || longitude === undefined || !name) continue;
    places.push({ id: `${element.type}/${element.id}`, name, latitude, longitude });
  }

  return places
    .sort((a, b) => distanceKm(near, a) - distanceKm(near, b))
    .slice(0, MAX_RESULTS);
}
