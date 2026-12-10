import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps } from 'react';
import { LinearGradient } from 'expo-linear-gradient';
import { Image, StyleSheet, Text, View } from 'react-native';
import { Card, ProgressBar, Screen, Tag } from '../components/ui';
import { t } from '../i18n';
import { previewDriver } from '../mock/previewData';
import { useSavedGarageChoices } from '../storage/garage';
import { TRUCK_AVATARS } from '../three/truckAvatars';
import { colors } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

// Example friends: which truck picture each one has (a number in TRUCK_AVATARS).
const FRIEND_TRUCKS = [3, 1, 4, 2];

// PREVIEW: your driver profile, with example numbers.
export default function ProfileScreen() {
  const driver = previewDriver;
  const { cabPaint } = useSavedGarageChoices();

  return (
    <Screen title={t('driverProfile')} dusk>
      {/* Name, level and XP */}
      <Card style={styles.headerCard}>
        {/* Your profile picture: your own truck in your saved garage color,
            photographed from below against a sunset sky. */}
        <View style={styles.avatar}>
          <LinearGradient
            colors={['#2a1650', '#7b2cbf', '#ff4878', '#ffa046']}
            locations={[0, 0.45, 0.8, 1]}
            style={StyleSheet.absoluteFill}
          />
          <Image source={TRUCK_AVATARS[cabPaint] ?? TRUCK_AVATARS[0]} style={styles.avatarImage} />
        </View>
        <View style={styles.headerInfo}>
          <Text style={styles.name}>{driver.name}</Text>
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
          <Text style={styles.aboutText}>{t('longHaul')} • EU</Text>
        </View>
      </Card>

      {/* Friends */}
      <Card>
        <Text style={styles.cardTitle}>{t('friends', { count: driver.friendCount })}</Text>
        <View style={styles.friends}>
          {FRIEND_TRUCKS.map((truck) => (
            <View key={truck} style={styles.friend}>
              <LinearGradient
                colors={['#2a1650', '#7b2cbf', '#ff4878']}
                style={StyleSheet.absoluteFill}
              />
              <Image source={TRUCK_AVATARS[truck]} style={styles.avatarImage} />
            </View>
          ))}
          <View style={[styles.friend, styles.addFriend]}>
            <MaterialCommunityIcons name="plus" size={28} color={colors.text} />
          </View>
        </View>
      </Card>
    </Screen>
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
  },
  avatarImage: {
    width: '100%',
    height: '100%',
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
    color: colors.text,
    fontSize: 17,
    fontWeight: '600',
    marginBottom: 10,
  },
  aboutRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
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
