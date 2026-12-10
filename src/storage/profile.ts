import AsyncStorage from '@react-native-async-storage/async-storage';
import { useEffect, useState } from 'react';
import { AvatarBackgroundKind } from '../components/AvatarBackground';

// Your profile settings, saved on the phone (later also on the server).
const KEY = 'profile-background';

const listeners = new Set<(kind: AvatarBackgroundKind) => void>();

export async function saveAvatarBackground(kind: AvatarBackgroundKind): Promise<void> {
  await AsyncStorage.setItem(KEY, kind);
  listeners.forEach((listener) => listener(kind));
}

// The chosen background for your profile picture; updates by itself after saving.
export function useAvatarBackground(): AvatarBackgroundKind {
  const [kind, setKind] = useState<AvatarBackgroundKind>('sunset');
  useEffect(() => {
    AsyncStorage.getItem(KEY)
      .then((saved) => saved && setKind(saved as AvatarBackgroundKind))
      .catch(() => {});
    listeners.add(setKind);
    return () => {
      listeners.delete(setKind);
    };
  }, []);
  return kind;
}
