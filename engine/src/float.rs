//! Scores, mult and counters that may outgrow `f64` in endless mode, in
//! the save and the profile. JSON has no infinity: serde_json writes
//! `null`, then refuses to read it back, which would lose the file. With
//! `#[serde(with = "crate::float")]`, a number past `f64::MAX` is written
//! `"inf"` (`"-inf"`, `"nan"`), and the `null` older versions wrote reads
//! back as the infinity it was. Finite numbers stay plain JSON numbers.

use serde::{Deserialize, Deserializer, Serializer, de};

pub fn serialize<S: Serializer>(value: &f64, serializer: S) -> Result<S::Ok, S::Error> {
    if value.is_finite() {
        serializer.serialize_f64(*value)
    } else if value.is_nan() {
        serializer.serialize_str("nan")
    } else if *value > 0.0 {
        serializer.serialize_str("inf")
    } else {
        serializer.serialize_str("-inf")
    }
}

pub fn deserialize<'de, D: Deserializer<'de>>(deserializer: D) -> Result<f64, D::Error> {
    #[derive(Deserialize)]
    #[serde(untagged)]
    enum Written {
        Number(f64),
        Text(String),
        // What serde_json wrote for an infinity.
        Null(()),
    }
    match Written::deserialize(deserializer)? {
        Written::Number(n) => Ok(n),
        Written::Null(()) => Ok(f64::INFINITY),
        Written::Text(t) => match t.as_str() {
            "inf" => Ok(f64::INFINITY),
            "-inf" => Ok(f64::NEG_INFINITY),
            "nan" => Ok(f64::NAN),
            _ => Err(de::Error::invalid_value(
                de::Unexpected::Str(&t),
                &"a number, inf or nan",
            )),
        },
    }
}

#[cfg(test)]
mod tests {
    use serde::{Deserialize, Serialize};

    #[derive(Serialize, Deserialize, Debug, PartialEq)]
    struct Saved {
        #[serde(with = "crate::float")]
        score: f64,
    }

    fn round_trip(score: f64) -> f64 {
        let text = serde_json::to_string(&Saved { score }).unwrap();
        serde_json::from_str::<Saved>(&text).unwrap().score
    }

    #[test]
    fn numbers_past_f64_survive_the_file() {
        assert_eq!(round_trip(12.5), 12.5);
        assert_eq!(round_trip(f64::MAX), f64::MAX);
        assert_eq!(round_trip(f64::INFINITY), f64::INFINITY);
        assert_eq!(round_trip(f64::NEG_INFINITY), f64::NEG_INFINITY);
        assert!(round_trip(f64::NAN).is_nan());
        assert_eq!(
            serde_json::to_string(&Saved { score: 3.0 }).unwrap(),
            r#"{"score":3.0}"#
        );
        assert_eq!(
            serde_json::to_string(&Saved {
                score: f64::INFINITY
            })
            .unwrap(),
            r#"{"score":"inf"}"#
        );
    }

    #[test]
    fn the_null_of_older_files_was_an_infinity() {
        let saved: Saved = serde_json::from_str(r#"{"score":null}"#).unwrap();
        assert_eq!(saved.score, f64::INFINITY);
        assert!(serde_json::from_str::<Saved>(r#"{"score":"lots"}"#).is_err());
    }
}
