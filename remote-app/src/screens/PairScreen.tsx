import React, { useEffect, useRef, useState } from 'react';
import { Alert, StyleSheet, Text, TextInput, View } from 'react-native';
import { CameraView, useCameraPermissions } from 'expo-camera';
import { RemoteButton } from '../components/RemoteButton';
import { getDeviceName } from '../services/device';
import { parsePairingPayload, PairingInfo } from '../services/pairing';
import { remoteSocket } from '../services/remoteSocket';
import { colors } from '../theme';

interface Props {
  onPaired: (device: string) => void;
}

export function PairScreen({ onPaired }: Props) {
  const [permission, requestPermission] = useCameraPermissions();
  const [scanned, setScanned] = useState(false);
  const [status, setStatus] = useState('TV 화면의 QR 코드를 스캔하세요.');
  const [manualCode, setManualCode] = useState('');
  const [deviceName, setDeviceName] = useState('스마트폰');
  const infoRef = useRef<PairingInfo | null>(null);

  useEffect(() => {
    getDeviceName().then(setDeviceName).catch(() => {});
    const off = remoteSocket.onMessage((msg) => {
      if (msg.type === 'pairing_pending') setStatus('TV에서 연결 허용을 기다리는 중…');
      else if (msg.type === 'paired') onPaired(msg.device);
      else if (msg.type === 'pairing_denied') { setStatus('TV에서 거부되었습니다. 다시 시도하세요.'); setScanned(false); }
      else if (msg.type === 'pairing_failed') { setStatus(msg.message); setScanned(false); }
    });
    return off;
  }, [onPaired]);

  const handleScan = (raw: string) => {
    if (scanned) return;
    const info = parsePairingPayload(raw);
    if (!info) {
      Alert.alert('올바르지 않은 QR', 'AsahiTV 페어링 QR이 아닙니다.');
      return;
    }
    setScanned(true);
    infoRef.current = info;
    setStatus(`${info.host}:${info.port}에 연결 중…`);
    remoteSocket.connect(info.wsUrl);
    // small delay so the socket opens before sending the pair request
    setTimeout(() => {
      remoteSocket.pair(info.code, info.nonce, deviceName);
      setStatus('TV 화면에서 연결을 허용하세요…');
    }, 600);
  };

  const handleManual = () => {
    const code = manualCode.trim();
    if (!code) return;
    // Manual entry needs host/port too — prompt via status (full flow uses QR normally)
    Alert.alert(
      '수동 연결',
      'IP와 포트를 입력해야 합니다. QR 스캔을 권장합니다.',
    );
  };

  if (!permission) return <View style={styles.center}><Text style={styles.text}>카메라 권한 확인 중…</Text></View>;

  if (!permission.granted) {
    return (
      <View style={styles.center}>
        <Text style={styles.text}>QR 스캔을 위해 카메라 권한이 필요합니다.</Text>
        <RemoteButton label="권한 허용" onPress={() => requestPermission()} />
      </View>
    );
  }

  return (
    <View style={styles.container}>
      <Text style={styles.title}>AsahiTV 연결</Text>
      <Text style={styles.status}>{status}</Text>
      <View style={styles.scannerWrap}>
        <CameraView
          style={styles.scanner}
          facing="back"
          barcodeScannerSettings={{ barcodeTypes: ['qr'] }}
          onBarcodeScanned={scanned ? undefined : (e) => handleScan(e.data)}
        />
        <View style={styles.frame} pointerEvents="none" />
      </View>
      <Text style={styles.hint}>TV와 같은 Wi-Fi에 연결돼 있는지 확인하세요.</Text>
      <TextInput
        style={styles.input}
        placeholder="기기 이름 (TV에 표시됨)"
        placeholderTextColor={colors.textTertiary}
        value={deviceName}
        onChangeText={setDeviceName}
      />
      <View style={styles.row}>
        <TextInput
          style={[styles.input, { flex: 1 }]}
          placeholder="6자리 코드 직접 입력"
          placeholderTextColor={colors.textTertiary}
          keyboardType="number-pad"
          value={manualCode}
          onChangeText={setManualCode}
        />
        <RemoteButton label="코드로 연결" onPress={handleManual} />
      </View>
      {scanned && (
        <RemoteButton label="다시 스캔" onPress={() => { setScanned(false); setStatus('TV 화면의 QR 코드를 스캔하세요.'); }} />
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: colors.bg, padding: 24, gap: 16 },
  center: { flex: 1, backgroundColor: colors.bg, alignItems: 'center', justifyContent: 'center', gap: 16, padding: 24 },
  title: { color: colors.text, fontSize: 28, fontWeight: '800' },
  status: { color: colors.textSecondary, fontSize: 16 },
  text: { color: colors.text, fontSize: 16, textAlign: 'center' },
  scannerWrap: { height: 320, borderRadius: 24, overflow: 'hidden', borderColor: colors.glassBorder, borderWidth: 1 },
  scanner: { flex: 1 },
  frame: { position: 'absolute', top: '18%', left: '18%', right: '18%', bottom: '18%', borderColor: '#fff', borderWidth: 2, borderRadius: 16 },
  hint: { color: colors.textTertiary, fontSize: 14 },
  input: {
    backgroundColor: colors.glass, borderColor: colors.glassBorder, borderWidth: 1,
    borderRadius: 14, color: colors.text, padding: 14, fontSize: 16,
  },
  row: { flexDirection: 'row', gap: 12, alignItems: 'center' },
});
