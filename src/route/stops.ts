import { Place } from './types';

// The number each customer stop gets in the route (1, 2, 3…). Breaks don't get a number.
// Returns a list with the same order as `stops`: a number, or null for a break.
export function stopNumbers(stops: Place[]): (number | null)[] {
  let count = 0;
  return stops.map((stop) => (stop.kind === 'break' ? null : ++count));
}
