// Everything you can choose for your character (the face on your profile).

export type HairStyle =
  | 'none'
  | 'buzz'
  | 'short'
  | 'quiff'
  | 'curly'
  | 'afro'
  | 'bob'
  | 'long'
  | 'bun'
  | 'ponytail';
export type FacialHair = 'none' | 'stubble' | 'mustache' | 'goatee' | 'beard';
export type Eyebrows = 'natural' | 'thin' | 'thick' | 'arched';
export type Glasses = 'none' | 'round' | 'square' | 'aviators';
export type Headwear = 'none' | 'cap' | 'beanie';

export const HAIR_STYLES: HairStyle[] = [
  'none',
  'buzz',
  'short',
  'quiff',
  'curly',
  'afro',
  'bob',
  'long',
  'bun',
  'ponytail',
];
export const FACIAL_HAIR: FacialHair[] = ['none', 'stubble', 'mustache', 'goatee', 'beard'];
export const EYEBROWS: Eyebrows[] = ['natural', 'thin', 'thick', 'arched'];
export const GLASSES: Glasses[] = ['none', 'round', 'square', 'aviators'];
export const HEADWEAR: Headwear[] = ['none', 'cap', 'beanie'];

export const SKIN_TONES = [
  '#ffdcbd',
  '#f3c89d',
  '#e2ad7a',
  '#c98e5c',
  '#a8703f',
  '#8a5530',
  '#6b3f22',
  '#4b2b17',
];
export const HAIR_COLORS = [
  '#1f1a17', // black
  '#3b2a20', // dark brown
  '#6a4730', // brown
  '#8a3b1f', // auburn
  '#b5462a', // red
  '#d9b26a', // blonde
  '#ece2c8', // platinum
  '#9a9a9a', // grey
  '#2f6bff', // blue
  '#ff5fa2', // pink
];
export const EYE_COLORS = [
  '#6b4226', // brown
  '#8e7340', // hazel
  '#3f8f5a', // green
  '#3d7cc9', // blue
  '#7d8a96', // grey
  '#c58b2b', // amber
];
// For the shirt and the cap.
export const CLOTHES_COLORS = [
  '#33e3fc', // cyan
  '#9a61fd', // violet
  '#d6334a', // red
  '#fb8c35', // orange
  '#2e8b57', // green
  '#23389a', // navy
  '#1f2430', // black
  '#e6e8f0', // white
];

// Numbers point into the color lists above.
export type AvatarLook = {
  skin: number;
  hair: HairStyle;
  hairColor: number;
  facialHair: FacialHair;
  eyebrows: Eyebrows;
  eyeColor: number;
  glasses: Glasses;
  headwear: Headwear;
  clothesColor: number;
};

export const defaultAvatarLook: AvatarLook = {
  skin: 2,
  hair: 'short',
  hairColor: 2,
  facialHair: 'none',
  eyebrows: 'natural',
  eyeColor: 0,
  glasses: 'none',
  headwear: 'cap',
  clothesColor: 0,
};
