import React, { useEffect, useRef, useState } from 'react';
import {
  KeyboardAvoidingView, Platform, ScrollView, StyleSheet, Text, TextInput, View,
} from 'react-native';
import { PanGestureHandler, State } from 'react-native-gesture-handler';
import * as Haptics from 'expo-haptics';
import { RemoteButton } from '../components/RemoteButton';
import { remoteSocket } from '../services/remoteSocket';
import { colors } from '../theme';

interface Props {
  device: string;
  onDisconnect: () => void;
}

type Mode = 'remote' | 'touchpad' | 'keyboard';

export function RemoteScreen({ device, onDisconnect }: Props) {
  const [mode, setMode] = useState<Mode>('remote');
  const [text, setText] = useState('');
  const [connected, setConnected] = useState(remoteSocket.connected);
  const last = useRef({ x: 0, y: 0, t: 0 });

  useEffect(() => {
    const timer = setInterval(() => setConnected(remoteSocket.connected), 1500);
    return () => clearInterval(timer);
  }, []);

  const tap = (fn: () => void) => () => {
    Haptics.selectionAsync().catch(() => {});
    fn();
  };

  const onPadMove = (e: any) => {
    const { translationX, translationY } = e.nativeEvent;
    const now = Date.now();
    if (now - last.current.t < 16) return;
    const dx = translationX - last.current.x;
    const dy = translationY - last.current.y;
    last.current = { x: translationX, y: translationY, t: now };
    remoteSocket.pointer(dx / 22, dy / 22);
  };

  const sendText = (t: string) => {
    setText(t);
    remoteSocket.text(t);
  };

  return (
    <KeyboardAvoidingView style={styles.container} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      <ScrollView contentContainerStyle={styles.scroll} keyboardShouldPersistTaps="handled">
        <View style={styles.header}>
          <Text style={styles.device}>{device}</Text>
          <View style={styles.statusRow}>
            <View style={[styles.dot, { backgroundColor: connected ? colors.green : colors.red }]} />
            <Text style={styles.statusText}>{connected ? '연결됨' : '재연결 중…'}</Text>
          </View>
        </View>

        <View style={styles.modeRow}>
          <RemoteButton label="리모컨" onPress={() => setMode('remote')} style={mode === 'remote' ? styles.activeMode : undefined} />
          <RemoteButton label="터치패드" onPress={() => setMode('touchpad')} style={mode === 'touchpad' ? styles.activeMode : undefined} />
          <RemoteButton label="키보드" onPress={() => setMode('keyboard')} style={mode === 'keyboard' ? styles.activeMode : undefined} />
        </View>

        {mode === 'remote' && (
          <View style={styles.pad}>
            <View style={styles.dpadRow}>
              <View style={{ width: 76 }} />
              <RemoteButton label="▲" style={styles.dpadBtn} onPress={tap(() => remoteSocket.key('up'))} />
              <View style={{ width: 76 }} />
            </View>
            <View style={styles.dpadRow}>
              <RemoteButton label="◀" style={styles.dpadBtn} onPress={tap(() => remoteSocket.key('left'))} />
              <RemoteButton label="OK" style={[styles.dpadBtn, styles.okBtn]} onPress={tap(() => remoteSocket.key('enter'))} />
              <RemoteButton label="▶" style={styles.dpadBtn} onPress={tap(() => remoteSocket.key('right'))} />
            </View>
            <View style={styles.dpadRow}>
              <View style={{ width: 76 }} />
              <RemoteButton label="▼" style={styles.dpadBtn} onPress={tap(() => remoteSocket.key('down'))} />
              <View style={{ width: 76 }} />
            </View>

            <View style={styles.grid}>
              <RemoteButton label="뒤로" onPress={tap(() => remoteSocket.key('back'))} />
              <RemoteButton label="홈" onPress={tap(() => remoteSocket.key('home'))} />
              <RemoteButton label="메뉴" onPress={tap(() => remoteSocket.key('menu'))} />
              <RemoteButton label="⏯ 재생/일시정지" onPress={tap(() => remoteSocket.key('playpause'))} />
              <RemoteButton label="볼륨 −" onPress={tap(() => remoteSocket.volume(-1))} />
              <RemoteButton label="볼륨 +" onPress={tap(() => remoteSocket.volume(1))} />
              <RemoteButton label="음소거" onPress={tap(() => remoteSocket.key('mute'))} />
              <RemoteButton label="전원 메뉴" onPress={tap(() => remoteSocket.key('power'))} />
            </View>
          </View>
        )}

        {mode === 'touchpad' && (
          <View style={styles.touchpadWrap}>
            <PanGestureHandler
              onGestureEvent={onPadMove}
              onHandlerStateChange={(e) => {
                if (e.nativeEvent.state === State.ACTIVE) {
                  last.current = { x: e.nativeEvent.translationX, y: e.nativeEvent.translationY, t: Date.now() };
                }
              }}
            >
              <View style={styles.touchpad}>
                <Text style={styles.touchpadHint}>이 영역을 밀어 포인터 이동{'\n'}탭 = 클릭</Text>
              </View>
            </PanGestureHandler>
            <View style={styles.grid}>
              <RemoteButton label="클릭" onPress={tap(() => remoteSocket.click())} />
              <RemoteButton label="스크롤 ↑" onPress={tap(() => remoteSocket.scroll(-3))} />
              <RemoteButton label="스크롤 ↓" onPress={tap(() => remoteSocket.scroll(3))} />
              <RemoteButton label="확인" onPress={tap(() => remoteSocket.key('enter'))} />
            </View>
          </View>
        )}

        {mode === 'keyboard' && (
          <View style={styles.keyboardWrap}>
            <Text style={styles.hint}>입력한 내용이 TV에 실시간으로 전달됩니다. 검색, Wi-Fi 비밀번호 입력 등에 사용하세요.</Text>
            <TextInput
              style={styles.textInput}
              value={text}
              onChangeText={sendText}
              placeholder="TV에 입력할 텍스트"
              placeholderTextColor={colors.textTertiary}
              autoCorrect={false}
              returnKeyType="done"
              onSubmitEditing={() => remoteSocket.key('enter')}
            />
            <View style={styles.grid}>
              <RemoteButton label="지우기" onPress={tap(() => sendText(''))} />
              <RemoteButton label="Enter" onPress={tap(() => remoteSocket.key('enter'))} />
              <RemoteButton label="뒤로(⌫)" onPress={tap(() => { sendText(text.slice(0, -1)); remoteSocket.text('\b'); })} />
            </View>
          </View>
        )}

        <RemoteButton
          label="연결 해제"
          danger
          onPress={() => { remoteSocket.disconnect(); onDisconnect(); }}
        />
      </ScrollView>
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg },
  scroll: { padding: 24, gap: 20 },
  header: { gap: 6 },
  device: { color: colors.text, fontSize: 26, fontWeight: '800' },
  statusRow: { flexDirection: 'row', alignItems: 'center', gap: 8 },
  dot: { width: 10, height: 10, borderRadius: 5 },
  statusText: { color: colors.textSecondary, fontSize: 14 },
  modeRow: { flexDirection: 'row', gap: 10 },
  activeMode: { backgroundColor: colors.accent, borderColor: colors.accent },
  pad: { gap: 14, alignItems: 'center' },
  dpadRow: { flexDirection: 'row', gap: 14 },
  dpadBtn: { width: 76, height: 64 },
  okBtn: { backgroundColor: colors.accent, borderColor: colors.accent },
  grid: { flexDirection: 'row', flexWrap: 'wrap', gap: 12, justifyContent: 'center', marginTop: 8 },
  touchpadWrap: { gap: 16 },
  touchpad: {
    height: 300, borderRadius: 28, backgroundColor: colors.glass,
    borderColor: colors.glassBorder, borderWidth: 1,
    alignItems: 'center', justifyContent: 'center',
  },
  touchpadHint: { color: colors.textSecondary, fontSize: 16, textAlign: 'center' },
  keyboardWrap: { gap: 16 },
  hint: { color: colors.textSecondary, fontSize: 15 },
  textInput: {
    backgroundColor: colors.glass, borderColor: colors.glassBorder, borderWidth: 1,
    borderRadius: 16, color: colors.text, padding: 18, fontSize: 18,
  },
});
