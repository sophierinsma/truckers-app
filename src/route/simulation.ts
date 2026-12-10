import { distanceKm } from './geo';
import { Coordinate } from './types';

// For testing without actually driving: the truck drives along the route by itself.

// How fast the simulated truck drives, and how much faster than real life we play it.
export const SIMULATED_SPEED_KMH = 80;
export const SPEED_UP = 30; // 30x: one real minute = 30 simulated minutes

// For each point of the path: how many km from the start it is.
export function cumulativeKm(path: Coordinate[]): number[] {
  const result = [0];
  for (let i = 1; i < path.length; i++) {
    result.push(result[i - 1] + distanceKm(path[i - 1], path[i]));
  }
  return result;
}

// The position on the path after driving `km` kilometers.
export function positionAt(path: Coordinate[], cumulative: number[], km: number): Coordinate {
  if (km <= 0) return path[0];
  const last = path.length - 1;
  if (km >= cumulative[last]) return path[last];

  // Find the piece of road we're on, then the spot between its two ends.
  let i = 1;
  while (cumulative[i] < km) i++;
  const pieceLength = cumulative[i] - cumulative[i - 1];
  const fraction = pieceLength === 0 ? 0 : (km - cumulative[i - 1]) / pieceLength;
  return {
    latitude: path[i - 1].latitude + (path[i].latitude - path[i - 1].latitude) * fraction,
    longitude: path[i - 1].longitude + (path[i].longitude - path[i - 1].longitude) * fraction,
  };
}
