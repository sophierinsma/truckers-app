import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { ComponentProps, useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import GradientButton from '../components/GradientButton';
import { Card, Glass, ProgressBar, Screen, Segmented } from '../components/ui';
import { t } from '../i18n';
import { previewDriver, previewRewards, previewSeason } from '../mock/previewData';
import { colors, gradients } from '../theme';

type IconName = ComponentProps<typeof MaterialCommunityIcons>['name'];

// PREVIEW: the monthly battle pass. Nothing can be unlocked or bought yet.
export default function SeasonScreen() {
  const [tab, setTab] = useState(0); // 0 = battle pass, 1 = challenges
  const driver = previewDriver;

  return (
    <Screen title={t('tabSeason')}>
      {/* Season banner: dark navy with a soft sunset on the right. */}
      <View style={styles.banner}>
        <LinearGradient
          colors={['#24164a', '#121a33']}
          start={{ x: 0, y: 0 }}
          end={{ x: 1, y: 1 }}
          style={StyleSheet.absoluteFill}
        />
        <LinearGradient
          colors={['rgba(255,72,120,0)', 'rgba(255,72,120,0.35)', 'rgba(255,160,70,0.5)']}
          start={{ x: 0.3, y: 0.2 }}
          end={{ x: 1, y: 1 }}
          style={StyleSheet.absoluteFill}
        />
        <MaterialCommunityIcons
          name="truck-fast-outline"
          size={96}
          color="rgba(255,255,255,0.12)"
          style={styles.bannerTruck}
        />
        <Glass style={styles.daysLeft}>
          <MaterialCommunityIcons name="clock-outline" size={14} color={colors.text} />
          <Text style={styles.daysLeftText}>{t('daysLeft', { days: previewSeason.daysLeft })}</Text>
        </Glass>
        <Text style={styles.seasonNumber}>{t('season', { number: previewSeason.number })}</Text>
        <Text style={styles.seasonTheme}>{previewSeason.theme}</Text>
      </View>

      <Segmented options={[t('battlePass'), t('challenges')]} selected={tab} onSelect={setTab} />

      {/* Your level and XP */}
      <View style={styles.levelRow}>
        <View style={styles.levelBadge}>
          <Text style={styles.levelSmall}>{t('levelShort')}</Text>
          <Text style={styles.levelBig}>{driver.level}</Text>
        </View>
        <View style={styles.levelInfo}>
          <Text style={styles.xpText}>
            {driver.xp.toLocaleString()} / {driver.xpForNextLevel.toLocaleString()} XP
          </Text>
          <ProgressBar progress={driver.xp / driver.xpForNextLevel} />
        </View>
      </View>

      {/* The reward track: the levels on a line, free rewards above, premium below. */}
      <Card>
        <View style={styles.trackRow}>
          <View style={styles.trackLabel} />
          <View style={styles.levelsLine}>
            <View style={styles.line} />
            {previewRewards.map((reward) => {
              const current = reward.level === driver.level;
              return (
                <View key={reward.level} style={styles.cell}>
                  <View
                    style={[
                      styles.levelDot,
                      reward.unlocked && styles.levelDotDone,
                      current && styles.levelDotCurrent,
                    ]}
                  >
                    <Text style={[styles.levelDotText, current && { color: colors.textOnAccent }]}>
                      {reward.level}
                    </Text>
                  </View>
                </View>
              );
            })}
          </View>
        </View>

        <View style={styles.trackRow}>
          <Text style={styles.trackLabel}>{t('freeTrack')}</Text>
          {previewRewards.map((reward) => (
            <View key={reward.level} style={styles.cell}>
              <RewardTile
                icon={reward.free.icon}
                unlocked={reward.unlocked}
                current={reward.level === driver.level}
              />
            </View>
          ))}
        </View>

        <View style={[styles.trackRow, styles.lastRow]}>
          <Text style={[styles.trackLabel, { color: colors.amber }]}>{t('premiumTrack')}</Text>
          {previewRewards.map((reward) => (
            <View key={reward.level} style={styles.cell}>
              <RewardTile
                icon={reward.premium.icon}
                unlocked={false}
                premium
                current={reward.level === driver.level}
              />
            </View>
          ))}
        </View>
      </Card>

      <GradientButton gradient={gradients.amber} onPress={() => {}}>
        <View style={styles.upgrade}>
          <MaterialCommunityIcons name="crown" size={20} color={colors.textOnAccent} />
          <Text style={styles.upgradeText}>{t('upgradePremium')}</Text>
        </View>
      </GradientButton>
    </Screen>
  );
}

// One reward: its icon, with a check if you have it or a lock if you don't.
function RewardTile(props: {
  icon: IconName;
  unlocked: boolean;
  premium?: boolean;
  current: boolean;
}) {
  const accent = props.premium ? colors.amber : colors.cyan;
  return (
    <View style={[styles.tile, props.current && { borderColor: accent }]}>
      <MaterialCommunityIcons
        name={props.icon}
        size={28}
        color={props.unlocked ? colors.text : colors.textMuted}
      />
      <View style={[styles.status, props.unlocked && { backgroundColor: colors.cyan }]}>
        <MaterialCommunityIcons
          name={props.unlocked ? 'check-bold' : 'lock'}
          size={11}
          color={props.unlocked ? colors.textOnAccent : colors.textMuted}
        />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  banner: {
    borderRadius: 20,
    overflow: 'hidden',
    padding: 20,
    minHeight: 150,
    justifyContent: 'flex-end',
    borderWidth: 1,
    borderColor: colors.glassBorder,
  },
  bannerTruck: {
    position: 'absolute',
    right: 16,
    top: 34,
  },
  daysLeft: {
    position: 'absolute',
    top: 14,
    right: 14,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
    paddingHorizontal: 10,
    paddingVertical: 5,
  },
  daysLeftText: {
    color: colors.text,
    fontSize: 12,
  },
  seasonNumber: {
    color: colors.text,
    fontSize: 32,
    fontWeight: '800',
    fontStyle: 'italic',
  },
  seasonTheme: {
    color: colors.text,
    fontSize: 17,
    fontWeight: '600',
    opacity: 0.9,
  },
  levelRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 16,
  },
  levelBadge: {
    width: 60,
    height: 60,
    borderRadius: 16,
    borderWidth: 2,
    borderColor: colors.amber,
    backgroundColor: colors.panel,
    alignItems: 'center',
    justifyContent: 'center',
  },
  levelSmall: {
    color: colors.textMuted,
    fontSize: 11,
    fontWeight: '700',
  },
  levelBig: {
    color: colors.text,
    fontSize: 22,
    fontWeight: '800',
  },
  levelInfo: {
    flex: 1,
    gap: 8,
  },
  xpText: {
    color: colors.text,
    fontSize: 14,
    fontWeight: '600',
    textAlign: 'right',
  },
  trackRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    marginBottom: 10,
  },
  lastRow: {
    marginBottom: 0,
  },
  trackLabel: {
    width: 64,
    color: colors.textMuted,
    fontSize: 12,
    fontWeight: '700',
  },
  // The row with the level circles takes the room of the three reward columns.
  levelsLine: {
    flex: 3,
    flexDirection: 'row',
    gap: 8,
    alignItems: 'center',
  },
  // The thin line the level circles sit on.
  line: {
    position: 'absolute',
    left: 0,
    right: 0,
    height: 2,
    backgroundColor: colors.border,
  },
  cell: {
    flex: 1,
    alignItems: 'center',
  },
  levelDot: {
    width: 32,
    height: 32,
    borderRadius: 16,
    backgroundColor: colors.panel,
    borderWidth: 2,
    borderColor: colors.border,
    alignItems: 'center',
    justifyContent: 'center',
  },
  levelDotDone: {
    borderColor: colors.purple,
  },
  levelDotCurrent: {
    backgroundColor: colors.amber,
    borderColor: colors.amber,
  },
  levelDotText: {
    color: colors.text,
    fontSize: 13,
    fontWeight: '700',
  },
  tile: {
    width: '100%',
    aspectRatio: 1,
    borderRadius: 14,
    borderWidth: 1.5,
    borderColor: colors.border,
    backgroundColor: colors.input,
    alignItems: 'center',
    justifyContent: 'center',
  },
  status: {
    position: 'absolute',
    top: 6,
    right: 6,
    width: 18,
    height: 18,
    borderRadius: 9,
    backgroundColor: colors.panel,
    alignItems: 'center',
    justifyContent: 'center',
  },
  upgrade: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 8,
    paddingVertical: 2,
  },
  upgradeText: {
    color: colors.textOnAccent,
    fontSize: 17,
    fontWeight: 'bold',
  },
});
