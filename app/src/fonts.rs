//! The suits' font: see `fonts/suits.py` and `src/fonts.h`.

#[cxx_qt::bridge]
pub mod ffi {
    unsafe extern "C++" {
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;
        include!("omatro/src/fonts.h");
        fn use_suits_font(file: &QString, fallback: &QString) -> bool;
    }
}

use cxx_qt_lib::QString;

/// Makes the family `Omatro Suits` (Style.font.family) the theme's font with
/// our suits. "monospace" is the fontconfig alias set by `omarchy font set`.
pub fn use_suits_font() {
    let file = QString::from(":/qt/qml/omatro/fonts/OmatroSuits.otf");
    if !ffi::use_suits_font(&file, &QString::from("monospace")) {
        eprintln!("omatro: couldn't load the suits' font");
    }
}
