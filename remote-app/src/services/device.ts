import { Platform } from 'react-native';
import AsyncStorage from '@react-native-async-storage/async-storage';

const KEY = 'asahitv.deviceName';

export async function getDeviceName(): Promise<string> {
  const saved = await AsyncStorage.getItem(KEY);
  if (saved) return saved;
  const name = Platform.OS === 'ios' ? 'iPhone' : 'Android 폰';
  return name;
}

export async function setDeviceName(name: string) {
  await AsyncStorage.setItem(KEY, name);
}
