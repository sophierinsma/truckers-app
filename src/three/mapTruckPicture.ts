import { useEffect, useState } from 'react';

// The picture of your truck for the map (a file made by MapTruckPictureMaker),
// or null while it isn't made yet.
let current: string | null = null;
const listeners = new Set<(uri: string | null) => void>();

export function setMapTruckPicture(uri: string) {
  current = uri;
  listeners.forEach((listener) => listener(uri));
}

// Use the picture in a component; it updates by itself when a new one is made.
export function useMapTruckPicture(): string | null {
  const [uri, setUri] = useState(current);
  useEffect(() => {
    listeners.add(setUri);
    setUri(current);
    return () => {
      listeners.delete(setUri);
    };
  }, []);
  return uri;
}
