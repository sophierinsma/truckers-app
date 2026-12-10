import { Coordinate } from './types';

// A calculated route over the roads.
export type Route = {
  path: Coordinate[]; // all the points of the line on the map
  distanceKm: number;
  durationMin: number;
  forTrucks: boolean; // true if the route takes truck rules into account
};

// Your OpenRouteService key, from the file .env.local on your computer (never in the code!).
// Expo reads variables that start with EXPO_PUBLIC_ from that file.
const ORS_KEY = process.env.EXPO_PUBLIC_ORS_API_KEY;

const TIMEOUT_MS = 20000;

async function fetchJson(url: string, init: RequestInit = {}): Promise<any> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const response = await fetch(url, { ...init, signal: controller.signal });
    if (!response.ok) throw new Error(`status ${response.status}`);
    return await response.json();
  } finally {
    clearTimeout(timer);
  }
}

// OpenRouteService with the truck profile (driving-hgv): avoids low bridges,
// roads closed to trucks, and so on. Needs a key.
async function truckRoute(points: Coordinate[]): Promise<Route> {
  const data = await fetchJson(
    'https://api.openrouteservice.org/v2/directions/driving-hgv/geojson',
    {
      method: 'POST',
      headers: { Authorization: ORS_KEY!, 'Content-Type': 'application/json' },
      body: JSON.stringify({ coordinates: points.map((p) => [p.longitude, p.latitude]) }),
    },
  );
  const feature = data.features[0];
  return {
    path: feature.geometry.coordinates.map(([longitude, latitude]: number[]) => ({
      latitude,
      longitude,
    })),
    distanceKm: feature.properties.summary.distance / 1000,
    durationMin: feature.properties.summary.duration / 60,
    forTrucks: true,
  };
}

// The free OSRM demo server, with a car profile. Used while there's no
// OpenRouteService key yet, so we can already test driving a route.
async function carRoute(points: Coordinate[]): Promise<Route> {
  const coords = points.map((p) => `${p.longitude},${p.latitude}`).join(';');
  const data = await fetchJson(
    `https://router.project-osrm.org/route/v1/driving/${coords}?overview=full&geometries=geojson`,
  );
  const route = data.routes[0];
  return {
    path: route.geometry.coordinates.map(([longitude, latitude]: number[]) => ({
      latitude,
      longitude,
    })),
    distanceKm: route.distance / 1000,
    durationMin: route.duration / 60,
    forTrucks: false,
  };
}

// Calculate a route past all points, in order.
export async function calculateRoute(points: Coordinate[]): Promise<Route> {
  if (ORS_KEY) {
    try {
      return await truckRoute(points);
    } catch (error) {
      console.warn(`Truck route failed, trying a car route: ${String(error)}`);
    }
  } else {
    console.warn('No OpenRouteService key found: using a car route instead of a truck route.');
  }
  return carRoute(points);
}
