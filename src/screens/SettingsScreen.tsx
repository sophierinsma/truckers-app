import { MaterialCommunityIcons } from '@expo/vector-icons';
import { useEffect, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';
import AvatarBackground, {
  AVATAR_BACKGROUNDS,
  AvatarBackgroundKind,
} from '../components/AvatarBackground';
import GradientButton from '../components/GradientButton';
import { Card, Screen } from '../components/ui';
import { t } from '../i18n';
import { TranslationKey } from '../i18n/translations';
import { defaultProfile, loadProfile, Profile, saveProfile } from '../storage/profile';
import { colors, gradients, sizes, type } from '../theme';

const BACKGROUND_NAMES: Record<AvatarBackgroundKind, TranslationKey> = {
  sunset: 'bgSunset',
  sunny: 'bgSunny',
  morning: 'bgMorning',
  clear: 'bgClear',
  rainy: 'bgRainy',
  autumn: 'bgAutumn',
  winter: 'bgWinter',
};

// The profile settings: your name, a short text about you, and the sky behind
// your profile picture. Opens on top of the profile screen.
export default function SettingsScreen({ onClose }: { onClose: () => void }) {
  // A draft: changes only count once you tap Save.
  const [draft, setDraft] = useState<Profile>(defaultProfile);

  useEffect(() => {
    loadProfile().then(setDraft);
  }, []);

  function change(update: Partial<Profile>) {
    setDraft((current) => ({ ...current, ...update }));
  }

  async function save() {
    await saveProfile({ ...draft, name: draft.name.trim() || defaultProfile.name });
    onClose();
  }

  return (
    <Screen
      title={t('settings')}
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
      <Card>
        <Text style={styles.label}>{t('name')}</Text>
        <TextInput
          style={styles.input}
          value={draft.name}
          onChangeText={(name) => change({ name })}
          placeholder={t('namePlaceholder')}
          placeholderTextColor={colors.textMuted}
          keyboardAppearance="dark"
          maxLength={30}
        />

        <Text style={[styles.label, styles.spaced]}>{t('about')}</Text>
        <TextInput
          style={[styles.input, styles.bio]}
          value={draft.bio}
          onChangeText={(bio) => change({ bio })}
          placeholder={t('bioPlaceholder')}
          placeholderTextColor={colors.textMuted}
          keyboardAppearance="dark"
          multiline
          maxLength={140}
        />
      </Card>

      {/* The sky behind your character in your profile picture. */}
      <Card>
        <Text style={styles.label}>{t('background')}</Text>
        <ScrollView
          horizontal
          showsHorizontalScrollIndicator={false}
          contentContainerStyle={styles.backgrounds}
        >
          {AVATAR_BACKGROUNDS.map((kind) => {
            const active = kind === draft.background;
            return (
              <Pressable key={kind} style={styles.bgOption} onPress={() => change({ background: kind })}>
                <View style={[styles.bgTile, active && styles.bgTileActive]}>
                  <AvatarBackground kind={kind} />
                </View>
                <Text style={[styles.bgLabel, active && { color: colors.text }]} numberOfLines={1}>
                  {t(BACKGROUND_NAMES[kind])}
                </Text>
              </Pressable>
            );
          })}
        </ScrollView>
      </Card>
    </Screen>
  );
}

const styles = StyleSheet.create({
  label: {
    ...type.label,
    marginBottom: 8,
  },
  spaced: {
    marginTop: 16,
  },
  input: {
    ...type.body,
    minHeight: sizes.buttonHeight,
    paddingHorizontal: 16,
    borderRadius: 24,
    backgroundColor: colors.input,
    borderWidth: 1,
    borderColor: colors.border,
  },
  bio: {
    minHeight: 96,
    paddingTop: 14,
    paddingBottom: 14,
    textAlignVertical: 'top',
  },
  backgrounds: {
    gap: 12,
  },
  bgOption: {
    width: 64,
    alignItems: 'center',
    gap: 6,
  },
  bgTile: {
    width: 56,
    height: 56,
    borderRadius: 14,
    overflow: 'hidden',
    borderWidth: 2,
    borderColor: 'transparent',
  },
  bgTileActive: {
    borderColor: colors.cyan,
  },
  bgLabel: {
    color: colors.textMuted,
    fontSize: 11,
  },
});
