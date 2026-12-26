#include "qrprovider.h"
#include <QDir>
#include <QImage>
#include <QPainter>
#include <QStandardPaths>
#ifdef HAVE_QRENCODE
extern "C" {
#include <qrencode.h>
}
#endif
QrProvider::QrProvider(QObject *parent) : QObject(parent) {}
bool QrProvider::generate(const QString &text) {
    if (text.isEmpty()) { emit generationFailed(QStringLiteral("QR 텍스트가 비어 있습니다.")); return false; }
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::TempLocation);
    QDir().mkpath(dir);
    const QString path = dir + QStringLiteral("/asahitv-pair-%1.png").arg(++m_counter);
    QImage img;
#ifdef HAVE_QRENCODE
    QRcode *qr = QRcode_encodeString(text.toUtf8().constData(), 0, QR_ECLEVEL_M, QR_MODE_8, 1);
    if (!qr) { emit generationFailed(QStringLiteral("QR 인코딩 실패")); return false; }
    const int scale = 12, margin = 4;
    const int size = (qr->width + margin * 2) * scale;
    img = QImage(size, size, QImage::Format_RGB32);
    img.fill(Qt::white);
    for (int y = 0; y < qr->width; ++y) for (int x = 0; x < qr->width; ++x) {
        if (qr->data[y * qr->width + x] & 1) {
            const int px = (x + margin) * scale, py = (y + margin) * scale;
            for (int dy = 0; dy < scale; ++dy) for (int dx = 0; dx < scale; ++dx) img.setPixelColor(px+dx, py+dy, Qt::black);
        }
    }
    QRcode_free(qr);
#else
    img = QImage(360,360,QImage::Format_RGB32); img.fill(Qt::white);
    QPainter p(&img); p.setPen(Qt::black); p.drawRect(20,20,320,320);
    p.drawText(img.rect(), Qt::AlignCenter, QStringLiteral("QR\n(libqrencode 필요)"));
    p.end();
#endif
    if (!img.save(path, "PNG")) { emit generationFailed(QStringLiteral("QR 이미지 저장 실패")); return false; }
    m_url = QUrl::fromLocalFile(path); emit imageUrlChanged(); return true;
}
