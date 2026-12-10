import { MaterialCommunityIcons } from '@expo/vector-icons';
import { ComponentProps } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import { Card, ProgressBar, Screen, Tag } from '../components/ui';
import { t } from '../i18n';
import { previewDriver } from '../mock/previewData';
import { colors, glow } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

// Example colors for the friends' trucks.
const FRIEND_COLORS = [colors.amber, colors.cyan, colors.purple, '#d6334a'];

// PREVIEW: your driver profile, with example numbers.
export default function ProfileScreen() {
  const driver = previewDriver;

  return (
    <Screen title={t('driverProfile')}>
      {/* Name, level and XP */}
      <Card style={styles.headerCard} sunset>
        <View style={[styles.avatar, glow(colors.cyan)]}>
          <MaterialCommunityIcons name="truck" size={48} color={colors.cyan} />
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
          color={colors.cyan}
        />
        <Stat
          icon="flag-outline"
          value={`${driver.countries}`}
          label={t('countries')}
          color={colors.purple}
        />
        <Stat
          icon="trophy-outline"
          value={`${driver.achievements}`}
          label={t('achievements')}
          color={colors.amber}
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
          {FRIEND_COLORS.map((color) => (
            <View key={color} style={[styles.friend, { borderColor: color }, glow(color)]}>
              <MaterialCommunityIcons name="truck" size={26} color={color} />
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

function Stat(props: { icon: IconName; value: string; label: string; color: string }) {
  return (
    <View style={styles.stat}>
      <View style={glow(props.color)}>
        <MaterialCommunityIcons name={props.icon} size={26} color={props.color} />
      </View>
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
    borderColor: colors.cyan,
    backgroundColor: colors.input,
    alignItems: 'center',
    justifyContent: 'center',
  },
  headerInfo: {
    flex: 1,
    gap: 6,
  },
  name: {
    color: colors.text,
    fontSize: 26,
    fontWeight: '800',
    fontStyle: 'italic',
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
    backgroundColor: colors.input,
    alignItems: 'center',
    justifyContent: 'center',
  },
  addFriend: {
    borderColor: colors.border,
  },
});
