import React from 'react';
import { Pressable, StyleSheet, Text, ViewStyle } from 'react-native';
import * as Haptics from 'expo-haptics';
import { colors } from '../theme';

interface Props {
  label: string;
  onPress: () => void;
  style?: ViewStyle;
  haptic?: boolean;
  danger?: boolean;
}

export function RemoteButton({ label, onPress, style, haptic = true, danger }: Props) {
  return (
    <Pressable
      style={({ pressed }) => [styles.btn, danger && styles.danger, pressed && styles.pressed, style]}
      onPress={() => {
        if (haptic) Haptics.selectionAsync().catch(() => {});
        onPress();
      }}
    >
      <Text style={[styles.label, danger && { color: '#fff' }]}>{label}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  btn: {
    backgroundColor: colors.glass,
    borderColor: colors.glassBorder,
    borderWidth: 1,
    borderRadius: 18,
    paddingVertical: 16,
    paddingHorizontal: 18,
    alignItems: 'center',
    justifyContent: 'center',
  },
  danger: { backgroundColor: colors.red, borderColor: colors.red },
  pressed: { opacity: 0.7, transform: [{ scale: 0.96 }] },
  label: { color: colors.text, fontSize: 17, fontWeight: '600' },
});
