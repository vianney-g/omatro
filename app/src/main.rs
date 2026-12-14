//! omatro: a Balatro-like card game, in the colors of the Omarchy theme.

mod bridge;
mod fonts;
mod theme;

use cxx_qt_lib::{QGuiApplication, QQmlApplicationEngine, QString, QUrl};

const USAGE: &str = "Usage: omatro [--version | --help]";

fn main() {
    // Options are read before Qt starts, so that they work without a display.
    if let Some(arg) = std::env::args().nth(1) {
        match arg.as_str() {
            "--version" | "-V" => println!("omatro {}", env!("CARGO_PKG_VERSION")),
            "--help" | "-h" => println!("{USAGE}"),
            _ => {
                eprintln!("omatro: unknown option '{arg}'\n{USAGE}");
                std::process::exit(2);
            }
        }
        return;
    }
    let mut app = QGuiApplication::new();
    // Ties the window to its launcher entry (Wayland app_id, icon):
    // omatro.desktop, or the Flatpak's, named after its id.
    let desktop = std::env::var("FLATPAK_ID").unwrap_or_else(|_| "omatro".to_string());
    QGuiApplication::set_desktop_file_name(&QString::from(desktop.as_str()));
    // Settings (the last deck chosen) need an application identity: they are
    // kept in ~/.config/omatro/omatro.conf.
    if let Some(mut app) = app.as_mut() {
        app.as_mut().set_organization_name(&QString::from("omatro"));
        app.as_mut()
            .set_organization_domain(&QString::from("github.com/vianney-g"));
        app.as_mut().set_application_name(&QString::from("omatro"));
        app.as_mut()
            .set_application_version(&QString::from(env!("CARGO_PKG_VERSION")));
    }
    let mut engine = QQmlApplicationEngine::new();
    // Once the engine is there, as are the resources.
    fonts::use_suits_font();
    if let Some(engine) = engine.as_mut() {
        engine.load(&QUrl::from("qrc:/qt/qml/omatro/qml/Main.qml"));
    }
    if let Some(app) = app.as_mut() {
        app.exec();
    }
}
