import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import AvatarBackground, { AvatarBackgroundKind } from '../components/AvatarBackground';
import { Card, ProgressBar, Screen, Tag } from '../components/ui';
import { t } from '../i18n';
import { useProfile } from '../storage/profile';
import SettingsScreen from './SettingsScreen';
import AvatarEditorScreen from './AvatarEditorScreen';
import Avatar from '../components/Avatar';
import { AvatarLook, defaultAvatarLook } from '../avatar/avatarLook';
import { previewDriver } from '../mock/previewData';
import { colors, type } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];


// Example friends: their character and their background.
const FRIENDS: [Partial<AvatarLook>, AvatarBackgroundKind][] = [
  [{ skin: 6, hair: 'afro', hairColor: 0, headwear: 'none', facialHair: 'beard', clothesColor: 3 }, 'sunny'],
  [{ skin: 0, hair: 'long', hairColor: 5, headwear: 'none', eyeColor: 3, glasses: 'round', clothesColor: 1 }, 'clear'],
  [{ skin: 4, hair: 'none', facialHair: 'goatee', headwear: 'none', glasses: 'aviators', clothesColor: 6 }, 'winter'],
  [{ skin: 2, hair: 'bun', hairColor: 4, headwear: 'none', eyeColor: 5, clothesColor: 5 }, 'autumn'],
];

// PREVIEW: your driver profile, with example numbers.
export default function ProfileScreen() {
  const driver = previewDriver;
  const profile = useProfile();
  const background = profile.background;
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [avatarOpen, setAvatarOpen] = useState(false);

  return (
    <>
    <Screen
      title={t('driverProfile')}
      dusk
      headerRight={
        <Pressable onPress={() => setSettingsOpen(true)} hitSlop={10}>
          <MaterialCommunityIcons name="cog-outline" size={26} color={colors.text} />
        </Pressable>
      }
    >
      {/* Name, level and XP */}
      <Card style={styles.headerCard}>
        {/* Your profile picture: your character, against the sky you chose.
            Tap it to change your character. */}
        <Pressable onPress={() => setAvatarOpen(true)}>
          <View style={styles.avatar}>
            <AvatarBackground kind={background} />
            <Avatar look={profile.avatar} size={92} crop="portrait" />
          </View>
          <View style={styles.editBadge}>
            <MaterialCommunityIcons name="pencil" size={14} color={colors.textOnAccent} />
          </View>
        </Pressable>
        <View style={styles.headerInfo}>
          <Text style={styles.name} numberOfLines={1}>
            {profile.name}
          </Text>
          <Tag text={t('level', { level: driver.level })} color={colors.purple} />
          <Text style={styles.xp}>
            {driver.xp.toLocaleString()} / {driver.xpForNextLevel.toLocaleString()} XP
          </Text>
          <ProgressBar progress={driver.xp / driver.xpForNextLevel} />
        </View>
      </Card>

      {/* Statistics */}
      <Card style={styles.stats}>
        <Stat
          icon="road-variant"
          value={`${driver.totalKm.toLocaleString()} km`}
          label={t('totalDistance')}
        />
        <Stat
          icon="flag-outline"
          value={`${driver.countries}`}
          label={t('countries')}
        />
        <Stat
          icon="trophy-outline"
          value={`${driver.achievements}`}
          label={t('achievements')}
        />
      </Card>

      {/* About */}
      <Card>
        <Text style={styles.cardTitle}>{t('about')}</Text>
        <View style={styles.aboutRow}>
          <MaterialCommunityIcons name="truck-outline" size={20} color={colors.textMuted} />
          <Text style={[styles.aboutText, !profile.bio && styles.aboutEmpty]}>
            {profile.bio || t('noBio')}
          </Text>
        </View>
      </Card>

      {/* Friends */}
      <Card>
        <Text style={styles.cardTitle}>{t('friends', { count: driver.friendCount })}</Text>
        <View style={styles.friends}>
          {FRIENDS.map(([friend, sky]) => (
            <View key={sky} style={styles.friend}>
              <AvatarBackground kind={sky} />
              <Avatar look={{ ...defaultAvatarLook, ...friend }} size={48} crop="portrait" />
            </View>
          ))}
          <View style={[styles.friend, styles.addFriend]}>
            <MaterialCommunityIcons name="plus" size={28} color={colors.text} />
          </View>
        </View>
      </Card>
    </Screen>
    {/* Settings open on top of the profile. */}
    {settingsOpen && <SettingsScreen onClose={() => setSettingsOpen(false)} />}
    {avatarOpen && <AvatarEditorScreen onClose={() => setAvatarOpen(false)} />}
    </>
  );
}

function Stat(props: { icon: IconName; value: string; label: string }) {
  return (
    <View style={styles.stat}>
      <MaterialCommunityIcons name={props.icon} size={26} color={colors.text} />
      <Text style={styles.statValue}>{props.value}</Text>
      <Text style={styles.statLabel}>{props.label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  headerCard: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 16,
  },
  avatar: {
    width: 96,
    height: 96,
    borderRadius: 20,
    borderWidth: 2,
    borderColor: colors.glassBorder,
    overflow: 'hidden',
    alignItems: 'center',
    justifyContent: 'center',
  },
  // A small pencil in the corner, to show you can change your character.
  editBadge: {
    position: 'absolute',
    right: -4,
    bottom: -4,
    width: 26,
    height: 26,
    borderRadius: 13,
    backgroundColor: colors.cyan,
    borderWidth: 2,
    borderColor: colors.background,
    alignItems: 'center',
    justifyContent: 'center',
  },
  headerInfo: {
    flex: 1,
    gap: 6,
  },
  name: {
    color: colors.text,
    fontSize: 24,
    fontWeight: '700',
  },
  xp: {
    color: colors.textMuted,
    fontSize: 13,
  },
  stats: {
    flexDirection: 'row',
  },
  stat: {
    flex: 1,
    alignItems: 'center',
    gap: 4,
  },
  statValue: {
    color: colors.text,
    fontSize: 16,
    fontWeight: '700',
  },
  statLabel: {
    color: colors.textMuted,
    fontSize: 12,
    textAlign: 'center',
  },
  cardTitle: {
    ...type.cardTitle,
    marginBottom: 10,
  },
  aboutRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
  },
  aboutEmpty: {
    color: colors.textMuted,
  },
  aboutText: {
    color: colors.text,
    fontSize: 15,
  },
  friends: {
    flexDirection: 'row',
    gap: 10,
  },
  friend: {
    width: 52,
    height: 52,
    borderRadius: 26,
    borderWidth: 2,
    borderColor: colors.glassBorder,
    backgroundColor: colors.input,
    alignItems: 'center',
    justifyContent: 'center',
    overflow: 'hidden',
  },
  addFriend: {
    borderColor: colors.border,
  },
});
