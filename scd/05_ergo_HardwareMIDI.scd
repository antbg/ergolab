// =========================================================================
// 05_ergo_HardwareMIDI.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N FLX4 CONTROL & LED TELEMETRY
//
// Background OS-level MIDI bindings + 0 ms latency MIDIOut Note-Echo LEDs:
//   - Deck 1 PLAY (Ch 0, Note 11)        : Push +1 Autopoiet to Deque FRONT
//   - Deck 1 CUE  (Ch 0, Note 12)        : Pop  -1 Autopoiet from Deque FRONT
//   - Deck 2 PLAY (Ch 1, Note 11)        : Push +1 Autopoiet to Deque BACK
//   - Deck 2 CUE  (Ch 1, Note 12)        : Pop  -1 Autopoiet from Deque BACK
//   - SHIFT + CUE (Ch 0/1, Note 72 / 12) : Reset Deque to Canonical N = 8
//   - SHIFT + PLAY(Ch 0/1, Note 71 / 11) : Snap 8-Knob Window to Front / Back
//   - PLAY / CUE Hardware LEDs           : Lit while Push/Pop headroom exists,
//                                          extinguish at N_max=16 / N_min=2
//   - 8 Spin Knobs (Sticky 8-Node Window), Jogs/CFX, Faders, BROWSE & 128 Pads
// =========================================================================

(
var modeNotes      = [27, 30, 32, 34];
var shiftModeNotes = [105, 107, 109, 111];
var modeNames      = [
	"M0: HOT CUE (Core)",
	"M1: PAD FX 1 (Graph/Gauge)",
	"M2: BEAT JUMP (Phase/Spec)",
	"M3: SAMPLER (Soliton/Mass)"
];
var connectMidiOut, evalSemActive, syncModeLeds, syncTransportLeds, syncPadLeds, clearAllLeds;
var installStickyFaderWindow, updateShiftBank, setDeckMode, bindHardwareMIDI;

if(~ergoFreeMIDI.notNil) { ~ergoFreeMIDI.value };

~ergoModeNames       = modeNames;
~ergoLedModeCache    = IdentityDictionary.new;
~ergoLedPadCache     = IdentityDictionary.new;
~ergoLedTransCache   = IdentityDictionary.new;
~ergoPadFlashUntil   = ~ergoPadFlashUntil ? FloatArray.fill(128, { 0.0 });
~ergoTransFlashUntil = IdentityDictionary.new;

// -------------------------------------------------------------------------
// 1. STICKY 8-CHANNEL FADER/KNOB WINDOW (PREVENTS MID-TURN KNOB SLIPPING)
// -------------------------------------------------------------------------
installStickyFaderWindow = {
	~ergoState[\faderWinOff] = (~ergoState[\faderWinOff] ? 0).asInteger;

	~ergoSyncFaderSpecs = {
		if(~ergoLattice.notNil and: { ~ergoState.notNil }) {
			var nodes  = ~ergoLattice.nodes;
			var n      = nodes.size.max(1);
			var maxOff = (n - 8).max(0);
			var fIdx   = (~ergoLattice.focusNode ? 0).clip(0, n - 1);
			var winOff = (~ergoState[\faderWinOff] ? 0).clip(0, maxOff);

			// Only scroll the 8-knob bank when focus moves outside [winOff .. winOff + 7]
			if(fIdx < winOff)       { winOff = fIdx };
			if(fIdx > (winOff + 7)) { winOff = (fIdx - 7).clip(0, maxOff) };
			~ergoState[\faderWinOff] = winOff;

			~ergoState.spins = nodes.collect({ |nd| nd.spinTarget }).asArray;
			~ergoFaderSpecs[15][\hi] = (n - 1).max(1).asFloat;

			8.do { |slot|
				var sp = ~ergoFaderSpecs[slot];
				var ni = winOff + slot;
				if(ni < n) {
					var ps = ~ergoPitchSpecForStep.value(nodes[ni][\pitchStep] ? ni);
					sp[\nodeIdx] = ni;
					sp[\title]   = nodes[ni][\shortLabel] ? ("N" ++ (ni + 1));
					sp[\def]     = ps[\defSpin];
				} {
					sp[\nodeIdx] = nil;
					sp[\title]   = "-- OFF --";
				};
			};
		};
	};
	~ergoSyncFaderSpecs.value;
};
installStickyFaderWindow.value;

// -------------------------------------------------------------------------
// 2. ZERO-LATENCY MIDIOUT CONNECTION & DELTA-CACHED LED ECHO
// -------------------------------------------------------------------------
connectMidiOut = {
	~ergoMidiOut = nil;
	try {
		if(MIDIClient.initialized.not) { MIDIClient.init };
		if(MIDIClient.destinations.notEmpty) {
			var destIdx = MIDIClient.destinations.detectIndex({ |ep|
				ep.name.toLower.contains("flx4") or: { ep.device.toLower.contains("flx4") }
			});
			if(destIdx.notNil) {
				var ep = MIDIClient.destinations[destIdx];
				~ergoMidiOut = try {
					MIDIOut.newByName(ep.device, ep.name);
				} {
					MIDIOut(destIdx, ep.uid);
				};
				if(~ergoMidiOut.notNil) {
					~ergoMidiOut.latency = 0.0;
					("[ERGO-MIDI] Connected FLX4 MIDIOut LED driver -> " ++ ep.device ++ " / " ++ ep.name).postln;
				};
			};
		};
	} { |err|
		("[ERGO-MIDI] MIDIOut LED init note: " ++ err.errorString).postln;
	};
};

evalSemActive = { |semIdx, nowT|
	var specs  = ~ergoSemSpecs128;
	var sp     = if(specs.notNil) { specs[semIdx] } { nil };
	var fn     = if(sp.notNil and: { ~ergoSemActiveFn.notNil }) { ~ergoSemActiveFn[sp.id] } { nil };
	var nNodes = if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) { ~ergoLattice.nodes.size } { 0 };
	var fSafe  = if(nNodes > 0) { (~ergoLattice.focusNode ? 0).clip(0, nNodes - 1) } { 0 };
	var active = if(fn.notNil and: { nNodes > 0 }) {
		try { fn.value(fSafe) } { false };
	} {
		false;
	};
	active or: { nowT < (~ergoPadFlashUntil[semIdx] ? 0.0) };
};
~ergoEvalSemActive = evalSemActive;

syncModeLeds = { |force = false|
	if(~ergoMidiOut.notNil) {
		2.do { |deck|
			var activeM = if(deck == 0) { ~ergoState[\d1Mode] ? 0 } { ~ergoState[\d2Mode] ? 0 };
			4.do { |mIdx|
				var note = modeNotes[mIdx];
				var vel  = if(mIdx == activeM) { 127 } { 0 };
				var key  = (deck * 256) + note;
				if(force or: { ~ergoLedModeCache[key] != vel }) {
					~ergoLedModeCache[key] = vel;
					try { ~ergoMidiOut.noteOn(deck, note, vel) } {};
				};
				if(force) {
					try { ~ergoMidiOut.noteOn(deck, shiftModeNotes[mIdx], 0) } {};
				};
			};
		};
	};
};
~ergoSyncModeLeds = syncModeLeds;

// PLAY (Note 11) lit when N < N_max; CUE (Note 12) lit when N > N_min (winks on press)
syncTransportLeds = { |force = false|
	if(~ergoMidiOut.notNil and: { ~ergoLattice.notNil }) {
		var nowT    = Main.elapsedTime;
		var nCur    = ~ergoLattice.nodes.size;
		var canPush = nCur < (~ergoMaxNodes ? 16);
		var canPop  = nCur > (~ergoMinNodes ? 2);

		2.do { |deck|
			var kPlay    = (deck * 256) + 11;
			var kCue     = (deck * 256) + 12;
			var winkPlay = nowT < (~ergoTransFlashUntil[kPlay] ? 0.0);
			var winkCue  = nowT < (~ergoTransFlashUntil[kCue]  ? 0.0);
			var vPlay    = if(winkPlay) { if(canPush) { 0 } { 127 } } { if(canPush) { 127 } { 0 } };
			var vCue     = if(winkCue)  { if(canPop)  { 0 } { 127 } } { if(canPop)  { 127 } { 0 } };

			if(force or: { ~ergoLedTransCache[kPlay] != vPlay }) {
				~ergoLedTransCache[kPlay] = vPlay;
				try { ~ergoMidiOut.noteOn(deck, 11, vPlay) } {};
			};
			if(force or: { ~ergoLedTransCache[kCue] != vCue }) {
				~ergoLedTransCache[kCue] = vCue;
				try { ~ergoMidiOut.noteOn(deck, 12, vCue) } {};
			};
		};
	};
};
~ergoSyncTransportLeds = syncTransportLeds;

syncPadLeds = { |force = false|
	if(~ergoMidiOut.notNil and: { ~ergoLattice.notNil }) {
		var nowT  = Main.elapsedTime;
		var d1M   = ~ergoState[\d1Mode]  ? 0;
		var d2M   = ~ergoState[\d2Mode]  ? 0;
		var d1Oct = ~ergoState[\d1HwOct] ? d1M;
		var d2Oct = ~ergoState[\d2HwOct] ? d2M;

		syncTransportLeds.value(force);

		8.do { |slot|
			var d1Note = (d1Oct * 16) + slot;
			var d2Note = (d2Oct * 16) + slot;
			var v1Unsh = if(evalSemActive.value((d1M * 32) + slot, nowT))      { 127 } { 0 };
			var v1Shft = if(evalSemActive.value((d1M * 32) + 16 + slot, nowT)) { 127 } { 0 };
			var v2Unsh = if(evalSemActive.value((d2M * 32) + 8 + slot, nowT))  { 127 } { 0 };
			var v2Shft = if(evalSemActive.value((d2M * 32) + 24 + slot, nowT)) { 127 } { 0 };
			var k1U = (7  * 256) + d1Note, k1S = (8  * 256) + d1Note;
			var k2U = (9  * 256) + d2Note, k2S = (10 * 256) + d2Note;

			if(force or: { ~ergoLedPadCache[k1U] != v1Unsh }) {
				~ergoLedPadCache[k1U] = v1Unsh;
				try { ~ergoMidiOut.noteOn(7, d1Note, v1Unsh) } {};
			};
			if(force or: { ~ergoLedPadCache[k1S] != v1Shft }) {
				~ergoLedPadCache[k1S] = v1Shft;
				try { ~ergoMidiOut.noteOn(8, d1Note, v1Shft) } {};
			};
			if(force or: { ~ergoLedPadCache[k2U] != v2Unsh }) {
				~ergoLedPadCache[k2U] = v2Unsh;
				try { ~ergoMidiOut.noteOn(9, d2Note, v2Unsh) } {};
			};
			if(force or: { ~ergoLedPadCache[k2S] != v2Shft }) {
				~ergoLedPadCache[k2S] = v2Shft;
				try { ~ergoMidiOut.noteOn(10, d2Note, v2Shft) } {};
			};
		};
	};
};
~ergoSyncPadLeds = syncPadLeds;

clearAllLeds = {
	if(~ergoMidiOut.notNil) {
		2.do { |deck|
			[11, 12, 71, 72].do { |n| try { ~ergoMidiOut.noteOn(deck, n, 0) } {} };
			modeNotes.do        { |n| try { ~ergoMidiOut.noteOn(deck, n, 0) } {} };
			shiftModeNotes.do   { |n| try { ~ergoMidiOut.noteOn(deck, n, 0) } {} };
		};
		[7, 8, 9, 10].do { |ch|
			8.do { |oct|
				8.do { |sl| try { ~ergoMidiOut.noteOn(ch, (oct * 16) + sl, 0) } {} };
			};
		};
	};
};
~ergoClearAllLeds = clearAllLeds;

// -------------------------------------------------------------------------
// 3. SHIFT-LAYER & INDEPENDENT DUAL-DECK MODE CONTROLLERS
// -------------------------------------------------------------------------
updateShiftBank = {
	var activeBank = if((~ergoShiftMask > 0) or: { ~ergoState.padBankLatch }) { 1 } { 0 };
	if(~ergoState.padBank != activeBank) {
		~ergoState.padBank = activeBank;
		if(~ergoSyncPadBankGUI.notNil) { { ~ergoSyncPadBankGUI.value }.defer };
	};
};
~ergoUpdateShiftBank = updateShiftBank;

setDeckMode = { |deckIdx, modeIdx, fromHw = false, hwOct = nil|
	var m = modeIdx.clip(0, 3).asInteger;
	if(deckIdx == 0) {
		~ergoState[\d1Mode]    = m;
		~ergoState[\d1GuiLock] = fromHw.not;
		if(hwOct.notNil) { ~ergoState[\d1HwOct] = hwOct };
	} {
		~ergoState[\d2Mode]    = m;
		~ergoState[\d2GuiLock] = fromHw.not;
		if(hwOct.notNil) { ~ergoState[\d2HwOct] = hwOct };
	};
	syncModeLeds.value(true);
	syncPadLeds.value(true);
	if(~ergoSyncPadBankGUI.notNil) { { ~ergoSyncPadBankGUI.value }.defer };
	if(~ergoLog.notNil) {
		~ergoLog.value(
			"Deck " ++ (deckIdx + 1) ++ " -> " ++ modeNames[m],
			if(deckIdx == 0) { "#2dd4bf" } { "#818cf8" },
			"Independent deck pad bank armed (Pads 1-8 Unshifted + SHIFT)."
		);
	};
};
~ergoSetDeckMode = setDeckMode;

// -------------------------------------------------------------------------
// 4. OS-LEVEL HARDWARE MIDI LISTENERS (CC, NOTE-ON, NOTE-OFF)
// -------------------------------------------------------------------------
bindHardwareMIDI = {
	var browseAcc = 0;
	connectMidiOut.value;

	try {
		if(MIDIClient.initialized.not) { MIDIClient.init };
		MIDIIn.connectAll;

		~ergoMidiCC = MIDIFunc.cc({ |val, num, chan|
			var norm = val / 127.0;
			var bi   = (val - 64.0) / 64.0;

			case
			{ (chan == 0) and: { num == 4 } }  { ~ergoSetStudioParam.value(\spin_0, 0.05 + (norm * 0.95)) }
			{ (chan == 0) and: { num == 7 } }  { ~ergoSetStudioParam.value(\spin_1, 0.05 + (norm * 0.95)) }
			{ (chan == 0) and: { num == 11 } } { ~ergoSetStudioParam.value(\spin_2, 0.05 + (norm * 0.95)) }
			{ (chan == 0) and: { num == 15 } } { ~ergoSetStudioParam.value(\spin_3, 0.05 + (norm * 0.95)) }
			{ (chan == 1) and: { num == 4 } }  { ~ergoSetStudioParam.value(\spin_4, 0.05 + (norm * 0.95)) }
			{ (chan == 1) and: { num == 7 } }  { ~ergoSetStudioParam.value(\spin_5, 0.05 + (norm * 0.95)) }
			{ (chan == 1) and: { num == 11 } } { ~ergoSetStudioParam.value(\spin_6, 0.05 + (norm * 0.95)) }
			{ (chan == 1) and: { num == 15 } } { ~ergoSetStudioParam.value(\spin_7, 0.05 + (norm * 0.95)) }
			{ (chan == 0) and: { (num == 33) or: { num == 34 } or: { num == 35 } } } {
				if(~ergoNudgeShaderHue.notNil) {
					~ergoNudgeShaderHue.value((val - 64) * (if((~ergoShiftMask ? 0) > 0) { 0.0009 } { 0.0028 }));
				};
			}
			{ (chan == 6) and: { num == 23 } } { ~ergoSetStudioParam.value(\coupling, 0.08 + (norm * 0.92)) }
			{ (chan == 1) and: { (num == 33) or: { num == 34 } } } { ~ergoSetStudioParam.value(\torsion, ~ergoState.torsion + ((val - 64) * 0.012)) }
			{ (chan == 6) and: { num == 24 } } { ~ergoSetStudioParam.value(\torsion, bi) }
			{ (chan == 0) and: { num == 19 } } { ~ergoSetStudioParam.value(\upperGain, norm * 1.30) }
			{ (chan == 1) and: { num == 19 } } { ~ergoSetStudioParam.value(\lowerGain, norm * 1.30) }
			{ (chan == 6) and: { num == 31 } } { ~ergoSetStudioParam.value(\cavernGain, norm) }
			{ (chan == 0) and: { num == 0 } }  { ~ergoSetStudioParam.value(\accretion, 0.10 + ((1.0 - norm) * 1.10)) }
			{ (chan == 1) and: { num == 0 } }  { ~ergoSetStudioParam.value(\solitonGain, (1.0 - norm) * 1.25) }
			{ (chan == 6) and: { (num == 64) or: { num == 100 } } } {
				var delta = if(val < 64) { val } { val - 128 };
				browseAcc = browseAcc + delta;
				if(browseAcc.abs >= 1) {
					var step = browseAcc.sign;
					browseAcc = 0;
					~ergoSetFocusNode.value(~ergoLattice.focusNode + step);
				};
			};
		}).permanent_(true);

		~ergoMidiNote = MIDIFunc.noteOn({ |vel, num, chan|
			// A. Hardware SHIFT Hold (Deck 1 Ch 0 / Deck 2 Ch 1, Note 63)
			if(((chan == 0) or: { chan == 1 }) and: { num == 63 }) {
				var bit = if(chan == 0) { 1 } { 2 };
				~ergoShiftMask = if(vel > 0) { ~ergoShiftMask.bitOr(bit) } { ~ergoShiftMask.bitAnd(bit.bitNot) };
				updateShiftBank.value;
			} {
				if(vel > 0) {
					// B. Deck 1 (Front) & Deck 2 (Back) Transport Deque Controls + Mode Selectors
					if((chan == 0) or: { chan == 1 }) {
						var side     = if(chan == 0) { \front } { \back };
						var isShift  = ~ergoShiftMask > 0;
						var mPrimary = modeNotes.indexOf(num);
						var mShifted = shiftModeNotes.indexOf(num);

						case
						// PLAY (Note 11) -> Push Deque (or Snap Knob Bank if SHIFT held)
						{ num == 11 } {
							~ergoTransFlashUntil[(chan * 256) + 11] = Main.elapsedTime + 0.14;
							if(isShift) {
								var nNow = ~ergoLattice.nodes.size;
								var tgt  = if(chan == 0) { 0 } { nNow - 1 };
								~ergoSetFocusNode.value(tgt);
								~ergoLog.value(
									"8-Knob Bank -> " ++ (if(chan == 0) { "Front" } { "Back" }),
									"#2dd4bf",
									"Aligned spin knobs with " ++ (if(chan == 0) { "Front" } { "Back" }) ++ " of Deque (N = " ++ nNow ++ ")."
								);
							} {
								if(~ergoPushDeque.notNil) { ~ergoPushDeque.value(side) };
							};
							syncTransportLeds.value(true);
						}
						// CUE (Note 12) -> Pop Deque (or Reset to N=8 if SHIFT held)
						{ num == 12 } {
							~ergoTransFlashUntil[(chan * 256) + 12] = Main.elapsedTime + 0.14;
							if(isShift) {
								if(~ergoResetDequeTo8.notNil) { ~ergoResetDequeTo8.value };
							} {
								if(~ergoPopDeque.notNil) { ~ergoPopDeque.value(side) };
							};
							syncTransportLeds.value(true);
						}
						// Dedicated FLX4 SHIFT + PLAY (Note 71) -> Snap 8-Knob Window to Front (0) / Back (N-1)
						{ num == 71 } {
							var nNow = ~ergoLattice.nodes.size;
							var tgt  = if(chan == 0) { 0 } { nNow - 1 };
							~ergoTransFlashUntil[(chan * 256) + 11] = Main.elapsedTime + 0.14;
							~ergoSetFocusNode.value(tgt);
							~ergoLog.value(
								"8-Knob Bank -> " ++ (if(chan == 0) { "Front" } { "Back" }),
								"#2dd4bf",
								"Aligned spin knobs with " ++ (if(chan == 0) { "Front" } { "Back" }) ++ " of Deque (N = " ++ nNow ++ ")."
							);
							syncTransportLeds.value(true);
						}
						// Dedicated FLX4 SHIFT + CUE (Note 72) -> Reset Deque to Canonical N = 8
						{ num == 72 } {
							~ergoTransFlashUntil[(chan * 256) + 12] = Main.elapsedTime + 0.14;
							if(~ergoResetDequeTo8.notNil) { ~ergoResetDequeTo8.value };
							syncTransportLeds.value(true);
						};

						if(mPrimary.notNil) { setDeckMode.value(chan, mPrimary, true, mPrimary) };
						if(mShifted.notNil) { setDeckMode.value(chan, mShifted, true, 4 + mShifted) };
					};

					// C. 128 Performance Pads across Ch 7/8 (Deck 1) & Ch 9/10 (Deck 2)
					if((chan >= 7) and: { chan <= 10 } and: { num < 128 }) {
						var slot  = num % 16;
						var hwOct = (num / 16).floor.asInteger;
						if(slot <= 7) {
							var isDeck1 = (chan == 7) or: { chan == 8 };
							var isShift = (chan == 8) or: { chan == 10 } or: { ~ergoShiftMask > 0 };
							var deckM   = if(isDeck1) {
								if(~ergoState[\d1GuiLock] and: { hwOct == ~ergoState[\d1HwOct] }) {
									~ergoState[\d1Mode];
								} {
									~ergoState[\d1HwOct]   = hwOct;
									~ergoState[\d1Mode]    = hwOct % 4;
									~ergoState[\d1GuiLock] = false;
									syncModeLeds.value(false);
									if(~ergoSyncPadBankGUI.notNil) { { ~ergoSyncPadBankGUI.value }.defer };
									~ergoState[\d1Mode];
								};
							} {
								if(~ergoState[\d2GuiLock] and: { hwOct == ~ergoState[\d2HwOct] }) {
									~ergoState[\d2Mode];
								} {
									~ergoState[\d2HwOct]   = hwOct;
									~ergoState[\d2Mode]    = hwOct % 4;
									~ergoState[\d2GuiLock] = false;
									syncModeLeds.value(false);
									if(~ergoSyncPadBankGUI.notNil) { { ~ergoSyncPadBankGUI.value }.defer };
									~ergoState[\d2Mode];
								};
							};
							var semIdx = (deckM * 32) + (if(isShift) { 16 } { 0 }) + (if(isDeck1) { 0 } { 8 }) + slot;
							if(~ergoTriggerSemaphore.notNil) { ~ergoTriggerSemaphore.value(semIdx) };
						};
					};

					// D. BROWSE Press (65), GPU Regimes (66/101/70/71) & Topologies (SHIFT+LOAD 104/122)
					if(chan == 6) {
						case
						{ num == 65 } {
							var nNow = ~ergoLattice.nodes.size;
							if(nNow > 0) {
								var fn = ~ergoLattice.nodes[~ergoLattice.focusNode.clip(0, nNow - 1)];
								if(fn.slipProg <= 0.0) {
									fn.energy = 1.02;
									~ergoLog.value("[BROWSE] Induced Phase-Slip", "#2dd4bf", "Drove " ++ fn.name ++ " across critical threshold.");
								};
							};
						}
						{ (num == 66) or: { num == 101 } or: { num == 71 } } {
							~ergoSetGpuRegime.value(~ergoState.activeRegime + 1);
						}
						{ num == 70 } {
							~ergoSetGpuRegime.value(~ergoState.activeRegime - 1);
						}
						{ num == 104 } {
							~ergoSetTopology.value((~ergoState[\activeTopology] ? 0) - 1);
						}
						{ num == 122 } {
							~ergoSetTopology.value((~ergoState[\activeTopology] ? 0) + 1);
						};
					};
				};
			};
		}).permanent_(true);

		~ergoMidiNoteOff = MIDIFunc.noteOff({ |vel, num, chan|
			if(((chan == 0) or: { chan == 1 }) and: { num == 63 }) {
				var bit = if(chan == 0) { 1 } { 2 };
				~ergoShiftMask = ~ergoShiftMask.bitAnd(bit.bitNot);
				updateShiftBank.value;
			};
		}).permanent_(true);

		syncModeLeds.value(true);
		syncPadLeds.value(true);

		~ergoLattice.midiLabel = "MIDI: " ++ (MIDIClient.sources.collect(_.name).detect({ |n| n.toLower.contains("flx4") }) ? ("Armed (" ++ MIDIClient.sources.size ++ " src)"));
		~ergoLog.value("FLX4 Deque + 128-Pad Engine Armed", "#14b8a6", ~ergoLattice.midiLabel ++ " — D1/D2 PLAY & CUE control Deque Front/Back.");
	} { |err|
		~ergoLattice.midiLabel = "MIDI: Unavailable";
		("[ERGO-MIDI] Warning: " ++ err.errorString).postln;
	};
};
bindHardwareMIDI.value;

~ergoFreeMIDI = {
	if(~ergoMidiCC.notNil)      { ~ergoMidiCC.free;      ~ergoMidiCC = nil };
	if(~ergoMidiNote.notNil)    { ~ergoMidiNote.free;    ~ergoMidiNote = nil };
	if(~ergoMidiNoteOff.notNil) { ~ergoMidiNoteOff.free; ~ergoMidiNoteOff = nil };
	clearAllLeds.value;
	~ergoMidiOut = nil;
};
)