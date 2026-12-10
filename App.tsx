import { StatusBar } from 'expo-status-bar';
import { StyleSheet, Text, View } from 'react-native';

// The first screen of the app. For now it only shows a title,
// so we can check that the app runs on a phone.
export default function App() {
  return (
    <View style={styles.container}>
      <Text style={styles.emoji}>🚚</Text>
      <Text style={styles.title}>Truckers</Text>
      <Text style={styles.subtitle}>Step 1: the app runs on your phone!</Text>
      <StatusBar style="auto" />
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#fff',
    alignItems: 'center',
    justifyContent: 'center',
    padding: 24,
  },
  emoji: {
    fontSize: 64,
  },
  title: {
    fontSize: 32,
    fontWeight: 'bold',
    marginTop: 12,
  },
  subtitle: {
    fontSize: 16,
    color: '#555',
    marginTop: 8,
    textAlign: 'center',
  },
});
