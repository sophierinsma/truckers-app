import AsyncStorage from '@react-native-async-storage/async-storage';
import { useEffect, useState } from 'react';
import { AvatarLook, defaultAvatarLook } from '../avatar/avatarLook';
import { AvatarBackgroundKind } from '../components/AvatarBackground';

// Your profile, saved on the phone (later also on the server, so friends see it).
export type Profile = {
  name: string;
  bio: string;
  background: AvatarBackgroundKind; // the sky behind your profile picture
  avatar: AvatarLook; // your character: the face in your profile picture
};

export const defaultProfile: Profile = {
  name: 'Driver',
  bio: '',
  background: 'sunset',
  avatar: defaultAvatarLook,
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
      avatar: { ...defaultAvatarLook, ...profile.avatar },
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
