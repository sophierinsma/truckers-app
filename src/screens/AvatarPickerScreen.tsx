import { MaterialCommunityIcons } from '@expo/vector-icons';
import { useEffect, useState } from 'react';
import { Image, Pressable, StyleSheet, View } from 'react-native';
import { AVATARS, avatarImage } from '../avatar/avatars';
import AvatarBackground from '../components/AvatarBackground';
import GradientButton from '../components/GradientButton';
import { OptionTile, TileGrid } from '../components/options';
import { Screen } from '../components/ui';
import { t } from '../i18n';
import { defaultProfile, loadProfile, Profile, saveProfile } from '../storage/profile';
import { colors, gradients } from '../theme';

// Choose your character: the face in your profile picture. Opens on top of the profile.
export default function AvatarPickerScreen({ onClose }: { onClose: () => void }) {
  // A draft: the choice only counts once you tap Save.
  const [draft, setDraft] = useState<Profile>(defaultProfile);

  useEffect(() => {
    loadProfile().then(setDraft);
  }, []);

  async function save() {
    await saveProfile(draft);
    onClose();
  }

  return (
    <Screen
      title={t('chooseAvatar')}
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
      {/* The chosen character, big, against the sky you chose in the settings. */}
      <View style={styles.preview}>
        <AvatarBackground kind={draft.background} />
        <Image source={avatarImage(draft.avatar)} style={styles.previewImage} />
      </View>

      {/* All characters, four in a row. Scroll down to see them all. */}
      <TileGrid>
        {AVATARS.map((source, index) => (
          <OptionTile
            key={index}
            active={index === draft.avatar}
            onPress={() => setDraft((current) => ({ ...current, avatar: index }))}
          >
            <Image source={source} style={styles.tileImage} />
          </OptionTile>
        ))}
      </TileGrid>
    </Screen>
  );
}

const styles = StyleSheet.create({
  preview: {
    alignSelf: 'center',
    width: 180,
    height: 180,
    borderRadius: 90,
    borderWidth: 2,
    borderColor: colors.glassBorder,
    overflow: 'hidden',
    alignItems: 'center',
    justifyContent: 'center',
  },
  previewImage: {
    width: 160,
    height: 160,
  },
  tileImage: {
    width: '88%',
    height: '88%',
  },
});
