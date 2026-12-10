// Example data for the preview screens (garage, cabin, season, profile).
// None of this is real yet: it only shows how the screens will look.
// Later this data comes from the server.

export const previewDriver = {
  name: 'Driver',
  level: 24,
  xp: 7250,
  xpForNextLevel: 10000,
  totalKm: 248500,
  countries: 14,
  achievements: 36,
  friendCount: 27,
};

// Paint colors you can pick in the garage. Each has a name and a rarity.
export const previewPaints = [
  { name: 'Azure Stripe', color: '#2f6bff', rare: true },
  { name: 'Arctic White', color: '#e6e8f0', rare: false },
  { name: 'Racing Red', color: '#d6334a', rare: false },
  { name: 'Sunset Orange', color: '#fb8c35', rare: false },
  { name: 'Neon Violet', color: '#9a61fd', rare: true },
  { name: 'Midnight Black', color: '#1f2430', rare: false },
  { name: 'Forest Green', color: '#2e8b57', rare: false },
  { name: 'Sunflower', color: '#f5c518', rare: false },
  { name: 'Sky Blue', color: '#5ab8ff', rare: false },
  { name: 'Lagoon Teal', color: '#14b8a6', rare: false },
  { name: 'Chrome Silver', color: '#aeb6c2', rare: true },
  { name: 'Gold Rush', color: '#d4a84a', rare: true },
  // More metallic colors. New colors always go at the end: saved choices point to
  // a color by its place in this list.
  { name: 'Ruby Red', color: '#c4102e', rare: true },
  { name: 'Emerald', color: '#12a05c', rare: true },
  { name: 'Copper', color: '#c46a3a', rare: true },
  { name: 'Midnight Blue', color: '#23389a', rare: true },
  { name: 'Gunmetal', color: '#5a6372', rare: true },
  { name: 'Rose Gold', color: '#e3a08e', rare: true },
  { name: 'Lime Flash', color: '#8fd400', rare: true },
  { name: 'Pearl White', color: '#f2efe6', rare: true },
];

export const previewSeason = {
  number: 1,
  theme: 'Retro Trucks',
  daysLeft: 34,
};

// A few levels of the battle pass. `unlocked` means you already have that level.
// The icons are names from MaterialCommunityIcons.
export const previewRewards = [
  {
    level: 23,
    unlocked: true,
    free: { name: 'Light bar', icon: 'car-light-high' },
    premium: { name: 'Chrome horns', icon: 'bullhorn-outline' },
  },
  {
    level: 24,
    unlocked: true,
    free: { name: 'Orange stripe', icon: 'palette-swatch-outline' },
    premium: { name: 'Retro livery', icon: 'truck-outline' },
  },
  {
    level: 25,
    unlocked: false,
    free: { name: 'Steel rims', icon: 'tire' },
    premium: { name: 'Gold rims', icon: 'star-circle-outline' },
  },
] as const;

// Colors for the stripes of a livery.
export const previewStripeColors = ['#ff2a6d', '#33e3fc', '#f5b54a', '#ffffff', '#111827'];

// Headlight colors: warm, cold, white and blue.
export const previewLightColors = [
  { key: 'warm', color: '#ffc985' },
  { key: 'cold', color: '#cfe6ff' },
  { key: 'white', color: '#ffffff' },
  { key: 'blue', color: '#5f9bff' },
] as const;
