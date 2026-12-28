#include "gui.h"
#include "main.h"

#include <iostream>
#include <QApplication>
#include <QTimer>
#include <QStyleFactory>
#include <QCommandLineParser>
#include <QDir>
#include <QMessageBox>

#include "autoSelectWidgets.h"

int main(int argc, char* argv[]) {
    QApplication app(argc, argv);

    // Command-line arguments.
    // QApplication removes the Qt options (like -style) from argc/argv first.
    // The parser then handles the remaining options and gives help/version text.
    QCoreApplication::setApplicationName("WeeklyGiving");
    QCoreApplication::setApplicationVersion("2.0.2");

    QCommandLineParser parser;
    parser.setApplicationDescription("WeeklyGiving");
    parser.addVersionOption();

    // An example option: run with --debug to turn on a flag.
    QCommandLineOption debugOption(
        QStringList() << "d" << "debug",
        "Show debug messages.");
    parser.addOption(debugOption);

    // An example positional argument: a database path.
    parser.addPositionalArgument("database", "Optional path to a database file.");

    parser.process(app);

    mDebugOption = parser.isSet(debugOption);
    const QStringList files = parser.positionalArguments();
    const QString databasePath = files.isEmpty() ? QString() : files.first();

    if (mDebugOption) {
        logger("========== RUNNING IN DEBUG MODE ==========");
        std::cout << "Debug mode is on" << std::endl;
    }
    if (!databasePath.isEmpty()) {
        std::cout << "Database path: " << databasePath.toStdString() << std::endl;
    }

    // Set the default Fusion style and load the stylesheet
    app.setStyle(QStyleFactory::create("Fusion"));
    QFile file(":/resources/styles.qss");
    if (file.open(QFile::ReadOnly | QFile::Text)) {
        QString style(file.readAll());
        app.setStyleSheet(style);
    } else {
        std::cerr << "Unable to open qss file" << std::endl;
    }
    file.close();

    // Create an instance of MainWindow and show it
    MainWindow mainWindow = MainWindow();
    if (mainWindow.startupFailed) {
        logger("Startup failed. Exiting.");
        return EXIT_FAILURE;
    }
    mainWindow.showMaximized();
    return QApplication::exec();
}

void logger(const QString& message, const bool& showDialog) {
    QFile file;
    if (QSysInfo::kernelType() == "linux") {
        file.setFileName(QDir::homePath() + "/.WeeklyGiving/WeeklyGiving.log");
    } else {
        file.setFileName(QDir::homePath() + "/AppData/Roaming/WeeklyGiving/WeeklyGiving.log");
    }

    if (file.open(QFile::WriteOnly | QFile::Text | QFile::Append)) {
        QString datetimeString = QDateTime::currentDateTime().toString("yyyy-MM-dd.hh.mm.ss");
        file.write(datetimeString.toUtf8() + " - " + message.toUtf8() + "\n");
        file.close();
    } else {
        QMessageBox::critical(
            nullptr,
            "Error Opening Log File",
            "There was an error opening the log file."
        );
    }

    if (showDialog) {
        QMessageBox::information(
            nullptr,
            "WeeklyGiving Log",
            message
        );
    }
}