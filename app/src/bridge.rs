//! The bridge between Rust and QML: the game engine and the Omarchy theme.

#[cxx_qt::bridge]
pub mod qobject {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("cxx-qt-lib/qcolor.h");
        type QColor = cxx_qt_lib::QColor;
    }

    extern "RustQt" {
        /// The engine, behind the same JSON protocol as the `omatro-engine`
        /// binary: one command in, one response out.
        #[qobject]
        #[qml_element]
        type Engine = super::EngineRust;

        #[qinvokable]
        fn handle(self: Pin<&mut Engine>, line: &QString) -> QString;

        /// Debug only: the steps of `OMATRO_SCRIPT`, which the interface plays
        /// to take screenshots without a keyboard (see CLAUDE.md).
        #[qinvokable]
        fn script(self: &Engine) -> QString;
    }

    extern "RustQt" {
        /// The active Omarchy theme, reloaded when it changes, or the
        /// built-in theme the settings force.
        #[qobject]
        #[qml_element]
        #[qml_singleton]
        #[qproperty(QColor, background)]
        #[qproperty(QColor, foreground)]
        #[qproperty(QColor, accent)]
        #[qproperty(QColor, urgent)]
        #[qproperty(QColor, muted)]
        #[qproperty(QColor, warm)]
        #[qproperty(QColor, green)]
        #[qproperty(QColor, cyan)]
        #[qproperty(QColor, magenta)]
        #[qproperty(QColor, orange)]
        #[qproperty(QColor, hearts)]
        #[qproperty(QColor, diamonds)]
        #[qproperty(QColor, clubs)]
        #[qproperty(QColor, spades)]
        #[qproperty(i32, font_base_size, cxx_name = "fontBaseSize")]
        #[qproperty(i32, corner_radius, cxx_name = "cornerRadius")]
        #[qproperty(QString, wallpaper)]
        type OmarchyTheme = super::ThemeRust;

        /// Reloads the theme if its files have changed.
        #[qinvokable]
        fn refresh(self: Pin<&mut OmarchyTheme>);

        /// Forces a built-in theme by id ("": the system's again).
        #[qinvokable]
        #[cxx_name = "useTheme"]
        fn use_theme(self: Pin<&mut OmarchyTheme>, id: &QString);

        /// The built-in themes, as JSON: `[{"id", "name", "colorblind"}]`.
        #[qinvokable]
        fn themes(self: &OmarchyTheme) -> QString;
    }

    impl cxx_qt::Initialize for OmarchyTheme {}
}

use crate::theme::{self, Theme};
use core::pin::Pin;
use cxx_qt::CxxQtType;
use cxx_qt_lib::{QColor, QString};
use omatro_engine::profile::default_profile_path;
use omatro_engine::protocol::{Session, default_save_path};
use std::path::PathBuf;
use std::time::SystemTime;

pub struct EngineRust {
    session: Session,
}

impl Default for EngineRust {
    fn default() -> Self {
        EngineRust {
            // The game in progress and the profile are kept between runs.
            session: {
                let session = match default_save_path() {
                    Some(path) => Session::from_env().with_save(path),
                    None => Session::from_env(),
                };
                match default_profile_path() {
                    Some(path) => session.with_profile(path),
                    None => session.with_new_profile(),
                }
            },
        }
    }
}

impl qobject::Engine {
    pub fn handle(self: Pin<&mut Self>, line: &QString) -> QString {
        // Translated into the language the interface set.
        let reply = self.rust_mut().session.handle_json(&line.to_string());
        QString::from(&reply)
    }

    pub fn script(&self) -> QString {
        let debug = std::env::var("OMATRO_DEBUG").is_ok_and(|v| v == "1");
        let script = std::env::var("OMATRO_SCRIPT").unwrap_or_default();
        QString::from(if debug { script.as_str() } else { "" })
    }
}

pub struct ThemeRust {
    background: QColor,
    foreground: QColor,
    accent: QColor,
    urgent: QColor,
    muted: QColor,
    warm: QColor,
    green: QColor,
    cyan: QColor,
    magenta: QColor,
    orange: QColor,
    hearts: QColor,
    diamonds: QColor,
    clubs: QColor,
    spades: QColor,
    font_base_size: i32,
    corner_radius: i32,
    wallpaper: QString,
    fingerprint: Vec<(PathBuf, Option<SystemTime>)>,
    /// The built-in theme forced by the settings ("": the system's).
    forced: String,
}

impl Default for ThemeRust {
    fn default() -> Self {
        ThemeRust {
            background: QColor::default(),
            foreground: QColor::default(),
            accent: QColor::default(),
            urgent: QColor::default(),
            muted: QColor::default(),
            warm: QColor::default(),
            green: QColor::default(),
            cyan: QColor::default(),
            magenta: QColor::default(),
            orange: QColor::default(),
            hearts: QColor::default(),
            diamonds: QColor::default(),
            clubs: QColor::default(),
            spades: QColor::default(),
            font_base_size: 12,
            corner_radius: 0,
            wallpaper: QString::default(),
            fingerprint: Vec::new(),
            forced: String::new(),
        }
    }
}

fn color(hex: &str) -> QColor {
    QColor::try_from(&QString::from(hex)).unwrap_or_default()
}

impl cxx_qt::Initialize for qobject::OmarchyTheme {
    fn initialize(self: Pin<&mut Self>) {
        self.refresh();
    }
}

impl qobject::OmarchyTheme {
    pub fn refresh(mut self: Pin<&mut Self>) {
        let fingerprint = theme::fingerprint();
        if fingerprint == self.fingerprint {
            return;
        }
        self.as_mut().rust_mut().fingerprint = fingerprint;
        let Theme {
            palette,
            font_base_size,
            corner_radius,
            wallpaper,
        } = Theme::load(&self.forced);
        self.as_mut().set_background(color(&palette.background));
        self.as_mut().set_foreground(color(&palette.foreground));
        self.as_mut().set_accent(color(&palette.accent));
        self.as_mut().set_urgent(color(&palette.urgent));
        self.as_mut().set_muted(color(&palette.muted));
        self.as_mut().set_warm(color(&palette.warm));
        self.as_mut().set_green(color(&palette.green));
        self.as_mut().set_cyan(color(&palette.cyan));
        self.as_mut().set_magenta(color(&palette.magenta));
        self.as_mut().set_orange(color(&palette.orange));
        self.as_mut().set_hearts(color(&palette.hearts));
        self.as_mut().set_diamonds(color(&palette.diamonds));
        self.as_mut().set_clubs(color(&palette.clubs));
        self.as_mut().set_spades(color(&palette.spades));
        self.as_mut().set_font_base_size(font_base_size);
        self.as_mut().set_corner_radius(corner_radius);
        self.as_mut().set_wallpaper(QString::from(&wallpaper));
    }

    pub fn use_theme(mut self: Pin<&mut Self>, id: &QString) {
        let id = String::from(id);
        if id == self.forced {
            return;
        }
        let mut rust = self.as_mut().rust_mut();
        rust.forced = id;
        // Reloads even though no file changed.
        rust.fingerprint.clear();
        self.refresh();
    }

    pub fn themes(&self) -> QString {
        let themes: Vec<_> = theme::BUILT_IN
            .iter()
            .map(|t| serde_json::json!({ "id": t.id, "name": t.name, "colorblind": t.colorblind }))
            .collect();
        QString::from(&serde_json::Value::from(themes).to_string())
    }
}
