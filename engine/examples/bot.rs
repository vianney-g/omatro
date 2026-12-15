//! A bot that plays whole games through the JSON protocol, on many seeds, to
//! find crashes, stuck games and broken invariants, and to get a first look at
//! the balance (wins per deck, joker and boss).
//!
//! cargo run --release -p omatro-engine --example bot -- [games] [first seed] [--endless] [--chaos]
//!
//! `--endless` goes on after the winning ante; `--chaos` uses the debug
//! commands to reach further: money and a random joker at each shop, random
//! commands, oligarchy cards and card modifiers; `--save` saves the game after
//! each command and, every 25 commands, resumes it in a new session, which
//! must find the very same state; `--lang fr` plays in French and lists the
//! texts the catalog doesn't translate; `--profile` gives each game a new
//! profile: hidden items must stay out, and the achievements done are listed;
//! `--stake daily_commute` plays every game at that level (else the levels
//! take turns, 16 seeds each).

use omatro_engine::card::{Card, Suit};
use omatro_engine::consumable::Theme;
use omatro_engine::game::Game;
use omatro_engine::hand::{HandKind, evaluate};
use omatro_engine::joker::{Joker, OwnedJoker, Targets};
use omatro_engine::modifier::Edition;
use omatro_engine::protocol::Session;
use omatro_engine::rng::Rng;
use serde_json::{Value, json};
use std::cell::RefCell;
use std::collections::{BTreeMap, HashSet};
use std::panic::{self, AssertUnwindSafe};
use std::sync::Mutex;
use std::time::Instant;

/// Commands a game may take before the bot calls it stuck.
const MAX_STEPS: usize = 20_000;
/// Endless mode stops at this ante.
const ENDLESS_LIMIT: u64 = 14;
/// Candidate hands the bot scores for real, on a copy of the game.
const SIMULATED: usize = 12;
/// Share of the hand's score under which a joker is worth rerolling for a
/// better one.
const WEAK: f64 = 0.2;
/// Hands the bot remembers to try the jokers on offer on, and the best
/// selections it keeps for each.
const BENCH: usize = 8;
const BENCH_PLAYS: usize = 4;
/// Score gain a joker on offer must bring: to fill a free slot, to replace
/// the weakest joker, to be bought out of the money kept for interest.
const GAIN_FREE: f64 = 0.02;
const GAIN_SWAP: f64 = 0.15;
const GAIN_SPLURGE: f64 = 0.3;
/// Passes over the bench when weighing jokers: the first lets them grow,
/// the last is measured.
const PASSES: usize = 2;
/// Hands in a usual blind, and what else happens in one, for the jokers
/// that grow with it: discards (of 4 cards each) and shop rerolls.
const BLIND_HANDS: usize = 3;
const BLIND_DISCARDS: usize = 2;
const BLIND_REROLLS: usize = 1;
/// Share of the score a dollar earned each blind is worth.
const DOLLAR: f64 = 0.02;
/// Hands drawn from the draw pile to weigh what to keep when discarding.
const DRAWS: usize = 24;

/// What became of one game.
#[derive(Default)]
struct Outcome {
    seed: u64,
    deck: String,
    /// The difficulty level.
    stake: String,
    won: bool,
    ante: u64,
    /// The boss of the ante the game was lost at, when lost at a boss blind.
    lost_to: Option<String>,
    /// Jokers held at the end.
    jokers: Vec<String>,
    /// Command name and error message, for every refused command.
    errors: Vec<(String, String)>,
    /// Broken invariants.
    violations: Vec<String>,
    stuck: bool,
    steps: usize,
    /// `--profile`: achievements done in this game.
    achievements: Vec<String>,
}

/// A hand the bot played, to try other jokers on.
struct Bench {
    /// The game just before the hand.
    game: Game,
    /// The best selections, best first.
    plays: Vec<Vec<usize>>,
    /// The deck and what the jokers aim at, for a usual blind's discards.
    deck: Vec<Card>,
    targets: Targets,
}

struct Bot {
    session: Session,
    rng: Rng,
    /// The draws a discard is weighed on, apart so they change no other choice.
    draws: Rng,
    state: Value,
    endless: bool,
    chaos: bool,
    /// `--save`: the save file of this game.
    save: Option<std::path::PathBuf>,
    /// What each joker brings, last weighed at the shop (by id): see `gain`.
    worth: BTreeMap<String, f64>,
    /// Recent hands, to try the jokers on offer and their order on.
    bench: Vec<Bench>,
    /// Bench yields already measured, by lineup (as JSON), until the bench
    /// changes.
    yields: RefCell<BTreeMap<String, (f64, f64)>>,
    out: Outcome,
}

/// Commands between two resumed sessions, with `--save`.
const RESUME_EVERY: usize = 25;

/// `--lang`: the language the bot plays in.
static LANG: Mutex<String> = Mutex::new(String::new());

/// `--profile`: each game has a profile of its own.
static PROFILE: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

/// `--stake`: the level every game is played at.
static STAKE: Mutex<Option<omatro_engine::stake::Stake>> = Mutex::new(None);

fn with_profile() -> bool {
    PROFILE.load(std::sync::atomic::Ordering::Relaxed)
}

/// Ids of the jokers achievements unlock: a new profile never sees them.
fn hidden_jokers() -> Vec<String> {
    omatro_engine::achievement::Achievement::ALL
        .iter()
        .filter_map(|a| match a.unlocks() {
            Some(omatro_engine::collection::Item::Joker(j)) => serde_json::to_value(j).ok(),
            _ => None,
        })
        .filter_map(|v| v.as_str().map(String::from))
        .collect()
}

/// Jokers anywhere in the state: owned, on offer, in an open pack.
fn jokers_in(value: &Value, found: &mut Vec<String>) {
    match value {
        Value::Object(map) => {
            if map.get("kind").is_some_and(|k| k == "joker")
                && let Some(id) = map.get("id").and_then(Value::as_str)
            {
                found.push(id.to_string());
            }
            map.values().for_each(|v| jokers_in(v, found));
        }
        Value::Array(items) => items.iter().for_each(|v| jokers_in(v, found)),
        _ => {}
    }
}

/// A session as the bot plays it: with the debug commands in chaos mode.
fn new_session(chaos: bool, save: &Option<std::path::PathBuf>) -> Session {
    let session = if chaos {
        Session::from_env()
    } else {
        Session::default()
    };
    let session = if with_profile() {
        session.with_new_profile()
    } else {
        session
    };
    let mut session = match save {
        Some(path) => session.with_save(path.clone()),
        None => session,
    };
    let lang = LANG.lock().map(|l| l.clone()).unwrap_or_default();
    if !lang.is_empty() {
        session.handle_json(&json!({"cmd": "language", "lang": lang}).to_string());
    }
    session
}

/// `--trace`: prints every command (but previews) on stderr.
static TRACE: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

/// A panic's message and where it happened, kept by the panic hook.
static PANIC_AT: Mutex<String> = Mutex::new(String::new());

impl Bot {
    /// Sends a command; a refusal is recorded as an error.
    fn send(&mut self, command: Value) -> Value {
        let response = self.probe(command.clone());
        if response["event"] == "error" {
            let name = command["cmd"].as_str().unwrap_or("?").to_string();
            let message = response["message"].as_str().unwrap_or("").to_string();
            self.out.errors.push((name, message));
        }
        response
    }

    /// Sends a command the bot is only trying (random targets, pack picks):
    /// a refusal is fine.
    fn probe(&mut self, command: Value) -> Value {
        // Previews change nothing: they don't count as steps.
        if command["cmd"] != "preview" {
            self.out.steps += 1;
        }
        let response: Value = serde_json::from_str(&self.session.handle_json(&command.to_string()))
            .expect("responses are JSON");
        for news in response["news"].as_array().into_iter().flatten() {
            if news["kind"] == "achievement"
                && let Some(name) = news["name"].as_str()
                && !self.out.achievements.iter().any(|a| a == name)
            {
                self.out.achievements.push(name.to_string());
            }
        }
        if let Some(state) = response.get("state") {
            self.state = state.clone();
            self.check(&command);
        }
        if self.save.is_some()
            && command["cmd"] != "preview"
            && self.out.steps % RESUME_EVERY == 0
            && self.state["phase"] != "lost"
            && self.state["phase"] != "finished"
        {
            self.resume_elsewhere(&command);
        }
        if TRACE.load(std::sync::atomic::Ordering::Relaxed) && command["cmd"] != "preview" {
            eprintln!(
                "{command} -> {} {} | ante {} {} score {}/{} money {} jokers {} hand {} pile {} hands {} discards {}",
                response["event"],
                response["message"].as_str().unwrap_or(""),
                self.state["ante"],
                self.state["phase"],
                self.state["score"],
                self.state["target"],
                self.state["money"],
                self.len("jokers"),
                self.len("hand"),
                self.len("remaining"),
                self.state["hands_left"],
                self.state["discards_left"],
            );
        }
        response
    }

    /// Resumes the saved game in a new session, as the app does when it
    /// starts again, and checks it finds the state it left.
    fn resume_elsewhere(&mut self, after: &Value) {
        let mut session = new_session(self.chaos, &self.save);
        let resumed: Value =
            serde_json::from_str(&session.handle_json(r#"{"cmd":"resume"}"#)).unwrap();
        let left: Value =
            serde_json::from_str(&self.session.handle_json(r#"{"cmd":"state"}"#)).unwrap();
        if resumed["state"] != left["state"] {
            let field = left["state"]
                .as_object()
                .and_then(|o| {
                    o.keys()
                        .find(|k| resumed["state"][k.as_str()] != left["state"][k.as_str()])
                })
                .cloned()
                .unwrap_or_else(|| format!("{}", resumed["message"]));
            self.out.violations.push(format!(
                "resumed game differs in {field} (after {})",
                after["cmd"]
            ));
        }
        self.session = session;
    }

    fn phase(&self) -> &str {
        self.state["phase"].as_str().unwrap_or("")
    }

    fn money(&self) -> i64 {
        self.state["money"].as_i64().unwrap_or(0)
    }

    fn len(&self, field: &str) -> usize {
        self.state[field].as_array().map_or(0, Vec::len)
    }

    /// Invariants every state must keep.
    fn check(&mut self, command: &Value) {
        let s = &self.state;
        let mut broken = Vec::new();
        let money = s["money"].as_i64().unwrap_or(0);
        let credit = s["credit"].as_i64().unwrap_or(0);
        if money < -credit {
            broken.push(format!("money {money} below the credit of {credit}"));
        }
        if let Some(score) = s["score"].as_f64()
            && !score.is_finite()
        {
            broken.push(format!("score {score}"));
        }
        let mut ids = HashSet::new();
        for card in s["hand"]
            .as_array()
            .into_iter()
            .flatten()
            .chain(s["remaining"].as_array().into_iter().flatten())
        {
            if s["phase"] == "playing" && !ids.insert(card["id"].as_u64()) {
                broken.push(format!(
                    "card id {} twice in hand and draw pile",
                    card["id"]
                ));
            }
        }
        let jokers = s["jokers"].as_array().map_or(0, Vec::len);
        let slots = s["max_jokers"].as_u64().unwrap_or(0) as usize;
        if jokers > slots {
            broken.push(format!("{jokers} jokers for {slots} slots"));
        }
        let held = s["consumables"]
            .as_array()
            .into_iter()
            .flatten()
            .filter(|c| c["transparent"] != true)
            .count();
        let clipboard = s["consumable_slots"].as_u64().unwrap_or(0) as usize;
        if held > clipboard {
            broken.push(format!("{held} consumables for {clipboard} slots"));
        }
        if s["phase"] == "playing" && s["hand"].as_array().is_some_and(Vec::is_empty) {
            broken.push("playing with an empty hand".into());
        }
        // A boss only acts while its blind is played (a lost game stays as
        // it ended).
        if s["phase"] != "playing" && s["phase"] != "lost" {
            let marked = |key: &str| {
                s[key]
                    .as_array()
                    .is_some_and(|a| a.iter().any(|v| v == true))
            };
            if s["boss_active"] == true
                || s["jokers_hidden"] == true
                || !s["disabled_joker"].is_null()
                || !s["boss"]["current"].is_null()
            {
                broken.push("boss still at work outside its blind".into());
            }
            if marked("debuffed") || marked("face_down") || !s["forced"].is_null() {
                broken.push("boss still marking cards outside its blind".into());
            }
        }
        if with_profile() {
            let mut seen = Vec::new();
            jokers_in(s, &mut seen);
            let hidden = hidden_jokers();
            for joker in seen.iter().filter(|j| hidden.contains(j)) {
                broken.push(format!("hidden joker {joker} before its achievement"));
            }
        }
        let after = command["cmd"].as_str().unwrap_or("?");
        self.out
            .violations
            .extend(broken.into_iter().map(|b| format!("{b} (after {after})")));
    }

    /// Chips a card would score on its own (no enhancement but its own).
    fn card_chips(card: &Value) -> f64 {
        let enhancement = card["enhancement"].as_str().unwrap_or("");
        let rank = card["rank"].as_u64().unwrap_or(0);
        let base = if enhancement == "binary_blob" {
            50
        } else {
            match rank {
                11..=13 => 10,
                14 => 11,
                r => r,
            }
        };
        let optimized = if enhancement == "optimized" { 30 } else { 0 };
        (base + optimized + card["bonus_chips"].as_u64().unwrap_or(0)) as f64
    }

    /// What playing `cards` would score, played on a copy of the game: jokers,
    /// levels, modifiers and the boss included. The copy draws the same
    /// chances the real play will, a foresight a player doesn't have; it only
    /// tells hands apart, face-down cards stay out (the preview refuses them).
    fn simulate(game: &Game, cards: &[usize]) -> Option<f64> {
        game.clone().play(cards).ok().map(|b| b.total)
    }

    /// The best selection: the hands with the best rough estimate (hand base,
    /// scoring cards' chips, as the preview tells it), then the best of them
    /// scored for real on a copy of the game.
    fn best_play(&mut self, sizes: &[usize]) -> Option<(Vec<usize>, Vec<usize>, f64)> {
        let hand = self.state["hand"].as_array()?.clone();
        let n = hand.len();
        // The Clippy: its card is always part of the selection.
        let forced = self.state["forced"].as_u64().map(|i| i as usize);
        let mut candidates: Vec<(Vec<usize>, Vec<usize>, f64)> = Vec::new();
        for mask in 1u32..(1 << n.min(16)) {
            let size = mask.count_ones() as usize;
            if !sizes.contains(&size) {
                continue;
            }
            let cards: Vec<usize> = (0..n).filter(|i| mask & (1 << i) != 0).collect();
            if forced.is_some_and(|f| !cards.contains(&f)) {
                continue;
            }
            let preview = self.probe(json!({"cmd": "preview", "cards": cards}));
            if preview["hand"].is_null() {
                continue;
            }
            let scoring: Vec<usize> = preview["scoring"]
                .as_array()
                .into_iter()
                .flatten()
                .filter_map(Value::as_u64)
                .map(|i| i as usize)
                .collect();
            let chips = preview["base_chips"].as_f64().unwrap_or(0.0)
                + scoring
                    .iter()
                    .map(|&i| Self::card_chips(&hand[i]))
                    .sum::<f64>();
            let estimate = chips * preview["base_mult"].as_f64().unwrap_or(1.0);
            candidates.push((cards, scoring, estimate));
        }
        candidates.sort_by(|a, b| b.2.total_cmp(&a.2));
        candidates.truncate(SIMULATED);
        if let Some(game) = self.session.game().cloned() {
            for c in &mut candidates {
                c.2 = Self::simulate(&game, &c.0).unwrap_or(0.0);
            }
            candidates.sort_by(|a, b| b.2.total_cmp(&a.2));
            let value = serde_json::to_value(&game).unwrap_or_default();
            self.bench.push(Bench {
                plays: candidates
                    .iter()
                    .take(BENCH_PLAYS)
                    .map(|c| c.0.clone())
                    .collect(),
                deck: serde_json::from_value(value["deck"].clone()).unwrap_or_default(),
                targets: serde_json::from_value(value["targets"].clone()).unwrap_or_default(),
                game,
            });
            self.yields.borrow_mut().clear();
            if self.bench.len() > BENCH {
                self.bench.remove(0);
            }
        }
        candidates.into_iter().next()
    }

    /// The hand types' chips and mult at their level, from the state.
    fn levels(&self) -> BTreeMap<HandKind, (f64, f64)> {
        self.state["hands"]
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(|h| {
                let kind = serde_json::from_value(h["kind"].clone()).ok()?;
                Some((kind, (h["chips"].as_f64()?, h["mult"].as_f64()?)))
            })
            .collect()
    }

    /// What the best play of `cards` would score, held in hand on a copy of
    /// `game`: for each hand type the cards make, its best five (or all the
    /// cards, when fewer) by level and chips, scored for real.
    fn hand_score(game: &Game, cards: &[Card], levels: &BTreeMap<HandKind, (f64, f64)>) -> f64 {
        let n = cards.len().min(16);
        let size = n.min(5) as u32;
        let mut best: BTreeMap<HandKind, (f64, Vec<usize>)> = BTreeMap::new();
        for mask in 1u32..(1 << n) {
            if mask.count_ones() != size {
                continue;
            }
            let picked: Vec<usize> = (0..n).filter(|i| mask & (1 << i) != 0).collect();
            let pick: Vec<Card> = picked.iter().map(|&i| cards[i]).collect();
            let hand = evaluate(&pick);
            let (chips, mult) = levels.get(&hand.kind).copied().unwrap_or((0.0, 1.0));
            let chips = chips
                + hand
                    .scoring
                    .iter()
                    .map(|&i| pick[i].chips() as f64)
                    .sum::<f64>();
            let base = chips * mult;
            if best.get(&hand.kind).is_none_or(|b| base > b.0) {
                best.insert(hand.kind, (base, picked));
            }
        }
        best.into_values()
            .filter_map(|(_, picked)| {
                let mut game = game.clone();
                game.replace_hand(cards.to_vec());
                game.play(&picked).ok().map(|b| b.total)
            })
            .fold(0.0, f64::max)
    }

    /// What to keep for a discard, tried in turn: the best play's scoring
    /// cards, each suit with three cards or more, the longest run towards a
    /// straight, the ranks held twice or more (with the scoring cards too).
    fn keep_options(hand: &[Card], scoring: &[usize]) -> Vec<Vec<usize>> {
        let n = hand.len();
        let mut options = vec![scoring.to_vec()];
        for suit in [Suit::Hearts, Suit::Diamonds, Suit::Clubs, Suit::Spades] {
            let cards: Vec<usize> = (0..n).filter(|&i| hand[i].is_suit(suit)).collect();
            if cards.len() >= 3 {
                options.push(cards);
            }
        }
        // An ace also ends a straight from 1.
        let has = |i: usize, r: u8| {
            hand[i].has_rank() && (hand[i].rank == r || (r == 1 && hand[i].rank == 14))
        };
        let run = (1..=10u8)
            .map(|low| {
                (low..low + 5)
                    .filter_map(|r| (0..n).find(|&i| has(i, r)))
                    .collect::<Vec<usize>>()
            })
            .max_by_key(Vec::len)
            .unwrap_or_default();
        if run.len() >= 3 {
            options.push(run);
        }
        let same = |i: usize, j: usize| hand[j].has_rank() && hand[j].rank == hand[i].rank;
        let twice: Vec<usize> = (0..n)
            .filter(|&i| hand[i].has_rank() && (0..n).filter(|&j| same(i, j)).count() >= 2)
            .collect();
        if !twice.is_empty() {
            let mut with_scoring = twice.clone();
            with_scoring.extend(scoring.iter().filter(|i| !twice.contains(i)));
            options.push(twice);
            options.push(with_scoring);
        }
        let mut seen = HashSet::new();
        options.retain(|o| {
            let mut key = o.clone();
            key.sort();
            seen.insert(key)
        });
        options
    }

    /// The discard that promises most, and what it promises: the score of
    /// the best play after it, averaged over hands drawn from the draw pile
    /// (whose order the bot doesn't know). None when the hand can't be read
    /// (face down) or The Clippy forces a card.
    fn discard_plan(&mut self, scoring: &[usize]) -> Option<(Vec<usize>, f64)> {
        if self.state["forced"].is_u64() {
            return None;
        }
        let game = self.session.game()?.clone();
        let hand: Vec<Card> = serde_json::from_value(self.state["hand"].clone()).ok()?;
        let pile: Vec<Card> = serde_json::from_value(self.state["remaining"].clone()).ok()?;
        let levels = self.levels();
        let mut best: Option<(Vec<usize>, f64)> = None;
        for keep in Self::keep_options(&hand, scoring) {
            let mut spare: Vec<usize> = (0..hand.len()).filter(|i| !keep.contains(i)).collect();
            // At most five: the others with the most chips stay.
            spare.sort_by_key(|&i| hand[i].chips());
            spare.truncate(5);
            if spare.is_empty() || pile.len() < spare.len() {
                continue;
            }
            let kept: Vec<Card> = (0..hand.len())
                .filter(|i| !spare.contains(i))
                .map(|i| hand[i])
                .collect();
            let mut total = 0.0;
            for _ in 0..DRAWS {
                let mut drawn = pile.clone();
                self.draws.shuffle(&mut drawn);
                let mut next = kept.clone();
                next.extend(drawn.into_iter().take(spare.len()));
                total += Self::hand_score(&game, &next, &levels);
            }
            let promise = total / DRAWS as f64;
            if best.as_ref().is_none_or(|b| promise > b.1) {
                best = Some((spare, promise));
            }
        }
        best
    }

    /// Hand cards to discard: all but a draw, the cards worth keeping: four
    /// of a suit, four ranks in a row, three of a suit with discards to
    /// spare, else the best play's scoring cards.
    fn discard_choice(&self, scoring: &[usize]) -> Vec<usize> {
        let hand = self.state["hand"].as_array().cloned().unwrap_or_default();
        let discards = self.state["discards_left"].as_u64().unwrap_or(0);
        let mut suits: BTreeMap<&str, Vec<usize>> = BTreeMap::new();
        for (i, card) in hand.iter().enumerate() {
            if let Some(suit) = card["suit"].as_str() {
                suits.entry(suit).or_default().push(i);
            }
        }
        let flush = suits.into_values().max_by_key(Vec::len);
        // An ace also ends a straight from 1.
        let rank = |i: usize| hand[i]["rank"].as_u64();
        let straight = (1..=10u64)
            .map(|low| {
                (low..low + 5)
                    .filter_map(|r| {
                        (0..hand.len())
                            .find(|&i| rank(i) == Some(r) || (r == 1 && rank(i) == Some(14)))
                    })
                    .collect::<Vec<usize>>()
            })
            .max_by_key(Vec::len);
        let keep = match (flush, straight) {
            (Some(f), _) if f.len() == 4 => f,
            (_, Some(s)) if s.len() == 4 => s,
            (Some(f), _) if f.len() == 3 && discards >= 2 => f,
            _ => scoring.to_vec(),
        };
        let mut spare: Vec<usize> = (0..hand.len()).filter(|i| !keep.contains(i)).collect();
        spare.sort_by(|&a, &b| Self::card_chips(&hand[a]).total_cmp(&Self::card_chips(&hand[b])));
        if let Some(f) = self.state["forced"].as_u64().map(|i| i as usize) {
            spare.retain(|&i| i != f);
            spare.truncate(4);
            spare.push(f);
        }
        spare.truncate(5);
        spare
    }

    /// Money the bot keeps for interest and for jokers: $5 per ante, up to
    /// the $25 that earn the most.
    fn reserve(&self) -> i64 {
        (5 * self.state["ante"].as_i64().unwrap_or(1)).min(25)
    }

    /// The jokers held now.
    fn lineup(&self) -> Vec<OwnedJoker> {
        self.session
            .game()
            .map(|g| g.owned_jokers().to_vec())
            .unwrap_or_default()
    }

    /// What a lineup of jokers scores and earns on the bench: its hands
    /// are played in turn, each with the lineup in place of its own jokers,
    /// which grow from hand to hand, and with a usual blind's discards and
    /// rerolls every few hands; `PASSES` times over, the last pass measured
    /// (the others play only each hand's best selection). Returns the score
    /// and the money earned (the blind's reward included, when a hand wins
    /// it).
    fn bench_yield(&self, mut lineup: Vec<OwnedJoker>) -> (f64, f64) {
        let key = serde_json::to_string(&lineup).unwrap_or_default();
        if let Some(&known) = self.yields.borrow().get(&key) {
            return known;
        }
        let (mut score, mut money) = (0.0, 0.0);
        let mut hands = 0;
        for pass in 0..PASSES {
            let measured = pass + 1 == PASSES;
            for bench in &self.bench {
                let plays = &bench.plays;
                let mut game = bench.game.clone();
                game.replace_jokers(lineup.clone());
                let tried = if measured { plays.len() } else { 1 };
                let mut best: Option<(f64, i64, Game)> = None;
                for cards in plays.iter().take(tried) {
                    let mut game = game.clone();
                    let before = game.money();
                    let Ok(breakdown) = game.play(cards) else {
                        continue;
                    };
                    // Refused when the blind goes on: nothing to cash out.
                    let _ = game.cash_out();
                    if best.as_ref().is_none_or(|b| breakdown.total > b.0) {
                        best = Some((breakdown.total, game.money() - before, game));
                    }
                }
                let Some((total, earned, game)) = best else {
                    continue;
                };
                if measured {
                    score += total;
                    money += earned as f64;
                }
                lineup = game.owned_jokers().to_vec();
                hands += 1;
                if hands % BLIND_HANDS == 0 {
                    Self::usual_blind(&mut lineup, bench);
                }
            }
        }
        self.yields.borrow_mut().insert(key, (score, money));
        (score, money)
    }

    /// What a usual blind does to the jokers besides its hands: discards
    /// (of cards from the bench hand's deck) and shop rerolls.
    fn usual_blind(lineup: &mut Vec<OwnedJoker>, bench: &Bench) {
        let (deck, targets) = (&bench.deck, &bench.targets);
        lineup.retain_mut(|joker| {
            let mut kept = true;
            for d in 0..BLIND_DISCARDS {
                let cards: Vec<Card> = deck.iter().skip(4 * d).take(4).copied().collect();
                joker.on_discard();
                kept &= joker.on_cards_discarded(&cards, targets);
            }
            for _ in 0..BLIND_REROLLS {
                joker.on_reroll();
            }
            kept
        });
    }

    /// What `with` brings over `without` (bench yields): its share of the
    /// score, plus the money it earns each blind at `DOLLAR` a dollar.
    fn gain(&self, with: (f64, f64), without: (f64, f64)) -> f64 {
        if with.0 <= 0.0 {
            return 0.0;
        }
        let per_blind = BLIND_HANDS as f64 / self.bench.len().max(1) as f64;
        (with.0 - without.0) / with.0 + DOLLAR * (with.1 - without.1) * per_blind
    }

    /// Weighs each joker held: what the lineup loses without it.
    fn weigh_jokers(&mut self) {
        let lineup = self.lineup();
        let all = self.bench_yield(lineup.clone());
        for i in 0..lineup.len() {
            let mut without = lineup.clone();
            let joker = without.remove(i);
            let worth = self.gain(all, self.bench_yield(without));
            if let Ok(Value::String(id)) = serde_json::to_value(joker.joker) {
                self.worth.insert(id, worth);
            }
        }
    }

    /// What a joker on offer would bring (see `gain`), in place of the
    /// joker at `instead` when there is no room; `base`: the bench yield of
    /// the jokers held.
    fn gain_of(&self, offer: &Value, instead: Option<usize>, base: (f64, f64)) -> f64 {
        let Ok(joker) = serde_json::from_value::<Joker>(offer["id"].clone()) else {
            return 0.0;
        };
        let edition = serde_json::from_value::<Edition>(offer["edition"]["id"].clone()).ok();
        let mut lineup = self.lineup();
        if let Some(i) = instead.filter(|&i| i < lineup.len()) {
            lineup.remove(i);
        }
        lineup.push(OwnedJoker::new(joker, edition));
        let with = self.bench_yield(lineup);
        self.gain(with, base)
    }

    /// Puts the jokers in the order that scores most on the bench (mult
    /// before ×mult, the right neighbours for Fork…), swapping neighbours
    /// while that helps.
    fn order_jokers(&mut self) {
        let mut lineup = self.lineup();
        if lineup.len() < 2 || self.bench.is_empty() {
            return;
        }
        let mut best = self.bench_yield(lineup.clone()).0;
        for _ in 0..lineup.len() {
            let mut better = false;
            for i in 0..lineup.len() - 1 {
                let mut swapped = lineup.clone();
                swapped.swap(i, i + 1);
                let score = self.bench_yield(swapped.clone()).0;
                if score > best * 1.001 {
                    self.send(json!({"cmd": "move_joker", "from": i, "to": i + 1}));
                    (lineup, best, better) = (swapped, score, true);
                }
            }
            if !better {
                break;
            }
        }
    }

    /// The joker that last brought the least, among those whose sale makes
    /// room (not Welded, not Transparent) and were weighed.
    fn weakest_joker(&self) -> Option<(usize, f64)> {
        let jokers = self.state["jokers"].as_array()?;
        jokers
            .iter()
            .enumerate()
            .filter(|(_, j)| {
                j["edition"]["id"] != "transparent"
                    && !j["stickers"]
                        .as_array()
                        .is_some_and(|s| s.iter().any(|s| s["id"] == "welded"))
            })
            .filter_map(|(i, j)| Some((i, *self.worth.get(j["id"].as_str()?)?)))
            .min_by(|a, b| a.1.total_cmp(&b.1))
    }

    /// The hand type a theme (offer or pack item) levels up.
    fn theme_hand(item: &Value) -> Option<Value> {
        if item["kind"] != "theme" {
            return None;
        }
        let theme: Theme = serde_json::from_value(item["id"].clone()).ok()?;
        serde_json::to_value(theme.hand()).ok()
    }

    /// The two hand types the bot played most this game.
    fn main_hands(&self) -> Vec<Value> {
        let mut hands = self.state["hands"].as_array().cloned().unwrap_or_default();
        hands.retain(|h| h["played"].as_u64().unwrap_or(0) > 0);
        hands.sort_by_key(|h| std::cmp::Reverse(h["played"].as_u64()));
        hands
            .into_iter()
            .take(2)
            .map(|h| h["kind"].clone())
            .collect()
    }

    /// `n` distinct random hand indices.
    fn random_cards(&mut self, n: usize) -> Vec<usize> {
        let mut all: Vec<usize> = (0..self.len("hand")).collect();
        self.rng.shuffle(&mut all);
        all.truncate(n);
        all
    }

    /// The hand cards a consumable should work on, or None when it should
    /// wait (or never be used): enhancements and seals on the cards worth
    /// most, destruction on those worth least, suits towards the deck's main
    /// suit; nothing that destroys jokers while there are several.
    fn targets(&mut self, item: &Value) -> Option<Vec<usize>> {
        if self.unwanted(item) {
            return None;
        }
        let hand = self.state["hand"].as_array().cloned().unwrap_or_default();
        let max = item["max_cards"].as_u64().unwrap_or(0) as usize;
        let min = item["min_cards"].as_u64().unwrap_or(0) as usize;
        let worth = |i: usize| {
            let c = &hand[i];
            Self::card_chips(c)
                + if c["enhancement"].is_null() {
                    0.0
                } else {
                    20.0
                }
        };
        let mut best: Vec<usize> = (0..hand.len()).collect();
        best.sort_by(|&a, &b| worth(b).total_cmp(&worth(a)));
        let mut worst = best.clone();
        worst.reverse();
        let id = item["id"].as_str().unwrap_or("");
        let take = |order: &[usize], n: usize| order.iter().take(n).copied().collect::<Vec<_>>();
        let cards = match id {
            "leveraged_buyout" if self.money() > 5 => return None,
            "rm_rf" | "strip" => take(&worst, max),
            "cp_f" => {
                let (&bad, &good) = (worst.first()?, best.first()?);
                if bad == good {
                    return None;
                }
                vec![bad, good]
            }
            id if id.starts_with("mv_") => {
                let suit = &id[3..];
                let others: Vec<usize> = worst
                    .iter()
                    .copied()
                    .filter(|&i| hand[i]["suit"] != suit)
                    .collect();
                take(&others, max)
            }
            _ => take(&best, max),
        };
        (cards.len() >= min).then_some(cards)
    }

    /// The suit the deck has most cards of.
    fn main_suit(&self) -> Option<String> {
        let mut counts: BTreeMap<String, usize> = BTreeMap::new();
        for card in self.state["deck"].as_array().into_iter().flatten() {
            if let Some(s) = card["suit"].as_str() {
                *counts.entry(s.to_string()).or_default() += 1;
            }
        }
        counts.into_iter().max_by_key(|c| c.1).map(|c| c.0)
    }

    /// Whether the bot will never use this consumable: it would destroy
    /// jokers, or turn cards to a suit the deck is short of.
    fn unwanted(&self, item: &Value) -> bool {
        let id = item["id"].as_str().unwrap_or("");
        let suit = id.strip_prefix("mv_");
        (matches!(id, "merger" | "restructuring") && self.len("jokers") > 1)
            || suit.is_some_and(|s| self.main_suit().is_some_and(|m| m != s))
    }

    /// Uses what can be used from the clipboard (themes right away, commands
    /// on chosen cards during a blind).
    fn use_consumables(&mut self) {
        let mut index = self.len("consumables");
        while index > 0 {
            index -= 1;
            let c = &self.state["consumables"][index];
            let min = c["min_cards"].as_u64().unwrap_or(0) as usize;
            let needs_hand = c["needs_hand"] == true;
            if needs_hand && self.phase() != "playing" {
                continue;
            }
            let c = c.clone();
            let Some(cards) = (if needs_hand || min > 0 {
                self.targets(&c)
            } else {
                Some(Vec::new())
            }) else {
                continue;
            };
            self.probe(json!({"cmd": "use_consumable", "index": index, "cards": cards}));
            if self.phase() != "playing" && self.phase() != "shop" && self.phase() != "blind_select"
            {
                return;
            }
        }
    }

    fn play_blind(&mut self) {
        if self.chaos && self.rng.chance(6) {
            self.send(json!({"cmd": "debug", "enhance_hand": true}));
        }
        if self.rng.chance(8) {
            let by = if self.rng.chance(2) { "rank" } else { "suit" };
            self.send(json!({"cmd": "sort_hand", "by": by}));
        }
        if self.rng.chance(8) && self.len("hand") > 1 {
            let n = self.len("hand") as u64;
            let (from, to) = (self.rng.below(n), self.rng.below(n));
            self.send(json!({"cmd": "move_card", "from": from, "to": to}));
        }
        self.use_consumables();
        if self.phase() != "playing" {
            return;
        }
        let meeting =
            self.state["boss_active"] == true && self.state["boss"]["id"] == "mandatory_meeting";
        let sizes: &[usize] = if meeting { &[5] } else { &[1, 2, 3, 4, 5] };
        let Some((cards, scoring, estimate)) = self.best_play(sizes) else {
            // Everything face down: play blind.
            let n = 5.min(self.len("hand"));
            let cards = self.random_cards(n);
            self.send(json!({"cmd": "play", "cards": cards}));
            return;
        };
        let target = self.state["target"].as_f64().unwrap_or(f64::INFINITY);
        let score = self.state["score"].as_f64().unwrap_or(0.0);
        let hands = self.state["hands_left"].as_f64().unwrap_or(1.0).max(1.0);
        let discards = self.state["discards_left"].as_u64().unwrap_or(0);
        if discards > 0 && estimate < (target - score) / hands {
            // Discard when the draws promise more than the play at hand.
            if let Some((spare, promise)) = self.discard_plan(&scoring) {
                let command = if promise > estimate {
                    json!({"cmd": "discard", "cards": spare})
                } else {
                    json!({"cmd": "play", "cards": cards})
                };
                self.send(command);
                return;
            }
            let spare = self.discard_choice(&scoring);
            if !spare.is_empty() {
                self.send(json!({"cmd": "discard", "cards": spare}));
                return;
            }
        }
        self.send(json!({"cmd": "play", "cards": cards}));
    }

    /// Picks from an open pack until it closes.
    fn open_pack(&mut self) {
        for _ in 0..10 {
            if self.phase() != "pack" {
                return;
            }
            let choices = self.state["opened"]["choices"]
                .as_array()
                .cloned()
                .unwrap_or_default();
            // A theme for a main hand first, then the joker that adds most
            // to the recent hands, with room for it.
            let mains = self.main_hands();
            let room = self.len("jokers") < self.state["max_jokers"].as_u64().unwrap_or(0) as usize;
            let jokers = choices.iter().any(|c| c["kind"] == "joker");
            let base = if jokers && room {
                self.bench_yield(self.lineup())
            } else {
                (0.0, 0.0)
            };
            let rank: Vec<f64> = choices
                .iter()
                .map(|item| {
                    if Self::theme_hand(item).is_some_and(|h| mains.contains(&h)) {
                        2.0
                    } else if item["kind"] == "joker" && room {
                        1.0 + self.gain_of(item, None, base)
                    } else {
                        0.0
                    }
                })
                .collect();
            let mut order: Vec<usize> = (0..choices.len()).collect();
            order.sort_by(|&a, &b| rank[b].total_cmp(&rank[a]));
            let mut picked = false;
            for choice in order {
                let item = &choices[choice];
                let min = item["min_cards"].as_u64().unwrap_or(0) as usize;
                let cards = if item["needs_hand"] == true || min > 0 {
                    match self.targets(item) {
                        Some(cards) => cards,
                        None => continue,
                    }
                } else {
                    Vec::new()
                };
                let r = self.probe(json!({"cmd": "pick", "choice": choice, "cards": cards}));
                if r["event"] != "error" {
                    picked = true;
                    break;
                }
            }
            if !picked {
                self.send(json!({"cmd": "skip_pack"}));
            }
        }
    }

    fn shop(&mut self) {
        if self.chaos {
            let money = self.money() + 40;
            let room = self.len("jokers") < self.state["max_jokers"].as_u64().unwrap_or(0) as usize;
            self.send(json!({"cmd": "debug", "money": money, "random_joker": room}));
            let clipboard = self.state["consumable_slots"].as_u64().unwrap_or(0) as usize;
            if self.len("consumables") < clipboard {
                if self.rng.chance(3) {
                    self.send(json!({"cmd": "debug", "random_oligarchy": true}));
                } else if self.rng.chance(2) {
                    self.send(json!({"cmd": "debug", "random_command": true}));
                }
            }
        }
        self.use_consumables();
        self.weigh_jokers();
        // What the bot won't use makes room in the clipboard.
        for index in (0..self.len("consumables")).rev() {
            if self.unwanted(&self.state["consumables"][index]) {
                self.send(json!({"cmd": "sell_consumable", "index": index}));
            }
        }
        let mut rerolls = 0;
        loop {
            // Jokers first, the one that adds most to the recent hands (in
            // place of the weakest when the row is full); the rest only with
            // money to spare above the reserve.
            let offers = self.state["shop"].as_array().cloned().unwrap_or_default();
            let jokers = self.len("jokers");
            let slots = self.state["max_jokers"].as_u64().unwrap_or(0) as usize;
            let clipboard = self.len("consumables");
            let clip_slots = self.state["consumable_slots"].as_u64().unwrap_or(0) as usize;
            let reserve = self.reserve();
            let spare = |o: &Value| self.money() - o["price"].as_i64().unwrap_or(0) >= reserve;
            let weakest = self.weakest_joker();
            let base = self.bench_yield(self.lineup());
            let joker = offers
                .iter()
                .enumerate()
                .filter(|(_, o)| {
                    o["kind"] == "joker" && self.money() >= o["price"].as_i64().unwrap_or(0)
                })
                .filter_map(|(i, o)| {
                    let room = jokers < slots || o["edition"]["id"] == "transparent";
                    let instead = if room { None } else { Some(weakest?.0) };
                    let gain = self.gain_of(o, instead, base);
                    let enough = if spare(o) {
                        // A joker that scores nothing yet (money, rules) still
                        // fills a free slot when money is no object.
                        if room {
                            gain >= GAIN_FREE || gain == 0.0
                        } else {
                            gain >= GAIN_SWAP
                        }
                    } else {
                        gain >= GAIN_SPLURGE
                    };
                    enough.then_some((i, instead, gain))
                })
                .max_by(|a, b| a.2.total_cmp(&b.2));
            let other = offers.iter().position(|o| {
                let fits = match o["kind"].as_str() {
                    Some("joker") => false,
                    Some("card") => true,
                    _ => clipboard < clip_slots,
                };
                fits && spare(o)
            });
            if let Some((offer, instead, _)) = joker {
                if let Some(index) = instead {
                    if let Some(id) = self.state["jokers"][index]["id"].as_str() {
                        self.worth.remove(id);
                    }
                    self.send(json!({"cmd": "sell", "joker": index}));
                    // A joker may leave another in its place when sold.
                    if self.len("jokers") >= self.state["max_jokers"].as_u64().unwrap_or(0) as usize
                    {
                        break;
                    }
                }
                self.send(json!({"cmd": "buy", "offer": offer}));
                continue;
            }
            // Then themes for the hands the bot plays most, whatever they cost.
            let mains = self.main_hands();
            let theme = offers.iter().position(|o| {
                Self::theme_hand(o).is_some_and(|hand| mains.contains(&hand))
                    && self.money() >= o["price"].as_i64().unwrap_or(0)
            });
            if let Some(offer) = theme {
                self.send(json!({"cmd": "buy_and_use", "offer": offer}));
                continue;
            }
            if let Some(offer) = other {
                self.send(json!({"cmd": "buy", "offer": offer}));
                self.use_consumables();
                continue;
            }
            // Clipboard full: themes and commands that need no hand are used at once.
            let now = offers.iter().position(|o| {
                matches!(o["kind"].as_str(), Some("theme" | "command"))
                    && o["needs_hand"] == false
                    && spare(o)
            });
            if let Some(offer) = now {
                let r = self.probe(json!({"cmd": "buy_and_use", "offer": offer}));
                if r["event"] != "error" {
                    continue;
                }
            }
            // Reroll for jokers while the row has room, or a weak joker.
            let weak = weakest.is_some_and(|(_, worth)| worth < WEAK);
            let price = self.state["reroll_cost"].as_i64().unwrap_or(99);
            if rerolls < 3 && (jokers < slots || weak) && self.money() - price >= reserve.max(4) {
                rerolls += 1;
                self.send(json!({"cmd": "reroll"}));
                continue;
            }
            break;
        }
        for i in (0..self.len("vouchers_for_sale")).rev() {
            let price = self.state["vouchers_for_sale"][i]["price"]
                .as_i64()
                .unwrap_or(99);
            if self.money() - price >= self.reserve() {
                self.send(json!({"cmd": "buy_voucher", "index": i}));
            }
        }
        for i in (0..self.len("packs")).rev() {
            let price = self.state["packs"][i]["price"].as_i64().unwrap_or(99);
            if i < self.len("packs") && self.money() - price >= self.reserve() && self.rng.chance(2)
            {
                self.send(json!({"cmd": "buy_pack", "pack": i}));
                self.open_pack();
            }
        }
        self.order_jokers();
        self.send(json!({"cmd": "next_blind"}));
    }

    fn play(mut self, deck: Option<&str>) -> Outcome {
        let seed = self.out.seed;
        // Every level in turn; a new profile only opens the first.
        let stakes = omatro_engine::stake::Stake::ALL;
        let chosen = STAKE.lock().ok().and_then(|s| *s);
        let stake = if let Some(stake) = chosen {
            stake
        } else if with_profile() {
            stakes[0]
        } else {
            stakes[(seed as usize / 16) % stakes.len()]
        };
        self.out.stake = stake.name().to_string();
        self.send(json!({"cmd": "new_game", "seed": seed, "deck": deck, "stake": stake}));
        while self.out.steps < MAX_STEPS {
            match self.phase() {
                "blind_select" => {
                    let boss = self.state["blind"] == "boss";
                    // Some skips, for the badges' sake.
                    if !boss && self.rng.chance(10) {
                        self.send(json!({"cmd": "skip_blind"}));
                    } else {
                        let reroll = self.state["boss_reroll_cost"].as_i64();
                        if boss && reroll.is_some_and(|c| self.money() >= c) && self.rng.chance(3) {
                            self.send(json!({"cmd": "reroll_boss"}));
                        }
                        self.send(json!({"cmd": "select_blind"}));
                    }
                }
                "playing" => self.play_blind(),
                "won" => {
                    if self.state["victory"] == true {
                        self.out.won = true;
                        if !self.endless {
                            break;
                        }
                    }
                    if self.endless && self.state["ante"].as_u64() >= Some(ENDLESS_LIMIT) {
                        break;
                    }
                    self.send(json!({"cmd": "cash_out"}));
                }
                "shop" => self.shop(),
                "pack" => self.open_pack(),
                // Endless mode ran out of numbers.
                "finished" => break,
                "lost" => {
                    if self.state["blind"] == "boss" {
                        self.out.lost_to = self.state["boss"]["id"].as_str().map(String::from);
                    }
                    break;
                }
                other => {
                    self.out.violations.push(format!("unknown phase {other:?}"));
                    break;
                }
            }
        }
        self.out.stuck = self.out.steps >= MAX_STEPS;
        self.out.ante = self.state["ante"].as_u64().unwrap_or(0);
        self.out.jokers = self.state["jokers"]
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(|j| j["id"].as_str().map(String::from))
            .collect();
        self.out
    }
}

/// Plays one game; a panic becomes a violation.
fn run_game(seed: u64, deck: Option<String>, endless: bool, chaos: bool, save: bool) -> Outcome {
    let label = deck.clone().unwrap_or_else(|| "plain".into());
    let save = save.then(|| {
        std::env::temp_dir()
            .join(format!("omatro-bot-{}", std::process::id()))
            .join(format!("{seed}.json"))
    });
    let result = panic::catch_unwind(AssertUnwindSafe(|| {
        let bot = Bot {
            session: new_session(chaos, &save),
            save: save.clone(),
            rng: Rng::stream(seed, "bot"),
            draws: Rng::stream(seed, "bot draws"),
            state: Value::Null,
            worth: BTreeMap::new(),
            bench: Vec::new(),
            yields: RefCell::new(BTreeMap::new()),
            endless,
            chaos,
            out: Outcome {
                seed,
                deck: label.clone(),
                ..Outcome::default()
            },
        };
        bot.play(deck.as_deref())
    }));
    if let Some(path) = &save {
        let _ = std::fs::remove_file(path);
    }
    result.unwrap_or_else(|_| Outcome {
        seed,
        deck: label,
        violations: vec![format!(
            "PANIC: {}",
            PANIC_AT.lock().map(|s| s.clone()).unwrap_or_default()
        )],
        ..Outcome::default()
    })
}

fn percent(part: usize, whole: usize) -> String {
    format!("{:.0}%", 100.0 * part as f64 / whole.max(1) as f64)
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let endless = args.iter().any(|a| a == "--endless");
    let chaos = args.iter().any(|a| a == "--chaos");
    let save = args.iter().any(|a| a == "--save");
    let lang = args
        .iter()
        .position(|a| a == "--lang")
        .and_then(|i| args.get(i + 1))
        .cloned();
    if let (Some(lang), Ok(mut l)) = (&lang, LANG.lock()) {
        *l = lang.clone();
    }
    if args.iter().any(|a| a == "--profile") {
        PROFILE.store(true, std::sync::atomic::Ordering::Relaxed);
    }
    if let Some(id) = args
        .iter()
        .position(|a| a == "--stake")
        .and_then(|i| args.get(i + 1))
    {
        match serde_json::from_value(json!(id)) {
            Ok(stake) => {
                if let Ok(mut s) = STAKE.lock() {
                    *s = Some(stake);
                }
            }
            Err(_) => {
                let ids: Vec<String> = omatro_engine::stake::Stake::ALL
                    .iter()
                    .filter_map(|s| serde_json::to_value(s).ok())
                    .filter_map(|v| v.as_str().map(String::from))
                    .collect();
                eprintln!("unknown level {id:?}, one of: {}", ids.join(", "));
                std::process::exit(2);
            }
        }
    }
    if args.iter().any(|a| a == "--trace") {
        TRACE.store(true, std::sync::atomic::Ordering::Relaxed);
    }
    if chaos {
        // SAFETY: set before any thread starts.
        unsafe { std::env::set_var("OMATRO_DEBUG", "1") };
        unsafe { std::env::remove_var("OMATRO_JOKERS") };
    }
    let numbers: Vec<u64> = args.iter().filter_map(|a| a.parse().ok()).collect();
    let games = numbers.first().copied().unwrap_or(200);
    let first = numbers.get(1).copied().unwrap_or(1);

    panic::set_hook(Box::new(|info| {
        if let Ok(mut at) = PANIC_AT.lock() {
            *at = info.to_string();
        }
    }));

    // A new profile has its hidden decks locked.
    let decks: Vec<Option<String>> = {
        let mut session = new_session(false, &None);
        let r = serde_json::to_value(session.handle(r#"{"cmd":"decks"}"#)).unwrap();
        std::iter::once(None)
            .chain(
                r["decks"]
                    .as_array()
                    .into_iter()
                    .flatten()
                    .filter(|d| d["achievement"].is_null())
                    .filter_map(|d| d["id"].as_str().map(|s| Some(s.to_string()))),
            )
            .collect()
    };

    let start = Instant::now();
    let threads = std::thread::available_parallelism().map_or(4, |n| n.get());
    let seeds: Vec<u64> = (first..first + games).collect();
    let mut misses = std::collections::BTreeSet::new();
    let outcomes: Vec<Outcome> = std::thread::scope(|scope| {
        let handles: Vec<_> = (0..threads)
            .map(|t| {
                let seeds = &seeds;
                let decks = &decks;
                scope.spawn(move || {
                    omatro_engine::i18n::record_misses();
                    let outcomes: Vec<Outcome> = seeds
                        .iter()
                        .skip(t)
                        .step_by(threads)
                        .map(|&seed| {
                            let deck = decks[(seed as usize) % decks.len()].clone();
                            run_game(seed, deck, endless, chaos, save)
                        })
                        .collect();
                    (outcomes, omatro_engine::i18n::take_misses())
                })
            })
            .collect();
        let mut outcomes = Vec::new();
        for h in handles {
            let (o, m) = h.join().unwrap();
            outcomes.extend(o);
            misses.extend(m);
        }
        outcomes
    });

    let n = outcomes.len();
    let wins = outcomes.iter().filter(|o| o.won).count();
    let steps: usize = outcomes.iter().map(|o| o.steps).sum();
    println!(
        "{n} games in {:.1}s ({steps} commands), won {wins} ({}), average ante {:.2}",
        start.elapsed().as_secs_f64(),
        percent(wins, n),
        outcomes.iter().map(|o| o.ante as f64).sum::<f64>() / n.max(1) as f64
    );

    let mut antes: BTreeMap<u64, usize> = BTreeMap::new();
    for o in &outcomes {
        *antes.entry(o.ante).or_default() += 1;
    }
    println!("\nAnte reached:");
    for (ante, count) in &antes {
        println!(
            "  {ante:>2}  {count:>5}  {}",
            "#".repeat((60 * count / n.max(1)).max(1))
        );
    }

    println!("\nDecks (games, wins):");
    let mut per_deck: BTreeMap<&str, (usize, usize, u64)> = BTreeMap::new();
    for o in &outcomes {
        let e = per_deck.entry(&o.deck).or_default();
        e.0 += 1;
        e.1 += usize::from(o.won);
        e.2 += o.ante;
    }
    for (deck, (games, wins, antes)) in &per_deck {
        println!(
            "  {deck:<18} {games:>4} games  {:>4} won  ante {:.1}",
            percent(*wins, *games),
            *antes as f64 / *games as f64
        );
    }

    println!("\nDifficulty levels (games, wins):");
    for stake in omatro_engine::stake::Stake::ALL {
        let games: Vec<&Outcome> = outcomes
            .iter()
            .filter(|o| o.stake == stake.name())
            .collect();
        if !games.is_empty() {
            let won = games.iter().filter(|o| o.won).count();
            println!(
                "  {:<14} {:>4} games  {:>4} won  ante {:.1}",
                stake.name(),
                games.len(),
                percent(won, games.len()),
                games.iter().map(|o| o.ante as f64).sum::<f64>() / games.len() as f64
            );
        }
    }

    let mut bosses: BTreeMap<&str, usize> = BTreeMap::new();
    for o in &outcomes {
        if let Some(boss) = &o.lost_to {
            *bosses.entry(boss).or_default() += 1;
        }
    }
    let mut bosses: Vec<_> = bosses.into_iter().collect();
    bosses.sort_by_key(|b| std::cmp::Reverse(b.1));
    println!("\nGames lost at a boss blind:");
    for (boss, count) in bosses.iter().take(10) {
        println!("  {boss:<22} {count:>4}");
    }

    let mut per_joker: BTreeMap<&str, (usize, u64)> = BTreeMap::new();
    for o in &outcomes {
        for joker in o.jokers.iter().collect::<HashSet<_>>() {
            let e = per_joker.entry(joker).or_default();
            e.0 += 1;
            e.1 += o.ante;
        }
    }
    let mut jokers: Vec<_> = per_joker
        .iter()
        .filter(|(_, (games, _))| *games >= 5)
        .map(|(j, (games, antes))| (*j, *games, *antes as f64 / *games as f64))
        .collect();
    jokers.sort_by(|a, b| b.2.total_cmp(&a.2));
    println!("\nJokers held at the end (at least 5 games), by average ante reached:");
    for (joker, games, ante) in jokers.iter().take(10) {
        println!("  top     {joker:<24} {games:>4} games  ante {ante:.1}");
    }
    for (joker, games, ante) in jokers.iter().rev().take(10).rev() {
        println!("  bottom  {joker:<24} {games:>4} games  ante {ante:.1}");
    }
    let never = omatro_engine::joker::Joker::ALL
        .iter()
        .filter_map(|j| serde_json::to_value(j).ok())
        .filter_map(|v| v.as_str().map(String::from))
        .filter(|id| !per_joker.contains_key(id.as_str()))
        .collect::<Vec<_>>();
    println!("  never held at the end: {}", never.join(", "));

    if with_profile() {
        let mut done: BTreeMap<&str, usize> = BTreeMap::new();
        for o in &outcomes {
            for a in &o.achievements {
                *done.entry(a).or_default() += 1;
            }
        }
        println!("\nAchievements (games where done):");
        for a in omatro_engine::achievement::Achievement::ALL {
            let count = done.get(a.name()).copied().unwrap_or(0);
            println!("  {:<26} {count:>5}", a.name());
        }
    }

    let mut errors: BTreeMap<(String, String), (usize, u64)> = BTreeMap::new();
    for o in &outcomes {
        for e in &o.errors {
            errors.entry(e.clone()).or_insert((0, o.seed)).0 += 1;
        }
    }
    println!("\nRefused commands (the bot thought they were fine):");
    for ((cmd, message), (count, seed)) in &errors {
        println!("  {count:>6}  {cmd:<14} {message}   (first: seed {seed})");
    }

    // Problems grouped by kind (numbers left out), with the games they hit.
    let mut problems: BTreeMap<String, (Vec<u64>, String)> = BTreeMap::new();
    for o in &outcomes {
        let stuck = o.stuck.then(|| format!("stuck after {MAX_STEPS} commands"));
        for v in o.violations.iter().cloned().chain(stuck) {
            let kind: String = v.chars().filter(|c| !c.is_ascii_digit()).collect();
            let entry = problems
                .entry(kind)
                .or_insert_with(|| (Vec::new(), v.clone()));
            if !entry.0.contains(&o.seed) {
                entry.0.push(o.seed);
            }
        }
    }
    println!("\nProblems (games hit, first example):");
    for (seeds, example) in problems.values() {
        let shown: Vec<String> = seeds.iter().take(5).map(u64::to_string).collect();
        println!(
            "  {:>5}  {example}   (seeds {})",
            seeds.len(),
            shown.join(", ")
        );
    }
    if problems.is_empty() {
        println!("  none");
    }

    if let Some(lang) = &lang {
        println!("\nUntranslated into {lang}: {}", misses.len());
        for text in &misses {
            println!("  {text}");
        }
    }
}
