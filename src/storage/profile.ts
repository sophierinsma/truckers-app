import AsyncStorage from '@react-native-async-storage/async-storage';
import { useEffect, useState } from 'react';
import { AVATARS } from '../avatar/avatars';
import { AvatarBackgroundKind } from '../components/AvatarBackground';

// Your profile, saved on the phone (later also on the server, so friends see it).
export type Profile = {
  name: string;
  bio: string;
  background: AvatarBackgroundKind; // the sky behind your profile picture
  avatar: number; // your character in your profile picture (see src/avatar/avatars.ts)
};

export const defaultProfile: Profile = {
  name: 'Driver',
  bio: '',
  background: 'sunset',
  avatar: 0,
};

const KEY = 'profile';

// Parts of the app that want to know when the profile changes.
const listeners = new Set<(profile: Profile) => void>();

export async function loadProfile(): Promise<Profile> {
  try {
    const saved = await AsyncStorage.getItem(KEY);
    if (!saved) return defaultProfile;
    const profile = JSON.parse(saved);
    // Fill in anything that's missing (things added in newer versions of the app).
    return {
      ...defaultProfile,
      ...profile,
      // A test version saved a built character here instead of a number, and
      // a few characters were removed later: use the first one then.
      avatar:
        Number.isInteger(profile.avatar) && profile.avatar < AVATARS.length ? profile.avatar : 0,
    };
  } catch {
    return defaultProfile;
  }
}

export async function saveProfile(profile: Profile): Promise<void> {
  await AsyncStorage.setItem(KEY, JSON.stringify(profile));
  listeners.forEach((listener) => listener(profile));
}

// Use your profile in a component; it updates by itself after saving.
export function useProfile(): Profile {
  const [profile, setProfile] = useState(defaultProfile);
  useEffect(() => {
    loadProfile().then(setProfile);
    listeners.add(setProfile);
    return () => {
      listeners.delete(setProfile);
    };
  }, []);
  return profile;
}
