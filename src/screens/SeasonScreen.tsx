import { MaterialCommunityIcons } from '@expo/vector-icons';
import { LinearGradient } from 'expo-linear-gradient';
import { useState } from 'react';
import { StyleSheet, Text, View } from 'react-native';
import GradientButton from '../components/GradientButton';
import { Card, ProgressBar, Screen, Segmented } from '../components/ui';
import { t } from '../i18n';
import { previewDriver, previewRewards, previewSeason } from '../mock/previewData';
import { colors, gradients } from '../theme';

// PREVIEW: the monthly battle pass. Nothing can be unlocked or bought yet.
export default function SeasonScreen() {
  const [tab, setTab] = useState(0); // 0 = battle pass, 1 = challenges
  const driver = previewDriver;

  return (
    <Screen title={t('tabSeason')}>
      {/* Season banner */}
      <LinearGradient colors={['#3b2a7a', '#1b2138']} style={styles.banner}>
        <View style={styles.daysLeft}>
          <MaterialCommunityIcons name="clock-outline" size={14} color={colors.text} />
          <Text style={styles.daysLeftText}>{t('daysLeft', { days: previewSeason.daysLeft })}</Text>
        </View>
        <Text style={styles.seasonNumber}>{t('season', { number: previewSeason.number })}</Text>
        <Text style={styles.seasonTheme}>{previewSeason.theme}</Text>
      </LinearGradient>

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

      {/* The reward track: a column per level, free reward on top, premium below. */}
      <Card>
        <View style={styles.track}>
          <View style={styles.trackLabels}>
            <Text style={styles.trackLabel}>{t('freeTrack')}</Text>
            <Text style={[styles.trackLabel, { color: colors.amber }]}>{t('premiumTrack')}</Text>
          </View>
          {previewRewards.map((reward) => {
            const current = reward.level === driver.level;
            return (
              <View key={reward.level} style={styles.column}>
                <View style={[styles.levelDot, current && styles.levelDotCurrent]}>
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
    <View
      style={[
        styles.tile,
        props.current && { borderColor: props.premium ? colors.amber : colors.cyan },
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
    </View>
  );
}

const styles = StyleSheet.create({
  banner: {
    borderRadius: 20,
    padding: 20,
    minHeight: 140,
    justifyContent: 'flex-end',
  },
  daysLeft: {
    position: 'absolute',
    top: 14,
    right: 14,
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
    backgroundColor: 'rgba(0,0,0,0.35)',
    borderRadius: 12,
    paddingHorizontal: 10,
    paddingVertical: 4,
  },
  daysLeftText: {
    color: colors.text,
    fontSize: 12,
  },
  seasonNumber: {
    color: colors.text,
    fontSize: 34,
    fontWeight: '800',
    fontStyle: 'italic',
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
    borderRadius: 12,
    borderWidth: 2,
    borderColor: colors.border,
    backgroundColor: colors.input,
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
