import { MaterialCommunityIcons } from '@expo/vector-icons';
import { useEffect, useState } from 'react';
import { Image, Pressable, StyleSheet, View } from 'react-native';
import { AVATARS, avatarImage } from '../avatar/avatars';
import AvatarBackground, {
  AVATAR_BACKGROUNDS,
  BACKGROUND_NAMES,
} from '../components/AvatarBackground';
import AvatarFrame from '../components/AvatarFrame';
import GradientButton from '../components/GradientButton';
import { OptionTile, TileGrid } from '../components/options';
import { Screen, Segmented } from '../components/ui';
import { t } from '../i18n';
import { defaultProfile, loadProfile, Profile, saveProfile } from '../storage/profile';
import { colors, gradients } from '../theme';

// Your profile picture: choose your character and the sky behind it.
// Opens on top of the profile.
export default function AvatarPickerScreen({ onClose }: { onClose: () => void }) {
  // A draft: the choice only counts once you tap Save.
  const [draft, setDraft] = useState<Profile>(defaultProfile);
  // Which list is shown: 0 = characters, 1 = backgrounds.
  const [tab, setTab] = useState(0);

  useEffect(() => {
    loadProfile().then(setDraft);
  }, []);

  function change(changes: Partial<Profile>) {
    setDraft((current) => ({ ...current, ...changes }));
  }

  async function save() {
    await saveProfile(draft);
    onClose();
  }

  return (
    <Screen
      title={t('profilePicture')}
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
      {/* Your profile picture as it will look, big. */}
      <View style={styles.preview}>
        <AvatarFrame size={180} radius={90} background={draft.background}>
          <Image source={avatarImage(draft.avatar)} style={styles.fill} />
        </AvatarFrame>
      </View>

      <Segmented options={[t('avatar'), t('background')]} selected={tab} onSelect={setTab} />

      {tab === 0 ? (
        // All characters, four in a row. Scroll down to see them all.
        <TileGrid>
          {AVATARS.map((source, index) => (
            <OptionTile
              key={index}
              active={index === draft.avatar}
              onPress={() => change({ avatar: index })}
            >
              <Image source={source} style={styles.fill} />
            </OptionTile>
          ))}
        </TileGrid>
      ) : (
        // The skies, with their names.
        <TileGrid>
          {AVATAR_BACKGROUNDS.map((kind) => (
            <OptionTile
              key={kind}
              active={kind === draft.background}
              label={t(BACKGROUND_NAMES[kind])}
              onPress={() => change({ background: kind })}
            >
              <View style={styles.sky}>
                <AvatarBackground kind={kind} />
              </View>
            </OptionTile>
          ))}
        </TileGrid>
      )}
    </Screen>
  );
}

const styles = StyleSheet.create({
  preview: {
    alignSelf: 'center',
  },
  // The character pictures have room around the head built in, so they fill the space.
  fill: {
    width: '100%',
    height: '100%',
  },
  sky: {
    width: '80%',
    height: '80%',
    borderRadius: 12,
    overflow: 'hidden',
  },
});
