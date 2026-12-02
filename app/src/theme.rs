//! Reading the active Omarchy theme: palette from `colors.toml` and font size
//! from `shell.toml`, as the shell does. Elsewhere than on Omarchy, its
//! defaults: Tokyo Night, font size 12, square corners. The settings can also
//! force one of the themes the game comes with (`BUILT_IN`, in `app/themes/`).

use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::SystemTime;

#[derive(Debug, Clone, PartialEq)]
pub struct Palette {
    pub background: String,
    pub foreground: String,
    pub accent: String,
    /// The theme's red (`red`, else `color1`).
    pub urgent: String,
    pub muted: String,
    /// The theme's yellow (`yellow`, else `color3`), for fire and sparks.
    pub warm: String,
    /// More hues of the theme (`green`, `cyan`, `magenta`, else `color2`,
    /// `color6`, `color5`; `orange`, else the yellow), one per card enhancement.
    pub green: String,
    pub cyan: String,
    pub magenta: String,
    pub orange: String,
    /// The suits' colours: the red for hearts and diamonds, the text colour
    /// for clubs and spades, unless the theme gives each its own (`hearts`,
    /// `diamonds`, `clubs`, `spades`: Okabe Night).
    pub hearts: String,
    pub diamonds: String,
    pub clubs: String,
    pub spades: String,
}

impl Default for Palette {
    /// Fallback colors of the Omarchy shell.
    fn default() -> Self {
        Palette {
            background: "#101315".into(),
            foreground: "#cacccc".into(),
            accent: "#cacccc".into(),
            urgent: "#a55555".into(),
            muted: "#707880".into(),
            warm: "#c8a050".into(),
            green: "#7a9a60".into(),
            cyan: "#5a9aa0".into(),
            magenta: "#9a6a9a".into(),
            orange: "#c87a40".into(),
            hearts: "#a55555".into(),
            diamonds: "#a55555".into(),
            clubs: "#cacccc".into(),
            spades: "#cacccc".into(),
        }
    }
}

/// A theme the game comes with, which the settings can force in place of
/// the system's.
pub struct BuiltIn {
    /// Its id in the settings.
    pub id: &'static str,
    pub name: &'static str,
    /// Made for colorblind players (the settings say so).
    pub colorblind: bool,
    /// Its `colors.toml`.
    pub colors: &'static str,
}

/// Six of Omarchy's themes (their `colors.toml`, as Omarchy has them), and
/// Okabe Night, the game's own, for colorblind players.
pub const BUILT_IN: [BuiltIn; 7] = [
    BuiltIn {
        id: "tokyo-night",
        name: "Tokyo Night",
        colorblind: false,
        colors: include_str!("../themes/tokyo-night.toml"),
    },
    BuiltIn {
        id: "catppuccin",
        name: "Catppuccin",
        colorblind: false,
        colors: include_str!("../themes/catppuccin.toml"),
    },
    BuiltIn {
        id: "gruvbox",
        name: "Gruvbox",
        colorblind: false,
        colors: include_str!("../themes/gruvbox.toml"),
    },
    BuiltIn {
        id: "nord",
        name: "Nord",
        colorblind: false,
        colors: include_str!("../themes/nord.toml"),
    },
    BuiltIn {
        id: "rose-pine",
        name: "Rosé Pine",
        colorblind: false,
        colors: include_str!("../themes/rose-pine.toml"),
    },
    BuiltIn {
        id: "catppuccin-latte",
        name: "Catppuccin Latte",
        colorblind: false,
        colors: include_str!("../themes/catppuccin-latte.toml"),
    },
    BuiltIn {
        id: "okabe-night",
        name: "Okabe Night",
        colorblind: true,
        colors: include_str!("../themes/okabe-night.toml"),
    },
];

/// Tokyo Night, the theme a new Omarchy install starts with: used when there
/// is no Omarchy theme at all (another system), so that the game still looks
/// like Omarchy there.
const DEFAULT_THEME: &str = BUILT_IN[0].colors;

/// `key = "#rrggbb"` pairs of a TOML color file.
fn colors(text: &str) -> impl Iterator<Item = (&str, &str)> {
    text.lines().filter_map(|line| {
        let (key, value) = line.split_once('=')?;
        let value = value.trim().trim_matches(['"', '\'']);
        let hex = value.get(..7).filter(|v| v.starts_with('#'))?;
        hex[1..]
            .chars()
            .all(|c| c.is_ascii_hexdigit())
            .then_some((key.trim(), hex))
    })
}

impl Palette {
    /// Same logic as the shell: `accent` else `color4`, `muted` else `color8`, etc.
    pub fn parse(text: &str) -> Palette {
        let mut p = Palette::default();
        let (mut accent, mut muted, mut fg, mut bg) = (None, None, None, None);
        let (mut c0, mut c4, mut c7, mut c8) = (None, None, None, None);
        let (mut orange, mut yellow) = (None, None);
        let mut suits: [Option<String>; 4] = Default::default();
        for (key, value) in colors(text) {
            let hex = Some(value.to_string());
            match key {
                "foreground" => fg = hex,
                "background" => bg = hex,
                "accent" => accent = hex,
                "muted" => muted = hex,
                "color0" => c0 = hex,
                "color4" => c4 = hex,
                "color7" => c7 = hex,
                "color8" => c8 = hex,
                "red" | "color1" => p.urgent = value.to_string(),
                "yellow" | "color3" => {
                    p.warm = value.to_string();
                    yellow = hex;
                }
                "green" | "color2" => p.green = value.to_string(),
                "cyan" | "color6" => p.cyan = value.to_string(),
                "magenta" | "color5" => p.magenta = value.to_string(),
                "orange" => orange = hex,
                "hearts" => suits[0] = hex,
                "diamonds" => suits[1] = hex,
                "clubs" => suits[2] = hex,
                "spades" => suits[3] = hex,
                _ => {}
            }
        }
        if let Some(v) = bg.or(c0) {
            p.background = v;
        }
        if let Some(v) = fg.or(c7) {
            p.foreground = v;
        }
        if let Some(v) = accent.or(c4) {
            p.accent = v;
        }
        p.muted = muted.or(c8).unwrap_or_else(|| p.foreground.clone());
        if let Some(v) = orange.or(yellow) {
            p.orange = v;
        }
        let [hearts, diamonds, clubs, spades] = suits;
        p.hearts = hearts.unwrap_or_else(|| p.urgent.clone());
        p.diamonds = diamonds.unwrap_or_else(|| p.urgent.clone());
        p.clubs = clubs.unwrap_or_else(|| p.foreground.clone());
        p.spades = spades.unwrap_or_else(|| p.foreground.clone());
        p
    }

    /// The palette of a theme's `colors.toml`; without one (not on
    /// Omarchy), Omarchy's default theme.
    pub fn of_theme(colors_toml: Option<&str>) -> Palette {
        Palette::parse(colors_toml.unwrap_or(DEFAULT_THEME))
    }
}

/// `base-size` of the `[font]` section of a `shell.toml`.
pub fn font_base_size(text: &str) -> Option<i32> {
    let mut in_font = false;
    for line in text.lines().map(str::trim) {
        if line.starts_with('[') {
            in_font = line.starts_with("[font]");
        } else if in_font
            && let Some((key, value)) = line.split_once('=')
            && key.trim() == "base-size"
        {
            let value = value.split('#').next()?.trim().trim_matches('"');
            return value
                .parse::<f64>()
                .ok()
                .map(|v| v.round() as i32)
                .filter(|&v| v > 0);
        }
    }
    None
}

fn home() -> PathBuf {
    PathBuf::from(std::env::var_os("HOME").unwrap_or_default())
}

pub fn theme_dir() -> PathBuf {
    home().join(".local/state/omarchy/current/theme")
}

/// The link to the current wallpaper (the theme's, or one of the user's).
pub fn wallpaper_link() -> PathBuf {
    home().join(".local/state/omarchy/current/background")
}

/// The wallpaper as a file URL for QML, "" without one. The URL names the
/// file the link points to and its modification time, so that a new
/// wallpaper is loaded rather than taken from the image cache.
pub fn wallpaper_url(link: &Path) -> String {
    let Ok(file) = link.canonicalize() else {
        return String::new();
    };
    let modified = std::fs::metadata(&file)
        .and_then(|m| m.modified())
        .ok()
        .and_then(|t| t.duration_since(SystemTime::UNIX_EPOCH).ok())
        .map_or(0, |d| d.as_secs());
    format!("file://{}?{modified}", file.display())
}

fn read(path: &Path) -> String {
    std::fs::read_to_string(path).unwrap_or_default()
}

/// What the interface takes from the theme.
#[derive(Debug, Clone, PartialEq)]
pub struct Theme {
    pub palette: Palette,
    pub font_base_size: i32,
    pub corner_radius: i32,
    /// File URL of the wallpaper, "" without one.
    pub wallpaper: String,
}

impl Theme {
    /// The system's theme, or the built-in one the settings force (by id;
    /// "" or an unknown id: the system's). A forced theme shows no wallpaper,
    /// which goes with the system's colours.
    pub fn load(forced: &str) -> Theme {
        let built_in = BUILT_IN.iter().find(|t| t.id == forced);
        let dir = theme_dir();
        // The machine setting wins over the theme's, as in the shell.
        let user_shell = read(&home().join(".config/omarchy/shell.toml"));
        let theme_shell = read(&dir.join("shell.toml"));
        Theme {
            palette: match built_in {
                Some(theme) => Palette::parse(theme.colors),
                None => Palette::of_theme(
                    std::fs::read_to_string(dir.join("colors.toml"))
                        .ok()
                        .as_deref(),
                ),
            },
            font_base_size: font_base_size(&user_shell)
                .or_else(|| font_base_size(&theme_shell))
                .unwrap_or(12),
            corner_radius: hyprland_rounding().unwrap_or(0),
            wallpaper: match built_in {
                Some(_) => String::new(),
                None => wallpaper_url(&wallpaper_link()),
            },
        }
    }
}

/// Hyprland window rounding (`decoration:rounding`), which the shell uses too.
fn hyprland_rounding() -> Option<i32> {
    let out = Command::new("hyprctl")
        .args(["getoption", "decoration:rounding", "-j"])
        .output()
        .ok()?;
    let text = String::from_utf8(out.stdout).ok()?;
    let start = text.find("\"int\"")? + 5;
    let digits: String = text[start..]
        .chars()
        .skip_while(|c| !c.is_ascii_digit())
        .take_while(|c| c.is_ascii_digit())
        .collect();
    digits.parse().ok()
}

/// Fingerprint of the theme files: changes when the theme is switched (the
/// current directory is replaced) or a file is modified.
pub fn fingerprint() -> Vec<(PathBuf, Option<SystemTime>)> {
    let dir = theme_dir();
    let files = [
        dir.join("colors.toml"),
        dir.join("shell.toml"),
        home().join(".config/omarchy/shell.toml"),
        wallpaper_link(),
    ];
    files
        .into_iter()
        .map(|f| {
            let modified = std::fs::metadata(&f).and_then(|m| m.modified()).ok();
            (f.canonicalize().unwrap_or(f), modified)
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_named_colors() {
        let p = Palette::parse(
            "mode = \"dark\"\naccent = \"#e8952e\"\nbackground = \"#2b1810\"\nforeground = \"#f4e4c8\"\nred = \"#d1512f\"\nmuted = \"#8a6f52\"\n",
        );
        assert_eq!(
            p,
            Palette {
                background: "#2b1810".into(),
                foreground: "#f4e4c8".into(),
                accent: "#e8952e".into(),
                urgent: "#d1512f".into(),
                muted: "#8a6f52".into(),
                warm: Palette::default().warm,
                hearts: "#d1512f".into(),
                diamonds: "#d1512f".into(),
                clubs: "#f4e4c8".into(),
                spades: "#f4e4c8".into(),
                ..Palette::default()
            }
        );
    }

    #[test]
    fn the_wallpaper_url_follows_the_link() {
        let dir = std::env::temp_dir().join(format!("omatro-wallpaper-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let link = dir.join("background");
        assert_eq!(wallpaper_url(&link), "");
        let image = dir.join("BG1.png");
        std::fs::write(&image, b"png").unwrap();
        std::os::unix::fs::symlink(&image, &link).unwrap();
        let url = wallpaper_url(&link);
        let file = image.canonicalize().unwrap();
        assert!(
            url.starts_with(&format!("file://{}?", file.display())),
            "{url}"
        );
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn parses_the_enhancement_hues() {
        let p = Palette::parse(
            "green = \"#00ff00\"\ncolor6 = \"#00ffff\"\nmagenta = \"#ff00ff\"\nyellow = \"#ffff00\"\n",
        );
        assert_eq!(
            [p.green, p.cyan, p.magenta, p.orange],
            ["#00ff00", "#00ffff", "#ff00ff", "#ffff00"]
        );
        let p = Palette::parse("orange = \"#ff8800\"\nyellow = \"#ffff00\"\n");
        assert_eq!(p.orange, "#ff8800");
    }

    #[test]
    fn falls_back_to_numbered_colors() {
        let p = Palette::parse(
            "color0 = '#000000'\ncolor1 = '#ff0000'\ncolor4 = '#0000ff'\ncolor7 = '#eeeeee'\n",
        );
        assert_eq!(
            (p.background.as_str(), p.accent.as_str(), p.urgent.as_str()),
            ("#000000", "#0000ff", "#ff0000")
        );
        assert_eq!(p.muted, "#eeeeee");
    }

    #[test]
    fn empty_file_gives_defaults() {
        // Without `muted` or `color8`, the shell uses the text color.
        let expected = Palette {
            muted: Palette::default().foreground,
            ..Palette::default()
        };
        assert_eq!(Palette::parse(""), expected);
        assert_eq!(Palette::parse("accent = \"not a color\""), expected);
    }

    #[test]
    fn without_a_theme_the_palette_is_tokyo_night() {
        let p = Palette::of_theme(None);
        assert_eq!(
            [
                &p.background,
                &p.foreground,
                &p.accent,
                &p.muted,
                &p.urgent,
                &p.warm
            ],
            [
                "#1a1b26", "#a9b1d6", "#7aa2f7", "#414868", "#f7768e", "#e0af68"
            ]
        );
        assert_eq!(
            [&p.green, &p.cyan, &p.magenta, &p.orange],
            ["#9ece6a", "#449dab", "#ad8ee6", "#eb927b"]
        );
        // A theme's own file, even a sparse one, keeps the shell's fallbacks.
        assert_eq!(Palette::of_theme(Some("")), Palette::parse(""));
    }

    /// Linear-light sRGB of `#rrggbb`.
    fn linear(hex: &str) -> [f64; 3] {
        let channel = |i: usize| {
            let c = u8::from_str_radix(&hex[i..i + 2], 16).unwrap() as f64 / 255.0;
            if c <= 0.04045 {
                c / 12.92
            } else {
                ((c + 0.055) / 1.055).powf(2.4)
            }
        };
        [channel(1), channel(3), channel(5)]
    }

    fn luminance([r, g, b]: [f64; 3]) -> f64 {
        0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    /// WCAG contrast ratio of two colours.
    fn contrast(a: &str, b: &str) -> f64 {
        let (a, b) = (luminance(linear(a)), luminance(linear(b)));
        (a.max(b) + 0.05) / (a.min(b) + 0.05)
    }

    /// How a colour looks with a colour vision deficiency (Machado et al.,
    /// 2009, full severity), as CIELAB.
    fn seen(hex: &str, vision: &[[f64; 3]; 3]) -> [f64; 3] {
        let c = linear(hex);
        let [r, g, b] =
            vision.map(|row| (row[0] * c[0] + row[1] * c[1] + row[2] * c[2]).clamp(0.0, 1.0));
        let f = |t: f64| {
            if t > 0.008856 {
                t.cbrt()
            } else {
                7.787 * t + 16.0 / 116.0
            }
        };
        let x = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047);
        let y = f(0.2126 * r + 0.7152 * g + 0.0722 * b);
        let z = f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883);
        [116.0 * y - 16.0, 500.0 * (x - y), 200.0 * (y - z)]
    }

    const VISIONS: [(&str, [[f64; 3]; 3]); 4] = [
        (
            "normal",
            [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]],
        ),
        (
            "protanopia",
            [
                [0.152286, 1.052583, -0.204868],
                [0.114503, 0.786281, 0.099216],
                [-0.003882, -0.048116, 1.051998],
            ],
        ),
        (
            "deuteranopia",
            [
                [0.367322, 0.860646, -0.227968],
                [0.280085, 0.672501, 0.047413],
                [-0.011820, 0.042940, 0.968881],
            ],
        ),
        (
            "tritanopia",
            [
                [1.255528, -0.076749, -0.178779],
                [-0.078411, 0.930809, 0.147602],
                [0.004733, 0.691367, 0.303900],
            ],
        ),
    ];

    #[test]
    fn suits_take_the_red_and_the_text_colour_unless_given() {
        let p = Palette::of_theme(None);
        assert_eq!([&p.hearts, &p.diamonds], [&p.urgent, &p.urgent]);
        assert_eq!([&p.clubs, &p.spades], [&p.foreground, &p.foreground]);
        let p = Palette::parse("red = \"#ff0000\"\nclubs = \"#00ff00\"\n");
        assert_eq!([&p.hearts, &p.clubs], ["#ff0000", "#00ff00"]);
    }

    #[test]
    fn built_in_themes_are_readable() {
        for theme in &BUILT_IN {
            let p = Palette::parse(theme.colors);
            assert!(theme.colors.contains("background"), "{}", theme.id);
            let bg = &p.background;
            assert!(contrast(&p.foreground, bg) >= 4.5, "{}: text", theme.id);
            for (what, colour) in [
                ("accent", &p.accent),
                ("red", &p.urgent),
                ("hearts", &p.hearts),
                ("diamonds", &p.diamonds),
                ("clubs", &p.clubs),
                ("spades", &p.spades),
            ] {
                let ratio = contrast(colour, bg);
                assert!(ratio >= 3.0, "{}: {what} at {ratio:.1}:1", theme.id);
            }
        }
        assert_eq!(Palette::of_theme(None), Palette::parse(BUILT_IN[0].colors));
    }

    #[test]
    fn okabe_night_tells_the_suits_apart_in_every_vision() {
        for theme in BUILT_IN.iter().filter(|t| t.colorblind) {
            let p = Palette::parse(theme.colors);
            let suits = [&p.hearts, &p.diamonds, &p.clubs, &p.spades];
            for (vision, matrix) in &VISIONS {
                for (i, a) in suits.iter().enumerate() {
                    for b in &suits[i + 1..] {
                        let (a, b) = (seen(a, matrix), seen(b, matrix));
                        let distance = (0..3).map(|k| (a[k] - b[k]).powi(2)).sum::<f64>().sqrt();
                        assert!(distance >= 30.0, "{}: {vision}: {distance:.0}", theme.id);
                    }
                }
            }
        }
    }

    #[test]
    fn a_forced_theme_wins_over_the_system() {
        let okabe = Theme::load("okabe-night");
        assert_eq!(okabe.palette, Palette::parse(BUILT_IN[6].colors));
        assert_eq!(okabe.wallpaper, "");
        // An unknown id (a theme since removed) leaves the system's.
        assert_eq!(Theme::load("gone").palette, Theme::load("").palette);
    }

    #[test]
    fn reads_font_base_size() {
        assert_eq!(
            font_base_size("[bar]\nbase-size = 9\n[font]\nbase-size = 14 # large\n"),
            Some(14)
        );
        assert_eq!(font_base_size("[font]\nfamily = \"x\"\n"), None);
        assert_eq!(font_base_size(""), None);
    }
}
