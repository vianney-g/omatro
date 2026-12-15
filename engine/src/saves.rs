//! What keeps the files omatro writes readable by later versions: the game in
//! progress (`save.json`) and the profile (`profile.json`).
//!
//! Each file carries the version of its format. A field added later takes
//! `#[serde(default)]` and needs nothing more; a change older files can't follow
//! (a field renamed or retyped, an item removed) bumps the version and adds a
//! migration here, which brings the JSON of the version before up to date
//! before serde reads it. A renamed item can also take `#[serde(alias)]`.
//!
//! `engine/saves/` keeps files written by earlier versions, and the ids of all
//! the content ever saved; the tests read them all, so a change that would
//! lose a player's game or profile fails. `make docs` adds those of the
//! current version; never edit or remove them.

use serde_json::Value;
use std::io;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

/// The format of the saved game.
pub const SAVE_VERSION: u32 = 1;
/// The format of the profile.
pub const PROFILE_VERSION: u32 = 1;

/// Brings a file of one version up to the next.
type Migration = fn(&mut Value);

/// `SAVE_MIGRATIONS[i]` turns a save of version `i + 1` into one of version
/// `i + 2`.
const SAVE_MIGRATIONS: &[Migration] = &[];
/// The same for profiles.
const PROFILE_MIGRATIONS: &[Migration] = &[];

/// Why a file can't be brought up to date.
#[derive(Debug, PartialEq)]
pub enum Outdated {
    /// Written by a later version of omatro: left as it is.
    Newer,
    /// Not a file of ours, or damaged.
    Unreadable,
}

/// Brings a save's JSON up to `SAVE_VERSION`.
pub fn upgrade_save(value: &mut Value) -> Result<(), Outdated> {
    upgrade(value, SAVE_VERSION, SAVE_MIGRATIONS, None)
}

/// Brings a profile's JSON up to `PROFILE_VERSION`. Profiles written before
/// they had a version are of the first one.
pub fn upgrade_profile(value: &mut Value) -> Result<(), Outdated> {
    upgrade(value, PROFILE_VERSION, PROFILE_MIGRATIONS, Some(1))
}

fn upgrade(
    value: &mut Value,
    current: u32,
    migrations: &[Migration],
    unversioned: Option<u64>,
) -> Result<(), Outdated> {
    if !value.is_object() {
        return Err(Outdated::Unreadable);
    }
    let version = match value.get("version") {
        None => unversioned,
        Some(v) => v
            .as_u64()
            .filter(|&v| v > 0)
            .or(unversioned.filter(|_| v == 0)),
    }
    .ok_or(Outdated::Unreadable)?;
    if version > current as u64 {
        return Err(Outdated::Newer);
    }
    for migrate in &migrations[version as usize - 1..] {
        migrate(value);
    }
    value["version"] = current.into();
    Ok(())
}

/// Writes a file through a temporary one, so that a crash never leaves half
/// of it.
pub fn write_atomic(path: &Path, text: &str) -> io::Result<()> {
    let mut tmp = path.as_os_str().to_owned();
    tmp.push(".tmp");
    path.parent()
        .map_or(Ok(()), std::fs::create_dir_all)
        .and_then(|_| std::fs::write(&tmp, text))
        .and_then(|_| std::fs::rename(&tmp, path))
}

/// Moves a file that can't be read out of the way rather than lose it
/// (`save.json.<seconds>.bak`, never over an earlier one), and says where.
pub fn set_aside(path: &Path) -> Option<PathBuf> {
    let secs = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_or(0, |d| d.as_secs());
    let aside = (0..)
        .map(|n| {
            let mut name = path.as_os_str().to_owned();
            match n {
                0 => name.push(format!(".{secs}.bak")),
                n => name.push(format!(".{secs}-{n}.bak")),
            }
            PathBuf::from(name)
        })
        .find(|p| !p.exists())?;
    std::fs::rename(path, &aside).ok()?;
    eprintln!(
        "omatro: {} can't be read, kept as {}",
        path.display(),
        aside.display()
    );
    Some(aside)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::collection::Item;
    use crate::profile::Profile;
    use crate::protocol::{Session, read_save};
    use crate::stake::{Stake, Sticker};
    use serde_json::json;
    use std::collections::{BTreeMap, BTreeSet};

    fn fixtures() -> PathBuf {
        Path::new(env!("CARGO_MANIFEST_DIR")).join("saves")
    }

    fn send(session: &mut Session, command: Value) -> Value {
        let r: Value = serde_json::from_str(&session.handle_json(&command.to_string())).unwrap();
        assert_ne!(r["event"], "error", "{command}: {}", r["message"]);
        r
    }

    /// Games in each phase, holding as much as the debug commands can give:
    /// what the fixtures of a new version are written from.
    fn sample_games(dir: &Path) -> Vec<(&'static str, String)> {
        let path = dir.join("save.json");
        let mut s = Session::default().with_save(path.clone()).with_debug();
        let mut saves = Vec::new();
        let mut keep = |phase: &'static str, s: &mut Session| {
            let state = send(s, json!({"cmd": "state"}));
            assert_eq!(state["state"]["phase"], phase);
            saves.push((phase, std::fs::read_to_string(&path).unwrap()));
        };
        send(
            &mut s,
            json!({"cmd": "new_game", "seed": 2026, "deck": "think_pad", "stake": "hypercar"}),
        );
        send(
            &mut s,
            json!({"cmd": "debug", "money": 200, "ante": 6, "jokers": ["fork", "uptime", "upstream"],
                   "edition": "blur", "vouchers": ["overtime"], "tags": ["series_a", "price_free"],
                   "level_up": ["pair", "flush"], "stickers": Sticker::ALL}),
        );
        send(
            &mut s,
            json!({"cmd": "debug", "random_joker": true, "random_theme": true}),
        );
        send(&mut s, json!({"cmd": "debug", "random_command": true}));
        send(&mut s, json!({"cmd": "skip_blind"}));
        keep("blind_select", &mut s);
        send(&mut s, json!({"cmd": "select_blind"}));
        send(&mut s, json!({"cmd": "debug", "enhance_hand": true}));
        send(&mut s, json!({"cmd": "discard", "cards": [0]}));
        send(&mut s, json!({"cmd": "play", "cards": [0]}));
        keep("playing", &mut s);
        send(&mut s, json!({"cmd": "debug", "win": true}));
        keep("won", &mut s);
        send(&mut s, json!({"cmd": "cash_out"}));
        keep("shop", &mut s);
        send(&mut s, json!({"cmd": "debug", "random_pack": true}));
        keep("pack", &mut s);
        saves
    }

    /// A profile that went through a few games: lost, or left for the next.
    fn sample_profile() -> String {
        let mut s = Session::default().with_new_profile();
        for seed in 1..5 {
            send(
                &mut s,
                json!({"cmd": "new_game", "seed": seed, "deck": "think_pad"}),
            );
            send(&mut s, json!({"cmd": "select_blind"}));
            while send(&mut s, json!({"cmd": "state"}))["state"]["phase"] == "playing" {
                send(&mut s, json!({"cmd": "play", "cards": [0]}));
            }
        }
        send(&mut s, json!({"cmd": "new_game", "seed": 5}));
        send(&mut s, json!({"cmd": "collection"}));
        // As the app writes it, version included.
        let path = std::env::temp_dir().join(format!("omatro-profile-{}.json", std::process::id()));
        s.profile().unwrap().save(&path);
        let profile: Value =
            serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
        let _ = std::fs::remove_file(&path);
        serde_json::to_string_pretty(&profile).unwrap()
    }

    /// The id of every item, by family, plus what the profile and saves keep
    /// that the collection doesn't list.
    fn content_ids() -> BTreeMap<String, BTreeSet<String>> {
        let mut ids: BTreeMap<String, BTreeSet<String>> = BTreeMap::new();
        for item in Item::all() {
            let id = item.id();
            let (family, id) = id.split_once(':').unwrap();
            ids.entry(family.into()).or_default().insert(id.into());
        }
        let as_id = |v: Value| v.as_str().unwrap().to_string();
        ids.insert(
            "stake".into(),
            Stake::ALL.iter().map(|s| as_id(json!(s))).collect(),
        );
        ids.insert(
            "sticker".into(),
            Sticker::ALL.iter().map(|s| as_id(json!(s))).collect(),
        );
        ids
    }

    /// Whether an id of a family still names something.
    fn still_known(family: &str, id: &str) -> bool {
        let id = Value::String(id.into());
        match family {
            "stake" => serde_json::from_value::<Stake>(id).is_ok(),
            "sticker" => serde_json::from_value::<Sticker>(id).is_ok(),
            _ => Item::from_id(&format!("{family}:{}", id.as_str().unwrap())).is_some(),
        }
    }

    #[test]
    fn files_of_earlier_versions_still_load() {
        let dir = fixtures();
        let update = std::env::var_os("UPDATE_DOCS").is_some();
        let save_fixture = |phase: &str| dir.join(format!("save-v{SAVE_VERSION}-{phase}.json"));
        let profile_fixture = dir.join(format!("profile-v{PROFILE_VERSION}.json"));
        let ids_path = dir.join("ids.json");
        if update {
            // New fixtures for this version; those of earlier ones stay as
            // they were written.
            let tmp = std::env::temp_dir().join(format!("omatro-fixtures-{}", std::process::id()));
            for (phase, text) in sample_games(&tmp) {
                if !save_fixture(phase).exists() {
                    let pretty: Value = serde_json::from_str(&text).unwrap();
                    let pretty = serde_json::to_string_pretty(&pretty).unwrap();
                    std::fs::write(save_fixture(phase), pretty + "\n").unwrap();
                }
            }
            let _ = std::fs::remove_dir_all(&tmp);
            if !profile_fixture.exists() {
                std::fs::write(&profile_fixture, sample_profile() + "\n").unwrap();
            }
            // Ids only ever join the list.
            let mut ids: BTreeMap<String, BTreeSet<String>> = std::fs::read_to_string(&ids_path)
                .ok()
                .and_then(|t| serde_json::from_str(&t).ok())
                .unwrap_or_default();
            for (family, new) in content_ids() {
                ids.entry(family).or_default().extend(new);
            }
            let text = serde_json::to_string_pretty(&ids).unwrap();
            std::fs::write(&ids_path, text + "\n").unwrap();
        }

        // Every save fixture resumes, plays on, and saves again as it was.
        let mut saves = 0;
        for entry in std::fs::read_dir(&dir).unwrap() {
            let path = entry.unwrap().path();
            let name = path.file_name().unwrap().to_string_lossy().to_string();
            if name.starts_with("save-") {
                saves += 1;
                let game = read_save(&path)
                    .unwrap_or_else(|e| panic!("{name}: {e}"))
                    .unwrap();
                let tmp = std::env::temp_dir()
                    .join(format!("omatro-fixture-{}-{name}", std::process::id()));
                std::fs::copy(&path, &tmp).unwrap();
                let mut s = Session::default().with_save(tmp.clone());
                let resumed = send(&mut s, json!({"cmd": "resume"}));
                assert_eq!(
                    resumed["state"],
                    serde_json::to_value(game.state()).unwrap()
                );
                let next = match game.state().phase {
                    crate::game::Phase::BlindSelect => json!({"cmd": "select_blind"}),
                    crate::game::Phase::Playing => json!({"cmd": "play", "cards": [0]}),
                    crate::game::Phase::Won => json!({"cmd": "cash_out"}),
                    crate::game::Phase::Shop => json!({"cmd": "next_blind"}),
                    crate::game::Phase::Pack => json!({"cmd": "skip_pack"}),
                    crate::game::Phase::Lost | crate::game::Phase::Finished => {
                        panic!("{name}: games over aren't saved")
                    }
                };
                send(&mut s, next);
                let _ = std::fs::remove_file(&tmp);
            }
        }
        assert!(saves > 0, "no save fixtures in {}", dir.display());
        for phase in ["blind_select", "playing", "won", "shop", "pack"] {
            assert!(
                save_fixture(phase).exists(),
                "no fixture for saves of version {SAVE_VERSION}: run `make docs`"
            );
        }

        // Every profile fixture loads whole.
        let mut profiles = 0;
        for entry in std::fs::read_dir(&dir).unwrap() {
            let path = entry.unwrap().path();
            let name = path.file_name().unwrap().to_string_lossy().to_string();
            if name.starts_with("profile-") {
                profiles += 1;
                let (profile, writable) = Profile::load(&path);
                assert!(writable, "{name}");
                assert_ne!(profile, Profile::default(), "{name} came back empty");
                let raw: Value =
                    serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
                assert_eq!(
                    serde_json::to_value(&profile).unwrap()["history"]
                        .as_array()
                        .map(Vec::len),
                    raw["history"].as_array().map(Vec::len),
                    "{name}: games of the history were dropped"
                );
            }
        }
        assert!(
            profile_fixture.exists() && profiles > 0,
            "no fixture for profiles of version {PROFILE_VERSION}: run `make docs`"
        );

        // Content that saves hold still exists, under its id or an alias.
        let ids: BTreeMap<String, BTreeSet<String>> =
            serde_json::from_str(&std::fs::read_to_string(&ids_path).unwrap()).unwrap();
        for (family, list) in &ids {
            for id in list {
                assert!(
                    still_known(family, id),
                    "{family} `{id}` is gone, but saves hold it: give it a \
                     #[serde(alias)] or a migration in saves.rs"
                );
            }
        }
        for (family, list) in content_ids() {
            let known = ids.get(&family).cloned().unwrap_or_default();
            let missing: Vec<_> = list.difference(&known).collect();
            assert!(
                missing.is_empty(),
                "{family} {missing:?} not in saves/ids.json: run `make docs`"
            );
        }
    }

    #[test]
    fn migrations_follow_the_versions() {
        assert_eq!(SAVE_MIGRATIONS.len() as u32 + 1, SAVE_VERSION);
        assert_eq!(PROFILE_MIGRATIONS.len() as u32 + 1, PROFILE_VERSION);
        let mut save = json!({"version": SAVE_VERSION, "game": {}});
        assert_eq!(upgrade_save(&mut save), Ok(()));
        let mut newer = json!({"version": SAVE_VERSION + 1});
        assert_eq!(upgrade_save(&mut newer), Err(Outdated::Newer));
        for bad in [
            json!({}),
            json!({"version": 0}),
            json!({"version": "1"}),
            json!([]),
        ] {
            assert_eq!(upgrade_save(&mut bad.clone()), Err(Outdated::Unreadable));
        }
        // Profiles from before versions were written.
        let mut old = json!({"found": []});
        assert_eq!(upgrade_profile(&mut old), Ok(()));
        assert_eq!(old["version"], PROFILE_VERSION);
    }

    #[test]
    fn files_set_aside_never_replace_each_other() {
        let dir = std::env::temp_dir().join(format!("omatro-aside-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join("save.json");
        let mut aside = Vec::new();
        for text in ["one", "two"] {
            std::fs::write(&path, text).unwrap();
            aside.push(set_aside(&path).unwrap());
        }
        assert!(!path.exists());
        assert_ne!(aside[0], aside[1]);
        assert_eq!(std::fs::read_to_string(&aside[0]).unwrap(), "one");
        assert_eq!(std::fs::read_to_string(&aside[1]).unwrap(), "two");
        let _ = std::fs::remove_dir_all(&dir);
    }
}
