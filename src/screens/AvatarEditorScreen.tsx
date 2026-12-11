import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps, useEffect, useState } from 'react';
import { Pressable, StyleSheet, View } from 'react-native';
import {
  AvatarLook,
  CLOTHES_COLORS,
  EYE_COLORS,
  EYEBROWS,
  Eyebrows,
  FACIAL_HAIR,
  FacialHair,
  GLASSES,
  Glasses,
  HAIR_COLORS,
  HAIR_STYLES,
  HairStyle,
  HEADWEAR,
  Headwear,
  SKIN_TONES,
} from '../avatar/avatarLook';
import Avatar, { AvatarCrop } from '../components/Avatar';
import AvatarBackground from '../components/AvatarBackground';
import GradientButton from '../components/GradientButton';
import { CategoryBar, OptionLabel, OptionTile, SwatchRow, TileGrid } from '../components/options';
import { Screen } from '../components/ui';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { defaultProfile, loadProfile, Profile, saveProfile } from '../storage/profile';
import { colors, gradients } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];
type Category = 'face' | 'hair' | 'beard' | 'extras' | 'clothes';

const CATEGORIES: [Category, IconName][] = [
  ['face', 'face-man-outline'],
  ['hair', 'hair-dryer-outline'],
  ['beard', 'mustache'],
  ['extras', 'glasses'],
  ['clothes', 'tshirt-crew-outline'],
];
const CATEGORY_NAMES: Record<Category, TranslationKey> = {
  face: 'avatarFace',
  hair: 'avatarHair',
  beard: 'avatarBeard',
  extras: 'avatarExtras',
  clothes: 'avatarClothes',
};

const HAIR_NAMES: Record<HairStyle, TranslationKey> = {
  none: 'hairNone',
  buzz: 'hairBuzz',
  short: 'hairShort',
  quiff: 'hairQuiff',
  curly: 'hairCurly',
  afro: 'hairAfro',
  bob: 'hairBob',
  long: 'hairLong',
  bun: 'hairBun',
  ponytail: 'hairPonytail',
};
const BEARD_NAMES: Record<FacialHair, TranslationKey> = {
  none: 'optionNone',
  stubble: 'beardStubble',
  mustache: 'beardMustache',
  goatee: 'beardGoatee',
  beard: 'beardFull',
};
const EYEBROW_NAMES: Record<Eyebrows, TranslationKey> = {
  natural: 'browsNatural',
  thin: 'browsThin',
  thick: 'browsThick',
  arched: 'browsArched',
};
const GLASSES_NAMES: Record<Glasses, TranslationKey> = {
  none: 'optionNone',
  round: 'glassesRound',
  square: 'glassesSquare',
  aviators: 'glassesAviators',
};
const HAT_NAMES: Record<Headwear, TranslationKey> = {
  none: 'optionNone',
  cap: 'hatCap',
  beanie: 'hatBeanie',
};

// The size of the little faces on the option tiles.
const TILE_FACE = 64;

// Make your character: the face in your profile picture. Opens on top of the profile.
export default function AvatarEditorScreen({ onClose }: { onClose: () => void }) {
  const [category, setCategory] = useState<Category>('face');
  // A draft: changes only count once you tap Save.
  const [draft, setDraft] = useState<Profile>(defaultProfile);
  const look = draft.avatar;

  useEffect(() => {
    loadProfile().then(setDraft);
  }, []);

  function change(update: Partial<AvatarLook>) {
    setDraft((current) => ({ ...current, avatar: { ...current.avatar, ...update } }));
  }

  async function save() {
    await saveProfile(draft);
    onClose();
  }

  // A row of tiles, each showing your own face with one option tried on.
  function tiles<T extends string>(
    options: T[],
    names: Record<T, TranslationKey>,
    current: T,
    tryOn: (option: T) => Partial<AvatarLook>,
    crop: AvatarCrop,
    // Extra changes only for the little face on the tile (not saved).
    previewOnly: Partial<AvatarLook> = {},
  ) {
    return (
      <TileGrid>
        {options.map((option) => (
          <OptionTile
            key={option}
            active={option === current}
            label={t(names[option])}
            onPress={() => change(tryOn(option))}
          >
            <Avatar look={{ ...look, ...previewOnly, ...tryOn(option) }} size={TILE_FACE} crop={crop} />
          </OptionTile>
        ))}
      </TileGrid>
    );
  }

  return (
    <Screen
      title={t('editAvatar')}
      dusk
      headerRight={
        <Pressable onPress={onClose} hitSlop={10}>
          <MaterialCommunityIcons name="close" size={26} color={colors.text} />
        </Pressable>
      }
      footer={
        <GradientButton
          gradient={gradients.cyan}
          onPress={save}
          icon="content-save-outline"
          label={t('save')}
        />
      }
    >
      {/* Your character, big, against the sky you chose in the settings. */}
      <View style={styles.preview}>
        <AvatarBackground kind={draft.background} />
        <Avatar look={look} size={200} />
      </View>

      <CategoryBar
        categories={CATEGORIES}
        active={category}
        onChange={setCategory}
        label={(key) => t(CATEGORY_NAMES[key])}
      />

      {category === 'face' && (
        <>
          <OptionLabel>{t('skinTone')}</OptionLabel>
          <SwatchRow colors={SKIN_TONES} active={look.skin} onChange={(skin) => change({ skin })} />
          <OptionLabel>{t('eyeColor')}</OptionLabel>
          <SwatchRow
            colors={EYE_COLORS}
            active={look.eyeColor}
            onChange={(eyeColor) => change({ eyeColor })}
          />
          <OptionLabel>{t('eyebrows')}</OptionLabel>
          {tiles(EYEBROWS, EYEBROW_NAMES, look.eyebrows, (eyebrows) => ({ eyebrows }), 'eyes')}
        </>
      )}

      {category === 'hair' && (
        <>
          <OptionLabel>{t('hairColor')}</OptionLabel>
          <SwatchRow
            colors={HAIR_COLORS}
            active={look.hairColor}
            onChange={(hairColor) => change({ hairColor })}
          />
          <OptionLabel>{t('hairStyle')}</OptionLabel>
          {/* Shown without a hat, so you can see the whole hairstyle. */}
          {tiles(HAIR_STYLES, HAIR_NAMES, look.hair, (hair) => ({ hair }), 'head', {
            headwear: 'none',
          })}
        </>
      )}

      {category === 'beard' && (
        <>
          {/* The beard has the same color as the hair. */}
          <OptionLabel>{t('hairColor')}</OptionLabel>
          <SwatchRow
            colors={HAIR_COLORS}
            active={look.hairColor}
            onChange={(hairColor) => change({ hairColor })}
          />
          <OptionLabel>{t('beardStyle')}</OptionLabel>
          {tiles(FACIAL_HAIR, BEARD_NAMES, look.facialHair, (facialHair) => ({ facialHair }), 'chin')}
        </>
      )}

      {category === 'extras' && (
        <>
          <OptionLabel>{t('glasses')}</OptionLabel>
          {tiles(GLASSES, GLASSES_NAMES, look.glasses, (glasses) => ({ glasses }), 'eyes')}
          <OptionLabel>{t('headwear')}</OptionLabel>
          {tiles(HEADWEAR, HAT_NAMES, look.headwear, (headwear) => ({ headwear }), 'head')}
        </>
      )}

      {category === 'clothes' && (
        <>
          <OptionLabel>{t('clothesColor')}</OptionLabel>
          <SwatchRow
            colors={CLOTHES_COLORS}
            active={look.clothesColor}
            onChange={(clothesColor) => change({ clothesColor })}
          />
        </>
      )}
    </Screen>
  );
}

const styles = StyleSheet.create({
  preview: {
    alignSelf: 'center',
    width: 200,
    height: 200,
    borderRadius: 100,
    borderWidth: 2,
    borderColor: colors.glassBorder,
    overflow: 'hidden',
  },
});
