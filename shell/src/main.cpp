#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickImageProvider>
#include <QIcon>
#include "appmodel.h"
#include "remotebridge.h"
#include "qrprovider.h"
#include "gamepadreader.h"
#include "mediamodel.h"
#include "systemactions.h"
#include "iconprovider.h"

int main(int argc, char *argv[]) {
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("AsahiTV"));
    app.setApplicationName(QStringLiteral("AsahiTV Shell"));
    app.setApplicationVersion(QStringLiteral("1.0.0"));
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    AppModel appModel;
    MediaModel mediaModel;
    RemoteBridge remoteBridge;
    QrProvider qrProvider;
    GamepadReader gamepad;
    SystemActions systemActions;

    QIcon::setThemeName(QStringLiteral("Adwaita"));
    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("icons"), new IconProvider());
    engine.rootContext()->setContextProperty(QStringLiteral("appModel"), &appModel);
    engine.rootContext()->setContextProperty(QStringLiteral("mediaModel"), &mediaModel);
    engine.rootContext()->setContextProperty(QStringLiteral("remoteBridge"), &remoteBridge);
    engine.rootContext()->setContextProperty(QStringLiteral("qrProvider"), &qrProvider);
    engine.rootContext()->setContextProperty(QStringLiteral("gamepad"), &gamepad);
    engine.rootContext()->setContextProperty(QStringLiteral("systemActions"), &systemActions);

    const QUrl url(QStringLiteral("qrc:/qt/qml/AsahiTV/qml/Main.qml"));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
        [](){ QCoreApplication::exit(-1); }, Qt::QueuedConnection);
    engine.load(url);
    if (engine.rootObjects().isEmpty()) return -1;
    return app.exec();
}
