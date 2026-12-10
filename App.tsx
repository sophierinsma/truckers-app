import { StatusBar } from 'expo-status-bar';
import MapScreen from './src/screens/MapScreen';

// The starting point of the app. For now it shows only the map.
export default function App() {
  return (
    <>
      <MapScreen />
      <StatusBar style="light" />
    </>
  );
}
