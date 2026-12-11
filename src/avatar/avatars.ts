import { ImageSourcePropType } from 'react-native';

// The characters you can choose as your profile picture: 3D heads from the
// "Free 3D Memoji Avatars Pack" on the Figma Community, made smaller (256 x 256 WebP).
// Your choice is saved as a number: the place in this list.
export const AVATARS: ImageSourcePropType[] = [
  require('../../assets/avatars/1.webp'),
  require('../../assets/avatars/2.webp'),
  require('../../assets/avatars/3.webp'),
  require('../../assets/avatars/4.webp'),
  require('../../assets/avatars/5.webp'),
  require('../../assets/avatars/6.webp'),
  require('../../assets/avatars/7.webp'),
  require('../../assets/avatars/8.webp'),
  require('../../assets/avatars/9.webp'),
  require('../../assets/avatars/10.webp'),
  require('../../assets/avatars/11.webp'),
  require('../../assets/avatars/12.webp'),
  require('../../assets/avatars/13.webp'),
  require('../../assets/avatars/14.webp'),
  require('../../assets/avatars/15.webp'),
  require('../../assets/avatars/16.webp'),
  require('../../assets/avatars/17.webp'),
  require('../../assets/avatars/18.webp'),
  require('../../assets/avatars/19.webp'),
  require('../../assets/avatars/20.webp'),
  require('../../assets/avatars/21.webp'),
  require('../../assets/avatars/22.webp'),
  require('../../assets/avatars/23.webp'),
  require('../../assets/avatars/24.webp'),
  require('../../assets/avatars/25.webp'),
  require('../../assets/avatars/26.webp'),
  require('../../assets/avatars/27.webp'),
  require('../../assets/avatars/28.webp'),
  require('../../assets/avatars/29.webp'),
  require('../../assets/avatars/30.webp'),
  require('../../assets/avatars/31.webp'),
  require('../../assets/avatars/32.webp'),
  require('../../assets/avatars/33.webp'),
  require('../../assets/avatars/34.webp'),
  require('../../assets/avatars/35.webp'),
  require('../../assets/avatars/36.webp'),
  require('../../assets/avatars/37.webp'),
  require('../../assets/avatars/38.webp'),
  require('../../assets/avatars/39.webp'),
  require('../../assets/avatars/40.webp'),
  require('../../assets/avatars/41.webp'),
  require('../../assets/avatars/42.webp'),
  require('../../assets/avatars/43.webp'),
  require('../../assets/avatars/44.webp'),
  require('../../assets/avatars/45.webp'),
];

// The picture for a saved choice (the first one if the number isn't valid).
export function avatarImage(index: number): ImageSourcePropType {
  return AVATARS[index] ?? AVATARS[0];
}
