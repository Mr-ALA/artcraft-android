//! Multi-touch gesture recognizer for Android (shared by every ArtCraft app):
//! - 2-finger drag: pan / scroll (full mode only; craft-libs apps pan themselves).
//! - 2-finger tap: Undo (Ctrl+Z).  2-finger double-tap: fit / reset zoom (Ctrl+0).
//! - 3-finger tap: Redo (Ctrl+Shift+Z).
//! - 3-finger quick swipe left / right: Undo / Redo.
//! - 3-finger quick swipe up: toggle immersive fullscreen + F11.
//! - 3-finger hold + drag: middle-button drag (3D orbit / canvas pan).
//! - 4-finger tap: toggle immersive fullscreen + F11.
//! - Right-click: 1-finger long-press (~450 ms, no movement) or 1 finger held + 2nd finger tap.
//! - Pinch protection: suppresses tool strokes while 2+ fingers are down (full mode only).

use egui::{Event, Key, Modifiers, PointerButton, Pos2, TouchPhase, Vec2};
use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant};

const LONG_PRESS: Duration = Duration::from_millis(450);
const HOLD_TAP_MIN_HOLD: Duration = Duration::from_millis(180);
const THREE_DRAG_HOLD: Duration = Duration::from_millis(380);
const FLICK_MAX: Duration = Duration::from_millis(380);
const FLICK_MIN_DIST: f32 = 90.0;
const DOUBLE_TAP_WINDOW: Duration = Duration::from_millis(450);
/// Off-screen release point so cancelling a stale primary press never clicks any widget.
const CANCEL_POS: Pos2 = Pos2::new(-10000.0, -10000.0);

struct Finger {
    start_pos: Pos2,
    last_pos: Pos2,
    start: Instant,
}

#[derive(Default)]
struct State {
    fingers: HashMap<u64, Finger>,
    seq_start: Option<Instant>,
    max_fingers: usize,
    moved: bool,
    was_multi: bool,
    prev_mid: Option<Pos2>,
    primary_down_sent: bool,
    /// A right-click or 3-finger flick already fired in this sequence: swallow primary/taps.
    long_fired: bool,
    /// A second finger landed while the first was held still: its tap is a right-click.
    hold_tap: bool,
    hold_pos: Pos2,
    three_start: Option<Instant>,
    three_start_c: Pos2,
    three_last_c: Pos2,
    middle_down: bool,
    last_two_tap: Option<Instant>,
}

impl State {
    fn reset_sequence(&mut self) {
        self.seq_start = None;
        self.max_fingers = 0;
        self.moved = false;
        self.was_multi = false;
        self.prev_mid = None;
        self.long_fired = false;
        self.hold_tap = false;
        self.three_start = None;
    }
}

static STATE: Mutex<Option<State>> = Mutex::new(None);
static FULLSCREEN_TOGGLE: AtomicBool = AtomicBool::new(false);

/// Returns `true` once after a 4-finger tap requested toggling Android immersive fullscreen.
#[allow(dead_code)]
pub fn take_fullscreen_toggle() -> bool {
    FULLSCREEN_TOGGLE.swap(false, Ordering::AcqRel)
}

fn centroid(fingers: &HashMap<u64, Finger>) -> Pos2 {
    let n = fingers.len().max(1) as f32;
    let (mut x, mut y) = (0.0f32, 0.0f32);
    for f in fingers.values() {
        x += f.last_pos.x;
        y += f.last_pos.y;
    }
    Pos2::new(x / n, y / n)
}

fn push_key(out: &mut Vec<Event>, key: Key, ctrl: bool, shift: bool) {
    let modifiers = Modifiers { alt: false, ctrl, shift, mac_cmd: false, command: ctrl };
    out.push(Event::Key { key, physical_key: Some(key), pressed: true, repeat: false, modifiers });
    out.push(Event::Key { key, physical_key: Some(key), pressed: false, repeat: false, modifiers });
}

fn push_button(out: &mut Vec<Event>, pos: Pos2, button: PointerButton, pressed: bool) {
    out.push(Event::PointerButton { pos, button, pressed, modifiers: Modifiers::NONE });
}

/// Processes raw input with the full recognizer: also pans (2-finger drag), suppresses tool
/// strokes during multi-touch and turns a 3-finger hold + drag into a middle-button drag.
pub fn process_raw_input(ctx: &egui::Context, raw: &mut egui::RawInput) {
    process(ctx, raw, true);
}

/// Lightweight variant for `craft-libs` apps that already handle 2-finger pinch/pan/zoom
/// themselves: taps, right-click, 3-finger swipe/drag and 4-finger tap without injecting
/// `MouseWheel` events or suppressing normal 2-finger multi-touch.
pub fn process_taps_only(ctx: &egui::Context, raw: &mut egui::RawInput) {
    process(ctx, raw, false);
}

fn process(ctx: &egui::Context, raw: &mut egui::RawInput, full: bool) {
    static INIT: OnceLock<()> = OnceLock::new();
    INIT.get_or_init(|| ());
    let mut guard = match STATE.lock() {
        Ok(g) => g,
        Err(e) => e.into_inner(),
    };
    let st = guard.get_or_insert_with(Default::default);
    let now = Instant::now();
    let slop: f32 = if full { 24.0 } else { 15.0 };
    let tap_max = if full { Duration::from_millis(350) } else { Duration::from_millis(280) };

    let mut out: Vec<Event> = Vec::new();
    let mut trigger_tap: Option<usize> = None;
    let mut pan_delta: Option<Vec2> = None;
    let mut pending_right_click: Option<Pos2> = None;
    let mut suppress_primary = st.hold_tap || st.long_fired || st.middle_down;
    let mut multi_active = full && (st.fingers.len() >= 2 || st.was_multi);

    for event in &raw.events {
        let Event::Touch { id, phase, pos, .. } = event else { continue };
        let (key, phase, pos) = (id.0, *phase, *pos);
        match phase {
            TouchPhase::Start => {
                if st.fingers.is_empty() {
                    st.reset_sequence();
                    st.seq_start = Some(now);
                    st.max_fingers = 1;
                } else {
                    // A second finger landing next to a finger held still is a right-click tap.
                    if st.fingers.len() == 1 && !st.moved && !st.long_fired {
                        if let Some(first) = st.fingers.values().next() {
                            if now.duration_since(first.start) >= HOLD_TAP_MIN_HOLD
                                && first.start_pos.distance(first.last_pos) <= slop
                            {
                                st.hold_tap = true;
                                st.hold_pos = first.last_pos;
                                suppress_primary = true;
                            }
                        }
                    }
                    st.max_fingers = st.max_fingers.max(st.fingers.len() + 1);
                    st.was_multi = true;
                    if full {
                        multi_active = true;
                    }
                }
                st.fingers.insert(key, Finger { start_pos: pos, last_pos: pos, start: now });
                match st.fingers.len() {
                    2 => st.prev_mid = Some(centroid(&st.fingers)),
                    3 => {
                        st.prev_mid = None;
                        st.hold_tap = false;
                        let c = centroid(&st.fingers);
                        st.three_start = Some(now);
                        st.three_start_c = c;
                        st.three_last_c = c;
                    }
                    n if n > 3 => st.prev_mid = None,
                    _ => {}
                }
            }
            TouchPhase::Move => {
                if let Some(f) = st.fingers.get_mut(&key) {
                    f.last_pos = pos;
                    if f.start_pos.distance(pos) > slop {
                        st.moved = true;
                    }
                }
                match st.fingers.len() {
                    2 if !st.hold_tap => {
                        let mid = centroid(&st.fingers);
                        if let Some(prev) = st.prev_mid {
                            let d = mid - prev;
                            if d.length_sq() > 0.25 {
                                pan_delta = Some(d);
                            }
                        }
                        st.prev_mid = Some(mid);
                    }
                    3 => {
                        st.three_last_c = centroid(&st.fingers);
                        if st.middle_down {
                            out.push(Event::PointerMoved(st.three_last_c));
                        }
                    }
                    _ => {}
                }
            }
            TouchPhase::End | TouchPhase::Cancel => {
                let before = st.fingers.len();
                let removed = st.fingers.remove(&key);
                let cancelled = phase == TouchPhase::Cancel;
                let mut quick = false;
                if let Some(f) = removed {
                    let travelled = f.start_pos.distance(pos);
                    if travelled > slop {
                        st.moved = true;
                    }
                    quick = travelled <= slop && now.duration_since(f.start) <= tap_max;
                }
                // Hold + tap: the tapping finger lifted while the held one still waits.
                if !cancelled && st.hold_tap && !st.long_fired && st.fingers.len() == 1 && st.max_fingers == 2 && quick {
                    if let Some(held) = st.fingers.values().next() {
                        if held.start_pos.distance(held.last_pos) <= slop {
                            pending_right_click = Some(st.hold_pos);
                            suppress_primary = true;
                        }
                    }
                }
                // Dropping out of a 3-finger sequence: quick flick = undo/redo, drag = release.
                if before == 3 {
                    if st.middle_down {
                        push_button(&mut out, st.three_last_c, PointerButton::Middle, false);
                        st.middle_down = false;
                    } else if !cancelled {
                        if let Some(t0) = st.three_start {
                            let d = st.three_last_c - st.three_start_c;
                            if now.duration_since(t0) <= FLICK_MAX {
                                if d.x.abs() >= FLICK_MIN_DIST && d.x.abs() > 2.0 * d.y.abs() {
                                    // Left = Undo, right = Redo.
                                    push_key(&mut out, Key::Z, true, d.x > 0.0);
                                    st.long_fired = true; // swallow tap/other triggers for this sequence
                                    suppress_primary = true;
                                } else if d.y <= -FLICK_MIN_DIST && d.y.abs() > 2.0 * d.x.abs() {
                                    // Up = Toggle fullscreen.
                                    FULLSCREEN_TOGGLE.store(true, Ordering::Release);
                                    push_key(&mut out, Key::F11, false, false);
                                    st.long_fired = true;
                                    suppress_primary = true;
                                }
                            }
                        }
                    }
                    st.three_start = None;
                }
                if st.fingers.len() < 2 {
                    st.prev_mid = None;
                }
                if st.fingers.is_empty() {
                    let dur = st.seq_start.map(|t| now.duration_since(t)).unwrap_or(Duration::from_secs(1));
                    if !cancelled
                        && !st.moved
                        && !st.hold_tap
                        && !st.long_fired
                        && dur <= tap_max
                        && st.max_fingers >= 2
                    {
                        trigger_tap = Some(st.max_fingers);
                    }
                    if st.middle_down {
                        push_button(&mut out, st.three_last_c, PointerButton::Middle, false);
                        st.middle_down = false;
                    }
                    st.reset_sequence();
                }
            }
        }
    }

    // Long-press: one finger held still without moving.
    if pending_right_click.is_none() && !st.long_fired && !st.was_multi && st.fingers.len() == 1 && !st.moved {
        if let Some(f) = st.fingers.values().next() {
            if now.duration_since(f.start) >= LONG_PRESS && f.start_pos.distance(f.last_pos) <= slop {
                pending_right_click = Some(f.last_pos);
                suppress_primary = true;
            }
        }
    }

    // Release middle button if a 4th finger lands while orbiting/panning.
    if st.middle_down && st.fingers.len() != 3 {
        push_button(&mut out, st.three_last_c, PointerButton::Middle, false);
        st.middle_down = false;
    }

    // Pointer suppression:
    // - In full mode during multi-touch, suppress all pointer button events (pinch protection).
    // - In BOTH modes during hold+tap, long-press right-click, or 3-finger middle-drag, suppress
    //   primary button events and cancel any active primary press off-screen so craft-libs apps
    //   never emit a stray click or immediately dismiss the opened context menu.
    if multi_active {
        raw.events.retain(|e| !matches!(e, Event::PointerButton { .. }));
        if st.primary_down_sent {
            push_button(&mut out, CANCEL_POS, PointerButton::Primary, false);
            st.primary_down_sent = false;
        }
        if let Some(mid) = st.prev_mid {
            out.push(Event::PointerMoved(mid));
        }
    } else if suppress_primary {
        raw.events.retain(|e| !matches!(e, Event::PointerButton { button: PointerButton::Primary, .. }));
        if st.primary_down_sent {
            push_button(&mut out, CANCEL_POS, PointerButton::Primary, false);
            st.primary_down_sent = false;
        }
    } else {
        for e in &raw.events {
            if let Event::PointerButton { button: PointerButton::Primary, pressed, .. } = e {
                st.primary_down_sent = *pressed;
            }
        }
    }

    if let Some(pos) = pending_right_click {
        if st.primary_down_sent {
            push_button(&mut out, CANCEL_POS, PointerButton::Primary, false);
            st.primary_down_sent = false;
        }
        out.push(Event::PointerMoved(pos));
        push_button(&mut out, pos, PointerButton::Secondary, true);
        push_button(&mut out, pos, PointerButton::Secondary, false);
        st.long_fired = true;
    }

    // 3-finger hold + drag: middle-button drag in BOTH full and craft-libs modes.
    if st.fingers.len() == 3 && !st.middle_down && !st.long_fired {
        if let Some(t0) = st.three_start {
            if now.duration_since(t0) >= THREE_DRAG_HOLD {
                if st.primary_down_sent {
                    push_button(&mut out, CANCEL_POS, PointerButton::Primary, false);
                    st.primary_down_sent = false;
                }
                out.push(Event::PointerMoved(st.three_last_c));
                push_button(&mut out, st.three_last_c, PointerButton::Middle, true);
                st.middle_down = true;
            }
        }
    }

    // 2-finger drag: smooth trackpad-style scrolling (full mode only).
    if full && !st.hold_tap {
        if let Some(delta) = pan_delta {
            out.push(Event::MouseWheel {
                unit: egui::MouseWheelUnit::Point,
                delta,
                phase: TouchPhase::Move,
                source: egui::MouseWheelSource::Trackpad,
                modifiers: Modifiers::NONE,
            });
        }
    }

    match trigger_tap {
        Some(2) => {
            let second = st.last_two_tap.is_some_and(|t| now.duration_since(t) <= DOUBLE_TAP_WINDOW);
            if second {
                // Double tap: put back what the first tap undid, then fit / reset the view.
                push_key(&mut out, Key::Z, true, true);
                push_key(&mut out, Key::Num0, true, false);
                st.last_two_tap = None;
            } else {
                push_key(&mut out, Key::Z, true, false);
                st.last_two_tap = Some(now);
            }
        }
        Some(3) => push_key(&mut out, Key::Z, true, true),
        Some(n) if n >= 4 => {
            FULLSCREEN_TOGGLE.store(true, Ordering::Release);
            push_key(&mut out, Key::F11, false, false);
        }
        _ => {}
    }

    let busy = !out.is_empty() || !st.fingers.is_empty();
    raw.events.extend(out);
    if busy {
        // Long-press and 3-finger hold fire on a timer, with no touch event to wake the app.
        ctx.request_repaint_after(Duration::from_millis(60));
    }
}
