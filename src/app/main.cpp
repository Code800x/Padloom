#include <fontconfig/fontconfig.h>
#include "controller.hpp"
#include "axis_monitor.hpp"

int main(int argc, char **argv) {
    if (qEnvironmentVariableIsSet("PADLOOM_BUNDLED_FONTS")) {
        auto *config=FcConfigCreate();
        auto path=qgetenv("FONTCONFIG_FILE");
        if (!config || !FcConfigParseAndLoad(config,reinterpret_cast<const FcChar8*>(path.constData()),FcTrue)
                || !FcConfigBuildFonts(config) || !FcConfigSetCurrent(config)) {
            qWarning("Falha ao carregar as fontes incluídas no AppImage.");
        }
        if(config) FcConfigDestroy(config);
    }
    QGuiApplication app(argc, argv);
    app.setApplicationName("Padloom");
    app.setDesktopFileName("padloom");
    Controller controller;
    AxisMonitor monitor;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("controller", &controller);
    engine.rootContext()->setContextProperty("axisMonitor", &monitor);
    engine.load(QUrl("qrc:/qml/Main.qml"));
    return engine.rootObjects().isEmpty() ? 1 : app.exec();
}

