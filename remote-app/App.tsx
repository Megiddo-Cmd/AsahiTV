import React, { useState } from 'react';
import { GestureHandlerRootView } from 'react-native-gesture-handler';
import { SafeAreaView, StatusBar, StyleSheet } from 'react-native';
import { PairScreen } from './src/screens/PairScreen';
import { RemoteScreen } from './src/screens/RemoteScreen';
import { colors } from './src/theme';

export default function App() {
  const [device, setDevice] = useState<string | null>(null);

  return (
    <GestureHandlerRootView style={styles.root}>
      <SafeAreaView style={styles.root}>
        <StatusBar barStyle="light-content" backgroundColor={colors.bg} />
        {device ? (
          <RemoteScreen device={device} onDisconnect={() => setDevice(null)} />
        ) : (
          <PairScreen onPaired={setDevice} />
        )}
      </SafeAreaView>
    </GestureHandlerRootView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: colors.bg },
});
