#include "systemactions.h"
#include <QDesktopServices>
#include <QFileInfo>
#include <QStandardPaths>
#include <QHostInfo>
#include <QNetworkAddressEntry>
#include <QNetworkInterface>
#include <QProcess>
#include <QSysInfo>
#include <QtGlobal>
#include <QUrl>
#include <QDir>
#include <QFile>
#include <QRegularExpression>
#include <unistd.h>
#include <security/pam_appl.h>
#include <cstring>
SystemActions::SystemActions(QObject *parent) : QObject(parent) {}
static void runDetached(const QString &prog, const QStringList &args, SystemActions *self) {
    if (!QProcess::startDetached(prog, args)) emit self->actionFailed(QStringLiteral("실행 실패: %1").arg(prog));
}
void SystemActions::powerOff() { runDetached(QStringLiteral("systemctl"), {QStringLiteral("poweroff")}, this); }
void SystemActions::reboot() { runDetached(QStringLiteral("systemctl"), {QStringLiteral("reboot")}, this); }
void SystemActions::suspend() { runDetached(QStringLiteral("systemctl"), {QStringLiteral("suspend")}, this); }
void SystemActions::logout() {
    if (QProcess::startDetached(QStringLiteral("gnome-session-quit"), {QStringLiteral("--logout"), QStringLiteral("--no-prompt")}))
        return;
    const QString sessionId = qEnvironmentVariable("XDG_SESSION_ID");
    if (!sessionId.isEmpty() && QProcess::startDetached(QStringLiteral("loginctl"), {QStringLiteral("terminate-session"), sessionId}))
        return;
    const QString user = userName();
    if (!user.isEmpty() && QProcess::startDetached(QStringLiteral("loginctl"), {QStringLiteral("terminate-user"), user}))
        return;
    emit actionFailed(QStringLiteral("로그아웃을 시작할 수 없습니다."));
}
void SystemActions::openUrl(const QString &url) { QDesktopServices::openUrl(QUrl(url)); }
void SystemActions::runCommand(const QString &program, const QStringList &args) { runDetached(program, args, this); }
QString SystemActions::userName() const { return qEnvironmentVariable("USER"); }
QString SystemActions::hostName() const { return QSysInfo::machineHostName(); }
QString SystemActions::systemInfo() const {
    return QStringLiteral("%1 %2 (%3) · 커널 %4").arg(QSysInfo::productType(), QSysInfo::productVersion(), QSysInfo::currentCpuArchitecture(), QSysInfo::kernelVersion());
}
QString SystemActions::networkAddress() const {
    for (const QNetworkInterface &iface : QNetworkInterface::allInterfaces()) {
        if (!(iface.flags() & QNetworkInterface::IsUp) || (iface.flags() & QNetworkInterface::IsLoopBack)) continue;
        for (const QNetworkAddressEntry &e : iface.addressEntries())
            if (!e.ip().isNull() && e.ip().protocol() == QAbstractSocket::IPv4Protocol) return e.ip().toString();
    }
    return QStringLiteral("연결 없음");
}

namespace {
struct PamConvState { const char *password; };
int pamConv(int num_msg, const struct pam_message **msg, struct pam_response **resp, void *appdata_ptr) {
    auto *state = static_cast<PamConvState*>(appdata_ptr);
    if (num_msg <= 0) return PAM_CONV_ERR;
    *resp = static_cast<struct pam_response*>(calloc(num_msg, sizeof(struct pam_response)));
    if (!*resp) return PAM_CONV_ERR;
    for (int i = 0; i < num_msg; ++i) {
        if (msg[i]->msg_style == PAM_PROMPT_ECHO_OFF) {
            (*resp)[i].resp = strdup(state->password ? state->password : "");
            (*resp)[i].resp_retcode = 0;
        } else {
            (*resp)[i].resp = strdup("");
            (*resp)[i].resp_retcode = 0;
        }
    }
    return PAM_SUCCESS;
}
} // namespace

bool SystemActions::authenticateCurrentUser(const QString &password) {
    if (password.isEmpty()) return false;
    const QString user = userName();
    if (user.isEmpty()) return false;
    PamConvState state{password.toUtf8().constData()};
    struct pam_conv conv{pamConv, &state};
    pam_handle_t *handle = nullptr;
    if (pam_start("asahitv-shell", user.toUtf8().constData(), &conv, &handle) != PAM_SUCCESS) return false;
    const int rc = pam_authenticate(handle, 0);
    const int rc2 = (rc == PAM_SUCCESS) ? pam_acct_mgmt(handle, 0) : rc;
    pam_end(handle, rc2);
    return rc2 == PAM_SUCCESS;
}

void SystemActions::launchSteamClient()
{
    // Prefer an installed Steam client (native, Flatpak or snap), otherwise
    // open the Steam store in the default browser.
    const QStringList candidates = {
        QStringLiteral("steam"),
        QStringLiteral("/usr/bin/steam"),
        QStringLiteral("/var/lib/flatpak/exports/bin/com.valvesoftware.Steam"),
        QStringLiteral("/snap/bin/steam"),
    };
    for (const QString &cand : candidates) {
        const QString exe = cand.contains('/') ? cand : QStandardPaths::findExecutable(cand);
        if (!exe.isEmpty() && QFileInfo::exists(exe)) {
            if (QProcess::startDetached(exe, {QStringLiteral("steam://open/games")})) return;
            if (QProcess::startDetached(exe, {})) return;
        }
    }
    QDesktopServices::openUrl(QUrl(QStringLiteral("https://store.steampowered.com/")));
}

// --- Control Center helpers -------------------------------------------------
namespace {
// Run a short command and capture trimmed stdout. Returns empty on failure.
QString runCapture(const QString &prog, const QStringList &args, int timeoutMs = 3000)
{
    QProcess p;
    p.setProgram(QStandardPaths::findExecutable(prog));
    if (p.program().isEmpty()) return {};
    p.setArguments(args);
    p.start();
    if (!p.waitForStarted(timeoutMs)) return {};
    if (!p.waitForFinished(timeoutMs)) { p.kill(); return {}; }
    return QString::fromUtf8(p.readAllStandardOutput()).trimmed();
}
bool runOk(const QString &prog, const QStringList &args)
{
    return !runCapture(prog, args).isNull() || QProcess::execute(QStandardPaths::findExecutable(prog), args) == 0;
}
QString brightnessPath()
{
    // First writable backlight device, e.g. /sys/class/backlight/intel_backlight
    const QString base = QStringLiteral("/sys/class/backlight");
    QDir d(base);
    for (const QString &name : d.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        const QString p = base + '/' + name + QStringLiteral("/brightness");
        if (QFileInfo(p).isWritable()) return p;
    }
    return {};
}
} // namespace

int SystemActions::volumePercent() const
{
    // pactl get-sink-volume @DEFAULT_SINK@ -> "Volume: front-left: 32768 /  50% ..."
    const QString out = runCapture(QStringLiteral("pactl"), {QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@")});
    const QRegularExpression re(QStringLiteral("(\\d+)\\s*%"));
    const auto m = re.match(out);
    return m.hasMatch() ? m.captured(1).toInt() : -1;
}

void SystemActions::setVolumePercent(int percent)
{
    const int v = qBound(0, percent, 100);
    runDetached(QStringLiteral("pactl"), {QStringLiteral("set-sink-volume"), QStringLiteral("@DEFAULT_SINK@"), QString::number(v) + '%'}, this);
}

bool SystemActions::sinkMuted() const
{
    const QString out = runCapture(QStringLiteral("pactl"), {QStringLiteral("get-sink-mute"), QStringLiteral("@DEFAULT_SINK@")});
    return out.contains(QStringLiteral("yes"), Qt::CaseInsensitive);
}

void SystemActions::setSinkMuted(bool muted)
{
    runDetached(QStringLiteral("pactl"), {QStringLiteral("set-sink-mute"), QStringLiteral("@DEFAULT_SINK@"), muted ? QStringLiteral("1") : QStringLiteral("0")}, this);
}

bool SystemActions::wifiEnabled() const
{
    const QString out = runCapture(QStringLiteral("nmcli"), {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("WIFI"), QStringLiteral("general")});
    if (out == QStringLiteral("enabled")) return true;
    if (out == QStringLiteral("disabled")) return false;
    // Fallback: any wireless interface up?
    for (const QNetworkInterface &iface : QNetworkInterface::allInterfaces())
        if (iface.type() == QNetworkInterface::Wifi) return iface.flags() & QNetworkInterface::IsUp;
    return false;
}

void SystemActions::setWifiEnabled(bool enabled)
{
    runDetached(QStringLiteral("nmcli"), {QStringLiteral("radio"), QStringLiteral("wifi"), enabled ? QStringLiteral("on") : QStringLiteral("off")}, this);
}

bool SystemActions::bluetoothEnabled() const
{
    const QString out = runCapture(QStringLiteral("bluetoothctl"), {QStringLiteral("show")});
    return out.contains(QStringLiteral("Powered: yes"), Qt::CaseInsensitive);
}

void SystemActions::setBluetoothEnabled(bool enabled)
{
    runDetached(QStringLiteral("bluetoothctl"), {QStringLiteral("power"), enabled ? QStringLiteral("on") : QStringLiteral("off")}, this);
}

int SystemActions::brightnessPercent() const
{
    const QString p = brightnessPath();
    if (p.isEmpty()) return -1;
    QFile f(p);
    if (!f.open(QIODevice::ReadOnly)) return -1;
    const int cur = QString::fromUtf8(f.readAll()).trimmed().toInt();
    f.close();
    QFile mf(p.left(p.lastIndexOf('/')) + QStringLiteral("/max_brightness"));
    if (!mf.open(QIODevice::ReadOnly)) return -1;
    const int max = QString::fromUtf8(mf.readAll()).trimmed().toInt();
    return max > 0 ? qRound(100.0 * cur / max) : -1;
}

void SystemActions::setBrightnessPercent(int percent)
{
    const QString p = brightnessPath();
    if (p.isEmpty()) { emit actionFailed(QStringLiteral("밝기를 조절할 수 있는 장치가 없습니다.")); return; }
    QFile mf(p.left(p.lastIndexOf('/')) + QStringLiteral("/max_brightness"));
    if (!mf.open(QIODevice::ReadOnly)) return;
    const int max = QString::fromUtf8(mf.readAll()).trimmed().toInt();
    mf.close();
    const int v = qBound(0, qRound(max * qBound(0, percent, 100) / 100.0), max);
    QFile f(p);
    if (!f.open(QIODevice::WriteOnly)) { emit actionFailed(QStringLiteral("밝기 설정 권한이 없습니다 (백라이트 쓰기 권한 필요).")); return; }
    f.write(QByteArray::number(v));
}
