import { distanceKm } from './geo';
import { Coordinate, Place } from './types';

// We get truck stops from OpenStreetMap, through the free Overpass API.
const OVERPASS_URL = 'https://overpass-api.de/api/interpreter';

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

// Find truck stops near a point, sorted from nearest to farthest.
// Places without a name are skipped, because a driver can't recognize them.
export async function findTruckStops(near: Coordinate): Promise<Place[]> {
  const response = await fetch(OVERPASS_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `data=${encodeURIComponent(buildQuery(near))}`,
  });
  if (!response.ok) {
    throw new Error(`Overpass API error: ${response.status}`);
  }
  const data: { elements: OverpassElement[] } = await response.json();

  const places: Place[] = [];
  for (const element of data.elements) {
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
