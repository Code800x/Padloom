#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QProcess>

class Controller final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
public:
    Controller() {
        connect(&reader, &QProcess::stateChanged, this, &Controller::changed);
        connect(&reader, &QProcess::errorOccurred, this, [this](auto) {
            result = reader.errorString();
            emit changed();
        });
        connect(&reader, &QProcess::finished, this, [this](int code, QProcess::ExitStatus exit) {
            result = QString::fromUtf8(code == 0 && exit == QProcess::NormalExit
                ? reader.readAllStandardOutput() : reader.readAllStandardError()).trimmed();
            if (result.isEmpty()) result = tr("A consulta foi interrompida.");
            emit changed();
        });
    }
    bool busy() const { return reader.state() != QProcess::NotRunning; }
    QString status() const { return result; }
    Q_INVOKABLE void identify() {
        if (busy()) return;
        result = tr("Consultando o controle…");
        reader.start(QCoreApplication::applicationDirPath() + "/vader4", QStringList{});
    }
signals:
    void changed();
private:
    QProcess reader;
    QString result;
};

int main(int argc, char **argv) {
    QGuiApplication app(argc, argv);
    Controller controller;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("controller", &controller);
    engine.load(QUrl("qrc:/qml/Main.qml"));
    return engine.rootObjects().isEmpty() ? 1 : app.exec();
}
#include "main.moc"
