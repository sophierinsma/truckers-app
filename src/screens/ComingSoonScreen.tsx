import { StyleSheet, Text, View } from 'react-native';
import { t } from '../i18n';
import { colors } from '../theme';

// A placeholder for parts of the app we haven't built yet (garage, cabin, season, profile).
export default function ComingSoonScreen({ title }: { title: string }) {
  return (
    <View style={styles.container}>
      <Text style={styles.title}>{title}</Text>
      <Text style={styles.text}>{t('comingSoon')}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    ...StyleSheet.absoluteFill,
    backgroundColor: colors.background,
    alignItems: 'center',
    justifyContent: 'center',
    padding: 24,
  },
  title: {
    color: colors.text,
    fontSize: 28,
    fontWeight: '800',
    fontStyle: 'italic',
  },
  text: {
    color: colors.textMuted,
    fontSize: 16,
    marginTop: 8,
  },
});
