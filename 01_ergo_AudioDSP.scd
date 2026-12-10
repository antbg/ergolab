// =========================================================================
// 01_ergo_AudioDSP.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N SCSYNTH AUDIO DSP & CAVERN FDN
// (AMBIENT BRONZE UPPER-REGISTER VOICING EDITION)
//
// Preserves 100% of Lower-Register hum, Resonz solitons, seals, Cavern FDN,
// and wavefield physics while taming high-step Upper-Register ear fatigue:
//   1. Pitch-Keyed Chowning Bronze FM Scaling (`fmTilt`): Keeps 1st/2nd
//      metallic tritone (sqrt(2)) & fifth (3/2) sidebands lush while rolling
//      off 2.5-5 kHz Bessel glare on high Back-Deque nodes.
//   2. Octave-Locked Sub-Metallic Anchor (`subBlend`): Blends a phase-coupled
//      0.5*f0 undertone carrier on voices > 220 Hz for warm bronze body.
//   3. Whistle-Free Micro-Pings & Body-Bounded Formants (< 1,750 Hz).
//   4. Natural 1/f Pink-Spectrum Equal-Loudness Voicing (`pinkTilt`).
// =========================================================================

(
if(~ergoFreeAudioDSP.notNil) { ~ergoFreeAudioDSP.value };

// 1. Sub-Harmonic Substrate Floor (E1 = 41.2034 Hz + B1 Fifth + Tectonic Quake)
SynthDef(\ergoSubFloor, { |outBus = 0, fundMidi = 28, orderR = 0.62, torsionSemis = 0.0, cryo = 0.0, quakeTrig = 0|
	var ordS   = Lag.kr(orderR, 0.35);
	var torS   = Lag.kr(torsionSemis, 0.12);
	var cryS   = Lag.kr(cryo, 0.35);
	var qEnv   = Decay2.kr(Trig1.kr(quakeTrig, 0.02), 0.015, 0.95);
	var fundE1 = (fundMidi + (torS * 0.25)).midicps;
	var subSin = SinOsc.ar(fundE1 * (1.0 - (qEnv * 0.08))) * (0.48 + (ordS * 0.30) + (qEnv * 0.55));
	var fbB1   = 0.35 + ((1.0 - ordS) * 0.45);
	var fB1    = fundE1 * 1.4983;
	var b1L    = SinOscFB.ar(fB1 - 0.14, fbB1);
	var b1R    = SinOscFB.ar(fB1 + 0.14, fbB1);
	var subRq  = (0.08 - (cryS * 0.04)).max(0.025);
	var filtN  = LPF.ar(HPF.ar(PinkNoise.ar(0.16 + (qEnv * 0.28)), 55.0), 320.0);
	var subRes = (
		Resonz.ar(filtN, (fundE1 * 2.0).clip(60.0, 400.0), subRq) +
		Resonz.ar(filtN, (fundE1 * 3.0).clip(60.0, 400.0), subRq)
	) * 1.1;
	var sig = [
		(subSin + (b1L * 0.34) + subRes).tanh,
		(subSin + (b1R * 0.34) + subRes).tanh
	];
	sig = LeakDC.ar(LPF.ar(sig, 185.0 + (ordS * 140.0) + (qEnv * 90.0))) * 0.42;
	Out.ar(outBus, sig);
}).add;

// 2. Persistent Relativistic Vortex Autopoiet (Gated ASR + Bronze Upper Voicing)
SynthDef(\ergoAutopoiet, { |outBus = 0, fundMidi = 28, row = 0, pan = 0.0,
	spin = 0.52, energy = 0.35, pulse = 0.0, weight = 1.0, ratio = 1.0,
	modGlow = 0.0, polyScale = 1.0, gate = 1|
	var lifeEnv   = EnvGen.kr(Env.asr(0.18, 1.0, 0.28, -2.0), gate, doneAction: 2);
	var spS       = Lag.kr(spin, 0.06);
	var enS       = Lag.kr(energy, 0.06);
	var puS       = Lag.kr(pulse, 0.06);
	var wtS       = Lag.kr(weight, 0.12);
	var rtS       = Lag.kr(ratio, 0.12);
	var glS       = Lag.kr(modGlow, 0.06);
	var panS      = Lag.kr(pan, 0.08);
	var polyS     = Lag.kr(polyScale, 0.15);
	var harmRatio = Lag.kr(Select.kr(spS >= 0.0, [1.4142, 1.4983]), 0.12);
	var spinMag   = spS.abs.clip(0.04, 1.2);
	var baseE2    = (fundMidi + 12).midicps;
	var f0        = (baseE2 * rtS).clip(38.0, 2600.0);

	// Equal-loudness & Chowning FM tilt (= 1.0 across Lower Register; tames > 2 kHz glare)
	var fmTilt    = (175.0 / f0.max(175.0)).pow(0.58);
	var pinkTilt  = (185.0 / f0.max(185.0)).pow(0.46);
	var subBlend  = ((f0 - 220.0) / 340.0).clip(0.0, 0.62);

	var modIdx    = (0.28 + (enS * 1.35) + (glS * 0.85)) * (0.55 + (spinMag * 0.65)) * fmTilt;
	var modFreq   = (f0 * harmRatio).clip(42.0, 5200.0);
	var modFb     = ((0.22 + (enS * 0.36)) * (0.45 + (0.55 * fmTilt))).clip(0.08, 0.68);
	var pm        = SinOscFB.ar(modFreq, modFb) * modIdx;

	var carMainL  = SinOsc.ar(f0 + (spS * 0.35), pm);
	var carMainR  = SinOsc.ar(f0 - (spS * 0.35), pm);
	var carSubL   = SinOsc.ar((f0 * 0.5) + (spS * 0.22), pm * 0.68);
	var carSubR   = SinOsc.ar((f0 * 0.5) - (spS * 0.22), pm * 0.68);
	var carL      = (carMainL * (1.0 - (subBlend * 0.44))) + (carSubL * subBlend * 0.78);
	var carR      = (carMainR * (1.0 - (subBlend * 0.44))) + (carSubR * subBlend * 0.78);

	var dustBurst = Decay2.ar(Dust.ar(0.6 + (spinMag * 4.5)), 0.004, 0.045) * PinkNoise.ar(0.24);
	var pingF     = (f0 * (2.0 + (puS * 0.12))).clip(90.0, 2200.0);
	var pingQ     = (0.055 - (glS * 0.015)).clip(0.024, 0.085);
	var pingBleed = 0.06 * (fmTilt * fmTilt);
	var ping      = Resonz.ar(dustBurst + ((carMainL + carMainR) * pingBleed), pingF, pingQ) * (2.2 * fmTilt);

	var rawThroat = f0 * (1.6 + (enS * 2.2) + (puS * 0.45));
	var throatF   = Select.kr(row, [
		(220.0 + ((rawThroat - 220.0).max(0.0) * 0.48)).clip(180.0, 1750.0),
		rawThroat.clip(105.0, 2200.0)
	]);
	var throatRq  = Select.kr(row, [0.44, 0.36]);
	var formGain  = Select.kr(row, [1.05 * fmTilt.sqrt, 1.25]);
	var formL     = Resonz.ar((carL * 1.10).tanh, throatF, throatRq) * formGain;
	var formR     = Resonz.ar((carR * 1.10).tanh, throatF, throatRq) * formGain;

	var envScale  = 0.42 + (enS * 0.30);
	var carGain   = 0.46 + (puS * 0.14);
	var sigL      = ((carL * carGain) + formL + ping) * envScale;
	var sigR      = ((carR * carGain) + formR + ping) * envScale;
	var hCut      = Select.kr(row, [120.0, 58.0]);
	var lCut      = Select.kr(row, [(1950.0 + (enS * 650.0)).clip(1800.0, 2650.0), 2200.0]);
	sigL = LeakDC.ar(LPF.ar(HPF.ar((sigL * 0.78).tanh, hCut), lCut));
	sigR = LeakDC.ar(LPF.ar(HPF.ar((sigR * 0.78).tanh, hCut), lCut));
	Out.ar(outBus, Balance2.ar(sigL, sigR, panS, wtS * 0.17 * polyS * pinkTilt * lifeEnv));
}).add;

// 3. Calibrated Warm Classic Resonz Kelvin-Wave Soliton Voice
SynthDef(\ergoSoliton, { |outBus = 0, fStart = 164.8, fEnd = 123.6, dur = 1.1,
	panStart = -0.25, panEnd = 0.25, spin = 0.5, chi = 1, level = 0.22|
	var prog     = Line.kr(0.0, 1.0, dur);
	var env      = EnvGen.ar(
		Env([0.0, 0.85, 1.0, 0.0], [0.32, 0.26, 0.42] * dur, [-1.6, 0.0, -2.2]),
		doneAction: 2
	);
	var bell     = (prog * pi).sin.max(0.0);
	var shape    = (0.28 * bell) + (0.72 * bell.squared);
	var air      = LPF.ar(HPF.ar(PinkNoise.ar(0.24), 78.0), 2350.0) * (0.44 + (0.56 * bell));
	var fb       = 0.24 + (spin.clip(0.04, 1.15) * 0.26);
	var chiRatio = Select.kr(chi >= 0, [1.4142, 1.4983]);
	var fA       = fStart.clip(45.0, 2400.0);
	var fB       = fEnd.clip(45.0, 2400.0);
	var sA1      = SinOscFB.ar(fA, fb);
	var sA2      = SinOscFB.ar(fA * 1.4983, fb);
	var sB1      = SinOscFB.ar(fB, fb);
	var sB2      = SinOscFB.ar(fB * chiRatio, fb);
	var inA      = air + ((sA1 + sA2) * 0.088) + (sB1 * 0.024);
	var inB      = air + ((sB1 + sB2) * 0.088) + (sA1 * 0.024);
	var mA = (Resonz.ar(inA, (fA * 1.0000).clip(48.0, 5200.0), 0.045) * 2.35) +
		(Resonz.ar(inA, (fA * 1.4983).clip(48.0, 5200.0), 0.033) * 1.45) +
		(Resonz.ar(inA, (fA * 2.1189).clip(48.0, 5200.0), 0.027) * 0.92);
	var mB = (Resonz.ar(inB, (fB * 1.0000).clip(48.0, 5200.0), 0.045) * 2.35) +
		(Resonz.ar(inB, (fB * chiRatio).clip(48.0, 5200.0), 0.033) * 1.45) +
		(Resonz.ar(inB, (fB * 2.1189).clip(48.0, 5200.0), 0.027) * 0.92);
	var xfade    = (prog / 0.82).clip(0.0, 1.0);
	var morph    = (mA * (1.0 - xfade)) + (mB * xfade);
	var apCut    = (280.0 + (shape * (860.0 + (spin * 900.0)))).clip(220.0, 3200.0);
	var sig      = LPF.ar((morph * 1.44).tanh, apCut);
	sig = BHiPass.ar(sig, 75.0, 1.0 / 0.64) * 1.28 * env;
	sig = LeakDC.ar(sig) * level;
	Out.ar(outBus, Pan2.ar(sig, panStart + ((panEnd - panStart) * prog)));
}).add;

// 4. 10-Archetype 4-Mode Topological Semaphore Seal Voice
SynthDef(\ergoSeal, { |outBus = 0, freq = 164.8, mode = 0, elem = 0, dur = 1.35, pan = 0.0, level = 0.28|
	var attT = 0.22.min(dur * 0.34);
	var env  = EnvGen.ar(
		Env([0.0, 0.90, 0.0], [attT, (dur - attT).max(0.2)], [-1.4, -2.3]),
		doneAction: 2
	);
	var f0   = freq.clip(48.0, 2000.0);
	var r2   = Select.kr(elem, [1.2500, 1.4142, 1.3333, 1.0667, 1.2500, 1.1892, 1.5000, 1.1250, 1.5000, 1.3333]);
	var r3   = Select.kr(elem, [1.4983, 1.7818, 1.6000, 1.4142, 1.4983, 1.4983, 2.0000, 1.4983, 2.2449, 1.7500]);
	var r4   = Select.kr(elem, [2.0000, 2.3784, 2.1333, 1.8750, 2.0000, 2.1189, 2.6667, 2.2500, 3.0000, 2.5000]);
	var lCut = Select.kr(elem, [2200.0, 2300.0, 2400.0, 1450.0, 2600.0, 1950.0, 3100.0, 2350.0, 3400.0, 2900.0]);
	var rq   = Select.kr(elem, [0.024, 0.026, 0.022, 0.034, 0.020, 0.026, 0.019, 0.030, 0.018, 0.023]);
	var det  = 1.0 + (((mode % 7) - 3.0) * 0.0035);
	var s1   = SinOscFB.ar(f0, 0.28);
	var s2   = SinOscFB.ar(f0 * r3 * det, 0.30);
	var exc  = LPF.ar(HPF.ar(PinkNoise.ar(0.16), 110.0), 1900.0) + ((s1 + s2) * 0.09);
	var modes =
		(Resonz.ar(exc, f0.clip(75.0, 4600.0), rq) * 2.0) +
		(Resonz.ar(exc, (f0 * r2 * det).clip(75.0, 4600.0), rq) * 1.35) +
		(Resonz.ar(exc, (f0 * r3).clip(75.0, 4600.0), rq) * 1.60) +
		(Resonz.ar(exc, (f0 * r4 * det).clip(75.0, 4600.0), rq) * 1.10);
	var sig = LPF.ar(HPF.ar((modes * 1.26).tanh, 95.0), lCut) * env;
	sig = LeakDC.ar(sig) * level;
	Out.ar(outBus, Pan2.ar(sig, pan.clip(-0.85, 0.85)));
}).add;

// 5. Master Spatial Conditioning, 4-Stage Chamber & Cavern-Compensated 2x2 FDN
SynthDef(\ergoSpatialCavern, { |outBus = 0, upperIn = 0, lowerIn = 0, solitonIn = 0, sealIn = 0,
	upperGain = 0.88, lowerGain = 0.94, solitonGain = 0.52, cavernGain = 0.34, cryo = 0.0|
	var upG  = Lag.kr(upperGain, 0.06);
	var loG  = Lag.kr(lowerGain, 0.06);
	var soG  = Lag.kr(solitonGain, 0.06);
	var cavG = Lag.kr(cavernGain, 0.06);
	var cryS = Lag.kr(cryo, 0.35);

	var up = In.ar(upperIn, 2) * upG;
	var lo = In.ar(lowerIn, 2) * loG;
	var so = In.ar(solitonIn, 2) * soG;
	var se = In.ar(sealIn, 2) * soG;

	var solDryScale = 0.48 - (cavG * 0.10);
	var solChamSend = 0.35 - (cavG * 0.06);
	var solCavSend  = 0.56 / (1.0 + (cavG * 0.75));

	var dry   = (up + lo + (so * solDryScale) + (se * 0.45)) * 0.72;
	var lo160 = HPF.ar(lo, 160.0);
	var lo190 = HPF.ar(lo, 190.0);
	var ch    = DelayN.ar((up * 0.24) + (lo160 * 0.14) + (so * solChamSend) + (se * 0.36), 0.05, 0.019);
	var fbIn, tankIn, dTimeL, dTimeR, tOutL, tOutR, rotL, rotR, wet, cav, mast, mono, subEnv, midEnv, cavEnv;

	ch = HPF.ar(LPF.ar(ch, 3400.0), 155.0);
	[[0.0137, 0.0149], [0.0211, 0.0227], [0.0293, 0.0311], [0.0379, 0.0401]].do { |pair|
		ch = [AllpassC.ar(ch[0], 0.05, pair[0], 0.26), AllpassC.ar(ch[1], 0.05, pair[1], 0.26)];
	};
	ch = LPF.ar(ch, 2800.0) * 0.28;

	tankIn = HPF.ar(LPF.ar((up * 0.40) + (lo190 * 0.22) + (so * solCavSend) + (se * 0.72), 4200.0), 130.0);
	tankIn = DelayN.ar(tankIn, 0.09, 0.041);
	[[0.0173, 0.0211], [0.0281, 0.0337], [0.0419, 0.0487]].do { |pair|
		tankIn = [AllpassC.ar(tankIn[0], 0.06, pair[0], 0.38), AllpassC.ar(tankIn[1], 0.06, pair[1], 0.38)];
	};

	fbIn   = LocalIn.ar(2);
	tankIn = tankIn + (fbIn * (0.84 + (cryS * 0.06)).min(0.91));
	dTimeL = 0.0743 + (SinOsc.kr(0.09, 0.0) * 0.0012);
	dTimeR = 0.0929 + (SinOsc.kr(0.11, 1.5) * 0.0012);
	tOutL  = DelayC.ar(tankIn[0], 0.16, dTimeL);
	tOutR  = DelayC.ar(tankIn[1], 0.16, dTimeR);

	rotL = (tOutL + tOutR) * 0.70710678;
	rotR = (tOutL - tOutR) * 0.70710678;
	wet  = LPF.ar(HPF.ar([rotL, rotR], 125.0), 2400.0 + (cryS * 1400.0));
	wet  = (LeakDC.ar(wet) * 1.12).tanh;
	LocalOut.ar(wet);

	cav  = wet * (cavG * 1.30);
	mast = Limiter.ar(HPF.ar((dry + ch + cav) * 0.84, 24.0), 0.92, 0.008);
	Out.ar(outBus, mast);

	mono   = (mast[0] + mast[1]) * 0.5;
	subEnv = Amplitude.kr(LPF.ar(mono, 120.0), 0.015, 0.14);
	midEnv = Amplitude.kr(Resonz.ar(mono, 900.0, 0.85), 0.015, 0.14);
	cavEnv = Amplitude.kr((cav[0].abs + cav[1].abs) * 0.5, 0.015, 0.14);
	SendReply.kr(Impulse.kr(20), '/ergoTelemetry', [subEnv, midEnv, cavEnv]);
}).add;

s.sync;

// 6. Bus, Group & Dynamic Variable-N Synth Lifecycle API
~ergoBuses = (
	upper:   Bus.audio(s, 2),
	lower:   Bus.audio(s, 2),
	soliton: Bus.audio(s, 2),
	seal:    Bus.audio(s, 2)
);

~ergoGroups = (
	src:   Group.head(s),
	trans: Group.after(s.defaultGroup),
	fx:    nil
);
~ergoGroups.trans.moveAfter(~ergoGroups.src);
~ergoGroups.fx = Group.after(~ergoGroups.trans);

~ergoReleaseNodeSynth = { |nd|
	if(nd.notNil and: { nd[\synth].notNil }) {
		var oldSyn = nd[\synth];
		nd[\synth] = nil;
		try { oldSyn.set(\gate, 0) } {};
	};
};

~ergoSpawnNodeSynth = { |nd|
	if(nd.notNil and: { ~ergoBuses.notNil } and: { ~ergoGroups.notNil }) {
		var nCur  = if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) { ~ergoLattice.nodes.size } { 8 };
		var polyS = (8.0 / nCur.max(4)).sqrt;
		if(nd[\synth].notNil) { ~ergoReleaseNodeSynth.value(nd) };
		nd[\synth] = Synth(\ergoAutopoiet, [
			\outBus,    if(nd.row == 0) { ~ergoBuses.upper } { ~ergoBuses.lower },
			\fundMidi,  ~ergoState[\fundMidi] ? 28,
			\row,       nd.row,
			\pan,       nd.pan,
			\spin,      nd.effSpin * nd.chi,
			\energy,    nd.energy,
			\weight,    nd.weight,
			\ratio,     nd.formRatio,
			\polyScale, polyS,
			\gate,      1
		], ~ergoGroups.src);
	};
	nd[\synth];
};

~ergoSyncAllNodeSynths = {
	if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) {
		~ergoLattice.nodes.do { |nd|
			if(nd[\synth].isNil) { ~ergoSpawnNodeSynth.value(nd) };
		};
		if(~ergoSynths.notNil) {
			~ergoSynths[\nodes] = ~ergoLattice.nodes.collect({ |nd| nd[\synth] });
		};
	};
};

~ergoSynths = (
	sub: Synth(\ergoSubFloor, [
		\outBus,   ~ergoBuses.lower,
		\fundMidi, ~ergoState[\fundMidi] ? 28,
		\orderR,   ~ergoLattice[\orderR] ? 0.62
	], ~ergoGroups.src),
	nodes: [],
	cavern: Synth(\ergoSpatialCavern, [
		\outBus,    0,
		\upperIn,   ~ergoBuses.upper,
		\lowerIn,   ~ergoBuses.lower,
		\solitonIn, ~ergoBuses.soliton,
		\sealIn,    ~ergoBuses.seal
	], ~ergoGroups.fx)
);
~ergoSyncAllNodeSynths.value;

~ergoTelemOsc = OSCFunc({ |msg|
	if(~ergoLattice.notNil) {
		~ergoLattice.subRms    = msg[3] ? 0.0;
		~ergoLattice.midRms    = msg[4] ? 0.0;
		~ergoLattice.cavernRms = msg[5] ? 0.0;
	};
}, '/ergoTelemetry', s.addr);

~ergoPushAudioBundle = {
	if(~ergoSynths.notNil and: { ~ergoState.notNil } and: { ~ergoLattice.notNil }) {
		var nodes     = ~ergoLattice.nodes;
		var nNodes    = nodes.size.max(1);
		var polyScale = (8.0 / nNodes.max(4)).sqrt;
		var torsSemis = ~ergoState.torsion * 7.0;
		var torsRatio = 2.0.pow(torsSemis / 12.0);
		var cryoFlag  = if((~ergoLattice.adiabaticTimer > 0.0) or: { (~ergoLattice[\fdnFlushTimer] ? 0.0) > 0.0 }) { 1.0 } { 0.0 };

		s.makeBundle(nil, {
			~ergoSynths.sub.set(
				\fundMidi,     ~ergoState.fundMidi,
				\orderR,       ~ergoLattice.orderR,
				\torsionSemis, torsSemis,
				\cryo,         cryoFlag,
				\quakeTrig,    0
			);
			nodes.do { |nd|
				var syn = nd[\synth];
				if(syn.notNil) {
					var md   = nd.mods;
					var glow = (if((md.shell > 0.0) or: { md.amp > 0.0 }) { 0.75 } { 0.0 }) +
						(if((md.impulse > 0.0) or: { md.impulseRecv > 0.0 }) { 1.1 } { 0.0 }) +
						(if((md.armorBreak > 0.0) or: { (md[\merger] ? 0.0) > 0.0 }) { 0.45 } { 0.0 });
					syn.set(
						\outBus,    if(nd.row == 0) { ~ergoBuses.upper } { ~ergoBuses.lower },
						\row,       nd.row,
						\fundMidi,  ~ergoState.fundMidi,
						\pan,       nd.pan,
						\spin,      nd.effSpin * nd.chi,
						\energy,    nd.energy,
						\pulse,     nd.phase.cos,
						\weight,    nd.weight,
						\ratio,     nd.formRatio * torsRatio,
						\modGlow,   glow,
						\polyScale, polyScale
					);
				};
			};
			~ergoSynths.cavern.set(
				\upperGain,   ~ergoState.upperGain,
				\lowerGain,   ~ergoState.lowerGain,
				\solitonGain, ~ergoState.solitonGain,
				\cavernGain,  ~ergoState.cavernGain,
				\cryo,        cryoFlag
			);
		});
	};
};

~ergoPlaySolitonSynth = { |nA, nB, durSec, isPhantom = false, nActive = 0|
	if(~ergoBuses.notNil and: { ~ergoGroups.notNil }) {
		var polyTrim = 1.0 / (1.0 + (nActive * 0.06)).sqrt;
		var e2       = (~ergoState.fundMidi + 12 + (~ergoState.torsion * 7.0)).midicps;
		Synth(\ergoSoliton, [
			\outBus,   ~ergoBuses.soliton,
			\fStart,   e2 * nA.formRatio,
			\fEnd,     e2 * nB.formRatio,
			\dur,      durSec,
			\panStart, nA.pan,
			\panEnd,   nB.pan,
			\spin,     nA.effSpin,
			\chi,      nA.chi,
			\level,    (if(isPhantom) { 0.15 } { 0.30 * nA.weight }) * polyTrim
		], ~ergoGroups.trans);
	};
};

~ergoPlaySealSynth = { |freq, mode = 0, elem = 0, dur = 1.30, pan = 0.0, level = 0.26|
	if(~ergoBuses.notNil and: { ~ergoGroups.notNil }) {
		Synth(\ergoSeal, [
			\outBus, ~ergoBuses.seal,
			\freq,   freq.clip(48.0, 2000.0),
			\mode,   mode,
			\elem,   elem,
			\dur,    dur,
			\pan,    pan.clip(-0.85, 0.85),
			\level,  level
		], ~ergoGroups.trans);
	};
};

~ergoTriggerSubQuake = {
	if(~ergoSynths.notNil and: { ~ergoSynths.sub.notNil }) {
		~ergoSynths.sub.set(\quakeTrig, 1);
	};
};

~ergoFreeAudioDSP = {
	if(~ergoTelemOsc.notNil) { ~ergoTelemOsc.free; ~ergoTelemOsc = nil };
	if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) {
		~ergoLattice.nodes.do { |nd| nd[\synth] = nil };
	};
	if(~ergoGroups.notNil) {
		[~ergoGroups.src, ~ergoGroups.trans, ~ergoGroups.fx].do { |g| if(g.notNil) { try { g.free } {} } };
		~ergoGroups = nil;
	};
	if(~ergoBuses.notNil) {
		~ergoBuses.do { |b| try { b.free } {} };
		~ergoBuses = nil;
	};
	~ergoSynths = nil;
};
)
