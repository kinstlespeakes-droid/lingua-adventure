// Lingua Adventure 3D bridge (Sprint 5).
// Drives <model-viewer> elements created by model_viewer_plus:
//   * teacher viewers: id "la-teacher-<charId>-<n>"  (idle loop, mood clips, wav-driven lip-sync)
//   * scene viewers:   id "la-scene-castle-<n>" / "la-scene-pet-<n>" (tap -> clip)
// Lip-sync only follows the pre-recorded backend wav files (same files as the free preview).
(function () {
  'use strict';
  const S = (window.la3d = window.la3d || {});
  S.loads = [];          // {id, src, ms} load completion times (ms since navigation start)
  S.lipsyncLog = [];     // {charId, clip, url, latencyMs}
  S.events = [];         // scene/teacher clip events for debugging & tests
  S.fallbackLog = [];
  S.loaded = {};
  S.sceneTapHandler = null; // set by Dart: function(sceneKind, target)

  // Authored speech start inside every talk_<word> clip (see tools/blender/build_models.py).
  const CLIP_SPEECH_START_MS = 200;

  function allViewers() {
    const out = [];
    const seen = new Set();
    const walk = (root) => {
      root.querySelectorAll('model-viewer').forEach((m) => {
        if (!seen.has(m)) { seen.add(m); out.push(m); }
      });
      root.querySelectorAll('*').forEach((el) => { if (el.shadowRoot) walk(el.shadowRoot); });
    };
    walk(document);
    return out;
  }
  S.allViewers = allViewers;

  function viewersWithPrefix(prefix) {
    return allViewers().filter((m) => (m.id || '').startsWith(prefix));
  }

  // Changing animationName makes <model-viewer> start that clip (with a crossfade). Calling
  // play({repetitions}) or seeking currentTime right after the switch zeroes the new clip's
  // weight (verified frame-by-frame), so clips are switched by name only and one-shots return to
  // idle after the clip's own duration. Re-triggering the same clip goes through idle first.
  function play(mv, name, oneShot, onStarted) {
    if (!mv || !mv.loaded) return false;
    if (mv.availableAnimations && mv.availableAnimations.indexOf(name) < 0) return false;
    clearTimeout(mv.__laTimer);
    const ready = () => mv.updateComplete || Promise.resolve();
    const doSwitch = () => {
      mv.animationName = name;
      ready().then(() => {
        if (onStarted) onStarted(mv);
        if (oneShot) {
          const ms = Math.max(200, (mv.duration || 1) * 1000 - 40);
          mv.__laTimer = setTimeout(() => { if (!mv.__laHoldTalk) backToIdle(mv); }, ms);
        }
      });
    };
    if (mv.animationName === name) {
      mv.animationName = 'idle';
      ready().then(() => requestAnimationFrame(doSwitch));
    } else {
      doSwitch();
    }
    return true;
  }

  function backToIdle(mv) {
    if (!mv || !mv.loaded) return;
    clearTimeout(mv.__laTimer);
    mv.animationName = 'idle';
  }

  // Decorative teacher avatars must not swallow taps meant for the Flutter widget (e.g. the home
  // avatar opens the dialogue page): disable hit-testing up to Flutter's platform-view wrapper.
  function passThroughPointer(mv) {
    let el = mv;
    for (let i = 0; el && i < 8; i++) {
      el.style && (el.style.pointerEvents = 'none');
      if (el.tagName === 'FLT-PLATFORM-VIEW') break;
      el = el.parentElement || (el.getRootNode && el.getRootNode().host) || null;
    }
  }

  function wire(mv) {
    if (mv.__laWired) return;
    mv.__laWired = true;
    const isTeacher = (mv.id || '').startsWith('la-teacher-');
    const isScene = (mv.id || '').startsWith('la-scene-');
    if (isTeacher) {
      passThroughPointer(mv);
      mv.animationCrossfadeDuration = 60; // keep the mouth within the 150 ms lip-sync budget
    } else if (isScene) {
      mv.animationCrossfadeDuration = 150;
    }
    mv.addEventListener('finished', () => {
      if (mv.__laHoldTalk) return;
      backToIdle(mv);
    });
    if (isScene) {
      mv.addEventListener('click', (e) => {
        const kind = mv.id.indexOf('castle') >= 0 ? 'castle' : 'pet';
        let matName = '';
        try {
          const mat = mv.materialFromPoint(e.clientX, e.clientY);
          matName = (mat && mat.name) || '';
        } catch (err) { /* ignore */ }
        const target = S.sceneTarget(kind, matName);
        S.events.push({ t: performance.now(), id: mv.id, tap: matName, target });
        if (!target) return;
        S.playScene(kind, S.sceneClip(kind, target));
        if (typeof S.sceneTapHandler === 'function') {
          try { S.sceneTapHandler(kind, target); } catch (err) { /* ignore */ }
        }
      });
    }
  }

  document.addEventListener('load', (e) => {
    const mv = e.target;
    if (!mv || mv.tagName !== 'MODEL-VIEWER') return;
    wire(mv);
    if (S.loaded[mv.id]) return;
    S.loaded[mv.id] = true;
    S.loads.push({ id: mv.id, src: mv.getAttribute('src'), ms: Math.round(performance.now()) });
  }, true);

  // Fallback for viewers whose load event did not reach the document (shadow DOM).
  setInterval(() => {
    allViewers().forEach((mv) => {
      if (mv.loaded && !S.loaded[mv.id]) {
        S.loaded[mv.id] = true;
        S.loads.push({ id: mv.id, src: mv.getAttribute('src'), ms: Math.round(performance.now()), late: true });
        wire(mv);
      }
    });
  }, 250);

  S.isLoaded = (id) => !!S.loaded[id] || allViewers().some((m) => m.id === id && m.loaded);

  // ------------------------------------------------------------------ teachers
  S.playTeacherClip = (charId, clip) => {
    const vs = viewersWithPrefix('la-teacher-' + charId + '-');
    let n = 0;
    vs.forEach((mv) => { mv.__laHoldTalk = false; if (play(mv, clip, true)) n++; });
    S.events.push({ t: performance.now(), charId, clip, viewers: n });
    return n;
  };

  // Plays a backend wav and drives the matching lip-sync clip on every visible viewer of charId.
  // clip: talk_sun | talk_morning | talk_milk | talk_brush | talk (generic loop for reply_*.wav)
  // onsetMs: measured speech onset inside the wav (word files), 0 for generic replies.
  S.stopAudio = () => {
    try { if (S.audio) { S.audio.pause(); S.audio.currentTime = 0; } } catch (e) { /* ignore */ }
    S.audio = null;
    Object.keys(S.teachers).forEach((k) => {
      const mv = S.teachers[k];
      if (mv && mv.__laHoldTalk) { mv.__laHoldTalk = false; backToIdle(mv); }
    });
  };
  S.speak = (url, charId, clip, onsetMs, rate, onEnded) => {
    S.stopAudio();
    const audio = new Audio(url);
    audio.playbackRate = (typeof rate === 'number' && rate > 0) ? rate : 1.0;
    S.audio = audio;
    const generic = clip === 'talk';
    let endedCalled = false;
    const finish = () => {
      if (endedCalled) return;
      endedCalled = true;
      viewersWithPrefix('la-teacher-' + charId + '-').forEach((mv) => {
        if (mv.__laHoldTalk) { mv.__laHoldTalk = false; backToIdle(mv); }
      });
      if (typeof onEnded === 'function') { try { onEnded(); } catch (e) {} }
    };
    const startLipsync = () => {
      const tPlaying = performance.now();
      const vs = viewersWithPrefix('la-teacher-' + charId + '-');
      const delta = (onsetMs || CLIP_SPEECH_START_MS) - CLIP_SPEECH_START_MS;
      const go = () => {
        let first = true;
        vs.forEach((mv) => {
          mv.__laHoldTalk = generic;
          play(mv, clip, !generic, () => {
            if (!first) return;
            first = false;
            requestAnimationFrame(() => {
              const total = Math.round(performance.now() - tPlaying);
              S.lipsyncLog.push({
                charId, clip, url, viewers: vs.length,
                latencyMs: total,                                  // audio 'playing' -> first frame of the clip
                scheduledOffsetMs: Math.max(0, delta),              // deliberate wait for this wav's speech onset
                unplannedDelayMs: total - Math.max(0, delta),       // true delay beyond the alignment wait
                speechLeadMs: Math.max(0, -delta),                  // wav speech starting before the clip's mouth opening
              });
            });
          });
        });
      };
      if (delta > 0) setTimeout(go, delta); else go();
    };
    audio.addEventListener('playing', startLipsync, { once: true });
    audio.addEventListener('ended', finish, { once: true });
    audio.addEventListener('error', finish, { once: true });
    const p = audio.play();
    if (p && p.catch) p.catch((err) => { S.events.push({ t: performance.now(), audioError: String(err) }); finish(); });
    return true;
  };

  // ------------------------------------------------------- WebAudio BGM & 12 Melodies
  const MELODIES = {
    L1_01: { tempo: 380, notes: [262, 294, 330, 392, 330, 294, 262, 330] }, // Hello Song C-major march
    L1_02: { tempo: 340, notes: [294, 330, 370, 440, 494, 440, 370, 294] }, // Good Morning D-major rising
    L1_03: { tempo: 320, notes: [392, 392, 440, 392, 330, 294, 262, 294] }, // Farm Animals G-major bounce
    L1_04: { tempo: 360, notes: [349, 392, 440, 523, 440, 392, 349, 330] }, // Rainbow Colors F-major
    L1_05: { tempo: 300, notes: [262, 330, 392, 523, 392, 330, 262, 392] }, // 1-2-3-4 Jump arpeggio
    L1_06: { tempo: 420, notes: [262, 294, 330, 262, 349, 330, 294, 262] }, // Happy Family waltz
    L1_07: { tempo: 330, notes: [330, 370, 415, 494, 415, 370, 330, 415] }, // Fruit Garden E-major
    L1_08: { tempo: 350, notes: [294, 349, 440, 392, 349, 330, 294, 349] }, // Classroom D-minor/F
    L1_09: { tempo: 390, notes: [247, 294, 370, 440, 370, 294, 247, 330] }, // Weather Fun breezy
    L1_10: { tempo: 290, notes: [392, 440, 494, 587, 523, 494, 440, 392] }, // Toy Box playful fast
    L1_11: { tempo: 310, notes: [262, 392, 330, 440, 392, 523, 440, 392] }, // Move Your Body energetic
    L1_12: { tempo: 480, notes: [262, 392, 392, 440, 440, 392, 349, 330] }, // Twinkle Star lullaby
  };
  S._bgmTimer = null;
  S._bgmCtx = null;
  S._bgmMuted = false;
  S.stopBgm = () => {
    if (S._bgmTimer) { clearInterval(S._bgmTimer); S._bgmTimer = null; }
  };
  S.setBgmMuted = (muted) => {
    S._bgmMuted = !!muted;
    if (S._bgmMuted) S.stopBgm();
  };
  S.startBgm = (mode, lessonId, muted) => {
    S.stopBgm();
    S._bgmMuted = !!muted;
    if (S._bgmMuted) return false;
    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (!AC) return false;
      if (!S._bgmCtx) S._bgmCtx = new AC();
      if (S._bgmCtx.state === 'suspended') S._bgmCtx.resume();
      const cfg = MELODIES[lessonId] || MELODIES.L1_01;
      const tempo = mode === 'warmup' ? cfg.tempo : (mode === 'story' ? 560 : (mode === 'game' ? 320 : 520));
      const gainVal = mode === 'warmup' ? 0.045 : 0.025;
      let idx = 0;
      const playNote = () => {
        if (S._bgmMuted || !S._bgmCtx) return;
        const osc = S._bgmCtx.createOscillator();
        const g = S._bgmCtx.createGain();
        osc.type = mode === 'story' ? 'sine' : (mode === 'game' ? 'triangle' : 'sine');
        osc.frequency.value = cfg.notes[idx % cfg.notes.length];
        idx++;
        const now = S._bgmCtx.currentTime;
        g.gain.setValueAtTime(0.001, now);
        g.gain.exponentialRampToValueAtTime(gainVal, now + 0.04);
        g.gain.exponentialRampToValueAtTime(0.001, now + tempo / 1000 * 0.85);
        osc.connect(g);
        g.connect(S._bgmCtx.destination);
        osc.start(now);
        osc.stop(now + tempo / 1000 * 0.9);
      };
      playNote();
      S._bgmTimer = setInterval(playNote, tempo);
      return true;
    } catch (e) {
      return false;
    }
  };

  // -------------------------------------------------------------------- scenes
  S.sceneTarget = (kind, matName) => {
    const n = (matName || '').toLowerCase();
    if (kind === 'castle') {
      if (n.startsWith('tap_wall')) return 'wall';
      if (n.startsWith('tap_tower')) return 'tower';
      if (n.startsWith('tap_flag')) return 'flag';
      if (n.startsWith('tap_door')) return 'door';
      if (n.startsWith('tap_sun')) return 'sun';
      return '';
    }
    if (n.startsWith('tap_poppy')) return 'poppy';
    return '';
  };
  S.sceneClip = (kind, target) => {
    if (kind === 'castle') {
      return { wall: 'drop_wall', tower: 'drop_tower', flag: 'drop_flag', door: 'door_open', sun: 'sun_spin' }[target] || '';
    }
    return { poppy: 'look', feed: 'feed', spin: 'spin' }[target] || '';
  };
  S.playScene = (kind, clip) => {
    let n = 0;
    viewersWithPrefix('la-scene-' + kind + '-').forEach((mv) => { mv.__laHoldTalk = false; if (play(mv, clip, true)) n++; });
    S.events.push({ t: performance.now(), scene: kind, clip, viewers: n });
    return n;
  };

  // --------------------------------------------------------------- perf probes
  S.measureFps = (ms) => new Promise((resolve) => {
    const forced = new URLSearchParams(location.search).get('fakefps');
    if (forced) { resolve(Number(forced)); return; }
    let frames = 0;
    let start = null;
    const tick = (ts) => {
      if (start === null) start = ts;
      frames++;
      if (ts - start < ms) requestAnimationFrame(tick);
      else resolve(Math.round(((frames - 1) * 1000) / (ts - start)));
    };
    requestAnimationFrame(tick);
  });
  S.memoryMB = () => (performance.memory ? Math.round(performance.memory.usedJSHeapSize / 1048576) : -1);
  S.logFallback = (reason) => {
    S.fallbackLog.push({ t: Math.round(performance.now()), reason });
    console.warn('[la3d] fallback to 2D: ' + reason);
  };
})();
