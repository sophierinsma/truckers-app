import AsyncStorage from '@react-native-async-storage/async-storage';
import { useEffect, useState } from 'react';
import { previewLightColors, previewPaints, previewStripeColors } from '../mock/previewData';
import { Livery } from '../three/livery';
import { TruckLook } from '../three/loadTruck';
import { Accessory } from '../three/truckExtras';
import { Rim, Tire } from '../three/wheels';

// What you chose in the garage. Numbers point into the lists in src/mock/previewData.ts.
export type GarageChoices = {
  cabPaint: number;
  trailerPaint: number;
  livery: Livery;
  // The color of the livery pattern (called stripeColor from when there were only stripes).
  stripeColor: number;
  accessories: Accessory[];
  light: number | null; // null = lights off
  rims: Rim;
  tires: Tire;
};

export const defaultGarageChoices: GarageChoices = {
  cabPaint: 0,
  trailerPaint: 1,
  livery: 'none',
  stripeColor: 0,
  accessories: [],
  light: 0,
  rims: 'steel',
  tires: 'standard',
};

// The name under which the choices are stored on the phone.
const KEY = 'garage-choices';

// For now the choices are saved on the phone itself. Later, with accounts,
// they'll be saved on the server too, so friends can see your truck.
export async function saveGarageChoices(choices: GarageChoices): Promise<void> {
  await AsyncStorage.setItem(KEY, JSON.stringify(choices));
  // Tell everyone who's listening (like the truck on the map) about the new choices.
  listeners.forEach((listener) => listener(choices));
}

// Parts of the app that want to know when new choices are saved.
const listeners = new Set<(choices: GarageChoices) => void>();

// Use the saved garage choices in a component; it updates by itself after saving.
// Example: const { cabPaint } = useSavedGarageChoices();
export function useSavedGarageChoices(): GarageChoices {
  const [choices, setChoices] = useState(defaultGarageChoices);
  useEffect(() => {
    loadGarageChoices().then(setChoices);
    listeners.add(setChoices);
    return () => {
      listeners.delete(setChoices);
    };
  }, []);
  return choices;
}

// Returns the saved choices, or the default ones if nothing was saved yet.
export async function loadGarageChoices(): Promise<GarageChoices> {
  try {
    const saved = await AsyncStorage.getItem(KEY);
    if (!saved) return defaultGarageChoices;
    const choices: GarageChoices = { ...defaultGarageChoices, ...JSON.parse(saved) };
    // Older versions had a side stripe or a double stripe; those are stripes now.
    const old = choices.livery as string;
    if (old === 'side' || old === 'double') choices.livery = 'stripes';
    return choices;
  } catch {
    return defaultGarageChoices;
  }
}

// Your choices as the look of the 3D truck (the numbers turned into real colors).
export function truckLook(choices: GarageChoices): TruckLook {
  const cab = previewPaints[choices.cabPaint] ?? previewPaints[0];
  const trailer = previewPaints[choices.trailerPaint] ?? previewPaints[0];
  return {
    cab: { color: cab.color, metallic: cab.rare },
    trailer: { color: trailer.color, metallic: trailer.rare },
    livery: choices.livery,
    liveryColor: previewStripeColors[choices.stripeColor] ?? previewStripeColors[0],
    accessories: choices.accessories,
    lights: choices.light === null ? null : (previewLightColors[choices.light]?.color ?? null),
    rims: choices.rims,
    tires: choices.tires,
  };
}
