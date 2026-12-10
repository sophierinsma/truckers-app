import AsyncStorage from '@react-native-async-storage/async-storage';
import { Accessory, Livery } from '../three/truckExtras';

// What you chose in the garage. Numbers point into the lists in src/mock/previewData.ts.
export type GarageChoices = {
  cabPaint: number;
  trailerPaint: number;
  livery: Livery;
  stripeColor: number;
  accessories: Accessory[];
  light: number | null; // null = lights off
};

export const defaultGarageChoices: GarageChoices = {
  cabPaint: 0,
  trailerPaint: 1,
  livery: 'none',
  stripeColor: 0,
  accessories: [],
  light: 0,
};

// The name under which the choices are stored on the phone.
const KEY = 'garage-choices';

// For now the choices are saved on the phone itself. Later, with accounts,
// they'll be saved on the server too, so friends can see your truck.
export async function saveGarageChoices(choices: GarageChoices): Promise<void> {
  await AsyncStorage.setItem(KEY, JSON.stringify(choices));
}

// Returns the saved choices, or the default ones if nothing was saved yet.
export async function loadGarageChoices(): Promise<GarageChoices> {
  try {
    const saved = await AsyncStorage.getItem(KEY);
    return saved ? { ...defaultGarageChoices, ...JSON.parse(saved) } : defaultGarageChoices;
  } catch {
    return defaultGarageChoices;
  }
}
