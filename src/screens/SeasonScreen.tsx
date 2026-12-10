import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import GradientButton from '../components/GradientButton';
import { Card, Glass, ProgressBar, Screen, Segmented } from '../components/ui';
import { t } from '../i18n';
import { previewDriver, previewRewards, previewSeason } from '../mock/previewData';
import { colors, glow, gradients } from '../theme';

// PREVIEW: the monthly battle pass. Nothing can be unlocked or bought yet.
export default function SeasonScreen() {
  const [tab, setTab] = useState(0); // 0 = battle pass, 1 = challenges
  const driver = previewDriver;

  return (
    <Screen title={t('tabSeason')}>
      {/* Season banner: a retro sunset with a neon grid on the ground (synthwave style). */}
      <View style={styles.banner}>
        <LinearGradient
          colors={['#1a0b3d', '#5b2a86', '#ff4878', '#ffa046']}
          locations={[0, 0.4, 0.8, 1]}
          style={styles.bannerSky}
        />
        <View style={styles.bannerSun} />
        <View style={styles.bannerGround}>
          {[0, 1, 2, 3].map((i) => (
            <View key={i} style={[styles.gridLine, { top: 6 + i * i * 6 }]} />
          ))}
        </View>
        <LinearGradient
          colors={['rgba(9,18,36,0)', 'rgba(9,18,36,0.85)']}
          style={StyleSheet.absoluteFill}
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
        <View style={[styles.levelBadge, glow(colors.amber)]}>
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

      {/* The reward track: a column per level, free reward on top, premium below. */}
      <Card sunset>
        <View style={styles.track}>
          <View style={styles.trackLabels}>
            <Text style={styles.trackLabel}>{t('freeTrack')}</Text>
            <Text style={[styles.trackLabel, { color: colors.amber }]}>{t('premiumTrack')}</Text>
          </View>
          {previewRewards.map((reward) => {
            const current = reward.level === driver.level;
            return (
              <View key={reward.level} style={styles.column}>
                <View
                  style={[styles.levelDot, current && styles.levelDotCurrent, current && glow(colors.amber)]}
                >
                  <Text style={[styles.levelDotText, current && { color: colors.textOnAccent }]}>
                    {reward.level}
                  </Text>
                </View>
                <RewardTile name={reward.free} unlocked={reward.unlocked} current={current} />
                <RewardTile name={reward.premium} unlocked={false} premium current={current} />
              </View>
            );
          })}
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

// One reward in the track: a check if you have it, a lock if you don't.
function RewardTile(props: { name: string; unlocked: boolean; premium?: boolean; current: boolean }) {
  return (
    <Glass
      radius={12}
      style={[
        styles.tile,
        props.current && { borderColor: props.premium ? colors.amber : colors.cyan, borderWidth: 2 },
        props.current && glow(props.premium ? colors.amber : colors.cyan),
      ]}
    >
      <MaterialCommunityIcons
        name={props.unlocked ? 'check-circle' : 'lock'}
        size={20}
        color={props.unlocked ? colors.cyan : colors.textMuted}
      />
      <Text style={styles.tileText} numberOfLines={2}>
        {props.name}
      </Text>
    </Glass>
  );
}

const styles = StyleSheet.create({
  banner: {
    borderRadius: 22,
    overflow: 'hidden',
    padding: 20,
    minHeight: 170,
    justifyContent: 'flex-end',
    borderWidth: 1,
    borderColor: colors.glassBorder,
  },
  bannerSky: {
    position: 'absolute',
    top: 0,
    left: 0,
    right: 0,
    height: '65%',
  },
  bannerSun: {
    position: 'absolute',
    top: '30%',
    right: 40,
    width: 90,
    height: 90,
    borderRadius: 45,
    backgroundColor: '#ffcf6b',
    ...glow('#ff9a4a'),
  },
  bannerGround: {
    position: 'absolute',
    top: '65%',
    left: 0,
    right: 0,
    bottom: 0,
    backgroundColor: '#140a2a',
  },
  // Horizontal neon lines on the ground, further apart closer to you.
  gridLine: {
    position: 'absolute',
    left: 0,
    right: 0,
    height: 1,
    backgroundColor: 'rgba(255,72,120,0.6)',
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
    fontSize: 36,
    fontWeight: '800',
    fontStyle: 'italic',
    textShadowColor: '#ff4878',
    textShadowRadius: 12,
    textShadowOffset: { width: 0, height: 0 },
  },
  seasonTheme: {
    color: colors.text,
    fontSize: 18,
    fontWeight: '600',
  },
  levelRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 16,
  },
  levelBadge: {
    width: 64,
    height: 64,
    borderRadius: 16,
    borderWidth: 3,
    borderColor: colors.amber,
    backgroundColor: colors.background,
    alignItems: 'center',
    justifyContent: 'center',
  },
  levelSmall: {
    color: colors.text,
    fontSize: 12,
    fontWeight: '700',
  },
  levelBig: {
    color: colors.text,
    fontSize: 24,
    fontWeight: '800',
  },
  levelInfo: {
    flex: 1,
    gap: 8,
  },
  xpText: {
    color: colors.text,
    fontSize: 15,
    fontWeight: '600',
    textAlign: 'center',
  },
  track: {
    flexDirection: 'row',
    gap: 8,
  },
  trackLabels: {
    justifyContent: 'flex-end',
    gap: 60,
    paddingBottom: 30,
  },
  trackLabel: {
    color: colors.textMuted,
    fontSize: 12,
    fontWeight: '700',
  },
  column: {
    flex: 1,
    alignItems: 'center',
    gap: 8,
  },
  levelDot: {
    width: 36,
    height: 36,
    borderRadius: 18,
    backgroundColor: colors.input,
    borderWidth: 2,
    borderColor: colors.purple,
    alignItems: 'center',
    justifyContent: 'center',
  },
  levelDotCurrent: {
    backgroundColor: colors.amber,
    borderColor: colors.amber,
  },
  levelDotText: {
    color: colors.text,
    fontWeight: '700',
  },
  tile: {
    width: '100%',
    height: 80,
    alignItems: 'center',
    justifyContent: 'center',
    padding: 6,
    gap: 4,
  },
  tileText: {
    color: colors.textMuted,
    fontSize: 11,
    textAlign: 'center',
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
