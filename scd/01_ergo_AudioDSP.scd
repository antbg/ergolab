// =========================================================================
// 01_ergo_AudioDSP.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N SCSYNTH AUDIO DSP & CAVERN FDN
// (AMBIENT BRONZE VOICING + LOWER-REGISTER CHEST + LOOKAHEAD MASTERING)
//
// Preserves 100% of Lower-Register hum, Resonz solitons, seals, Cavern FDN,
// and wavefield physics while delivering full-bodied loudness with zero clips:
//   1. Pitch-Keyed Chowning Bronze FM Scaling (`fmTilt`) + Smooth FM Ceiling:
//      Keeps 1st/2nd metallic tritone (sqrt(2)) & fifth (3/2) sidebands lush
//      while preventing >2.5 kHz glare and high-glow SinOscFB splatter.
//   2. Lower-Register Harmonic Chest Exciter (`chestBlend`) & Sub-Anchor:
//      Reinforces Lower-Register fundamentals (41..155 Hz) with phase-locked
//      2*f0 & 3*f0 bronze chest harmonics (95..465 Hz) + explicit row gain
//      so bass projects deep authority on any speaker without cone bottoming.
//   3. Clickless Dual-Bus Row Morphing (`upperBus` <-> `lowerBus` via `rowS`)
//      & Micro-Dispersed Transient Volleys: eliminates C0 bus/filter jumps and
//      prevents 16x coherent Dirac phase spikes on simultaneous semaphores.
//   4. K-Weighted True-Lookahead Dynamics, Transient Ceiling & Passive FDN:
//      High-passed optical sidechains prevent low bass from self-ducking;
//      lookahead transient isolation (`so` + `se`) & passive FDN (`<= 0.87`)
//      eliminate semaphore clipping/fuzz under WASAPI 100% OS volume.
// =========================================================================

(
var bootAudioDSP = {
	if(~ergoFreeAudioDSP.notNil) { ~ergoFreeAudioDSP.value };

	// 1. Sub-Harmonic Substrate Floor (Tight E1 = 41.2 Hz + Rich E2/B1/B2 Upper-Bass Chest + Tectonic Quake)
	SynthDef(\ergoSubFloor, { |outBus = 0, fundMidi = 28, orderR = 0.62, torsionSemis = 0.0, cryo = 0.0, quakeTrig = 0|
		var ordS     = Lag.kr(orderR, 0.35);
		var torS     = Lag.kr(torsionSemis, 0.12);
		var cryS     = Lag.kr(cryo, 0.35);
		var qEnv     = Decay2.kr(Trig1.kr(quakeTrig, 0.02), 0.034, 0.90);
		var fundE1   = (fundMidi + (torS * 0.25)).midicps.clip(32.0, 110.0);
		var subSin   = SinOsc.ar(fundE1 * (1.0 - (qEnv * 0.05))) * (0.36 + (ordS * 0.18) + (qEnv * 0.22));
		var octE2    = SinOsc.ar((fundE1 * 2.0) * (1.0 - (qEnv * 0.04))) * (0.48 + (ordS * 0.24) + (qEnv * 0.28));
		var twelB2   = SinOsc.ar((fundE1 * 3.0) * (1.0 - (qEnv * 0.03))) * (0.22 + (ordS * 0.14) + (qEnv * 0.16));
		var fbB1     = 0.30 + ((1.0 - ordS) * 0.34);
		var fB1      = fundE1 * 1.4983;
		var b1L      = SinOscFB.ar(fB1 - 0.14, fbB1) * 0.42;
		var b1R      = SinOscFB.ar(fB1 + 0.14, fbB1) * 0.42;
		var subRq    = (0.08 - (cryS * 0.04)).max(0.025);
		var filtN    = LPF.ar(HPF.ar(PinkNoise.ar(0.16 + (qEnv * 0.24)), 60.0), 390.0);
		var subRes   = (
			Resonz.ar(filtN, (fundE1 * 2.0).clip(65.0, 420.0), subRq) +
			Resonz.ar(filtN, (fundE1 * 3.0).clip(85.0, 460.0), subRq) +
			(Resonz.ar(filtN, (fundE1 * 4.0).clip(110.0, 520.0), subRq) * 0.70)
		) * 1.25;
		var rawL     = (subSin + octE2 + twelB2 + b1L + subRes) * 0.80;
		var rawR     = (subSin + octE2 + twelB2 + b1R + subRes) * 0.80;
		var sig      = [
			rawL / (1.0 + (rawL * 0.70).squared).sqrt,
			rawR / (1.0 + (rawR * 0.70).squared).sqrt
		];
		sig = LeakDC.ar(HPF.ar(LPF.ar(sig, 250.0 + (ordS * 165.0) + (qEnv * 100.0)), 36.0)) * 0.82;
		Out.ar(outBus, sig);
	}).add;

	// 2. Persistent Relativistic Vortex Autopoiet (Dual-Bus Morph + Lower Chest + Bronze Voicing)
	SynthDef(\ergoAutopoiet, { |upperBus = 0, lowerBus = 0, fundMidi = 28, row = 0, pan = 0.0,
		spin = 0.52, energy = 0.35, pulse = 0.0, weight = 1.0, ratio = 1.0,
		modGlow = 0.0, polyScale = 1.0, gate = 1|
		var lifeEnv    = EnvGen.kr(Env.asr(0.18, 1.0, 0.28, -2.0), gate, doneAction: 2);
		var rowS       = Lag.kr(row.clip(0.0, 1.0), 0.16);
		var spS        = Lag.kr(spin, 0.06);
		var enS        = Lag.kr(energy, 0.06);
		var puS        = Lag.kr(pulse, 0.06);
		var wtS        = Lag.kr(weight, 0.12);
		var rtS        = Lag.kr(ratio, 0.12);
		var glS        = Lag.kr(modGlow, 0.08);
		var panS       = Lag.kr(pan, 0.08);
		var polyS      = Lag.kr(polyScale, 0.15);
		var harmRatio  = Lag.kr(Select.kr(spS >= 0.0, [1.4142, 1.4983]), 0.12);
		var spinMag    = spS.abs.clip(0.04, 1.2);
		var baseE2     = (fundMidi + 12).midicps;
		var f0         = (baseE2 * rtS).clip(38.0, 2600.0);

		// Equal-loudness, Upper sub-anchor & Lower harmonic chest projection (95..465 Hz)
		var fmTilt     = (180.0 / f0.max(180.0)).pow(0.56);
		var pinkTilt   = (220.0 / f0.max(220.0)).pow(0.38);
		var subBlend   = ((f0 - 220.0) / 340.0).clip(0.0, 0.62);
		var chestBlend = ((235.0 - f0) / 160.0).clip(0.0, 0.76) * (0.22 + (0.78 * rowS));

		// Smooth rational FM index & feedback bounds prevent chaotic SinOscFB bursts at peak glow
		var rawModIdx  = (0.28 + (enS * 1.30) + (glS * 0.78)) * (0.55 + (spinMag * 0.62)) * fmTilt;
		var modIdx     = rawModIdx / (1.0 + (rawModIdx * 0.18));
		var modFreq    = (f0 * harmRatio).clip(42.0, 5200.0);
		var modFb      = ((0.22 + (enS * 0.32)) * (0.45 + (0.55 * fmTilt))).clip(0.08, 0.56);
		var pm         = SinOscFB.ar(modFreq, modFb) * modIdx;

		var carMainL   = SinOsc.ar(f0 + (spS * 0.35), pm);
		var carMainR   = SinOsc.ar(f0 - (spS * 0.35), pm);
		var carSubL    = SinOsc.ar((f0 * 0.5) + (spS * 0.22), pm * 0.68);
		var carSubR    = SinOsc.ar((f0 * 0.5) - (spS * 0.22), pm * 0.68);
		var carChestL  = (SinOsc.ar((f0 * 2.0).min(2400.0) + (spS * 0.40), pm * 0.74) * 0.78) +
			(SinOsc.ar((f0 * 3.0).min(3200.0) + (spS * 0.48), pm * 0.46) * 0.38);
		var carChestR  = (SinOsc.ar((f0 * 2.0).min(2400.0) - (spS * 0.40), pm * 0.74) * 0.78) +
			(SinOsc.ar((f0 * 3.0).min(3200.0) - (spS * 0.48), pm * 0.46) * 0.38);
		var mainScale  = (1.0 - (subBlend * 0.44)) * (1.0 - (chestBlend * 0.26));
		var carL       = (carMainL * mainScale) + (carSubL * subBlend * 0.78) + (carChestL * chestBlend);
		var carR       = (carMainR * mainScale) + (carSubR * subBlend * 0.78) + (carChestR * chestBlend);

		var dustBurst  = Decay2.ar(Dust.ar(0.6 + (spinMag * 4.5)), 0.004, 0.045) * PinkNoise.ar(0.24);
		var pingF      = (f0 * (2.0 + (puS * 0.12))).clip(95.0, 2200.0);
		var pingQ      = (0.055 - (glS * 0.015)).clip(0.024, 0.085);
		var pingBleed  = 0.06 * (fmTilt * fmTilt);
		var ping       = Resonz.ar(dustBurst + ((carMainL + carMainR) * pingBleed), pingF, pingQ) * (2.1 * fmTilt);

		// Continuous C1 row interpolation eliminates filter & bus clicks during Deque push/pop/buoyancy
		var rawThroat  = f0 * (1.75 + (enS * 2.25) + (puS * 0.45));
		var thrUp      = (220.0 + ((rawThroat - 220.0).max(0.0) * 0.48)).clip(180.0, 1750.0);
		var thrLo      = rawThroat.clip(125.0, 2300.0);
		var throatF    = thrUp + ((thrLo - thrUp) * rowS);
		var throatRq   = 0.44 + ((0.35 - 0.44) * rowS);
		var fgUp       = 1.05 * fmTilt.sqrt;
		var formGain   = fgUp + ((1.52 - fgUp) * rowS);
		var formInL    = carL / (1.0 + (carL * 0.75).squared).sqrt;
		var formInR    = carR / (1.0 + (carR * 0.75).squared).sqrt;
		var formL      = Resonz.ar(formInL, throatF, throatRq) * formGain;
		var formR      = Resonz.ar(formInR, throatF, throatRq) * formGain;

		var envScale   = 0.47 + (enS * 0.30);
		var carGain    = 0.49 + (puS * 0.14);
		var sigL       = ((carL * carGain) + formL + ping) * envScale;
		var sigR       = ((carR * carGain) + formR + ping) * envScale;
		var hCut       = 120.0 + ((64.0 - 120.0) * rowS);
		var lCutUp     = (1950.0 + (enS * 650.0)).clip(1800.0, 2650.0);
		var lCut       = lCutUp + ((2350.0 - lCutUp) * rowS);
		var rowGain    = 0.35 + (0.21 * rowS);
		var voiceOut;

		sigL = sigL / (1.0 + (sigL * 0.68).squared).sqrt;
		sigR = sigR / (1.0 + (sigR * 0.68).squared).sqrt;
		sigL = LeakDC.ar(LPF.ar(HPF.ar(sigL, hCut), lCut));
		sigR = LeakDC.ar(LPF.ar(HPF.ar(sigR, hCut), lCut));
		voiceOut = Balance2.ar(sigL, sigR, panS, wtS * rowGain * polyS * pinkTilt * lifeEnv);

		Out.ar(upperBus, voiceOut * (1.0 - rowS).sqrt);
		Out.ar(lowerBus, voiceOut * rowS.sqrt);
	}).add;

	// 3. Calibrated Warm Classic Resonz Kelvin-Wave Soliton Voice (Micro-Dispersed Zero-Spike Volley)
	SynthDef(\ergoSoliton, { |outBus = 0, fStart = 164.8, fEnd = 123.6, dur = 1.1,
		panStart = -0.25, panEnd = 0.25, spin = 0.5, chi = 1, level = 0.22|
		var durSafe  = dur.max(0.24);
		var microDly = Rand(0.0, 0.011);
		var microDet = Rand(0.9982, 1.0018);
		var prog     = Line.kr(0.0, 1.0, durSafe);
		var env      = EnvGen.ar(
			Env([0.0, 0.85, 1.0, 0.0], [0.32, 0.26, 0.42] * durSafe, [-1.6, 0.0, -2.2]),
			doneAction: 2
		);
		var bell     = (prog * pi).sin.max(0.0);
		var shape    = (0.28 * bell) + (0.72 * bell.squared);
		var air      = LPF.ar(HPF.ar(PinkNoise.ar(0.24), 78.0), 2350.0) * (0.44 + (0.56 * bell));
		var fb       = 0.24 + (spin.clip(0.04, 1.15) * 0.22);
		var chiRatio = Select.kr(chi >= 0, [1.4142, 1.4983]);
		var fA       = (fStart * microDet).clip(45.0, 2400.0);
		var fB       = (fEnd * microDet).clip(45.0, 2400.0);
		var sA1      = SinOscFB.ar(fA, fb);
		var sA2      = SinOscFB.ar(fA * 1.4983, fb);
		var sB1      = SinOscFB.ar(fB, fb);
		var sB2      = SinOscFB.ar(fB * chiRatio, fb);
		var inA      = air + ((sA1 + sA2) * 0.086) + (sB1 * 0.024);
		var inB      = air + ((sB1 + sB2) * 0.086) + (sA1 * 0.024);
		var mA = (Resonz.ar(inA, (fA * 1.0000).clip(48.0, 5200.0), 0.045) * 2.35) +
			(Resonz.ar(inA, (fA * 1.4983).clip(48.0, 5200.0), 0.033) * 1.45) +
			(Resonz.ar(inA, (fA * 2.1189).clip(48.0, 5200.0), 0.027) * 0.92);
		var mB = (Resonz.ar(inB, (fB * 1.0000).clip(48.0, 5200.0), 0.045) * 2.35) +
			(Resonz.ar(inB, (fB * chiRatio).clip(48.0, 5200.0), 0.033) * 1.45) +
			(Resonz.ar(inB, (fB * 2.1189).clip(48.0, 5200.0), 0.027) * 0.92);
		var xfade    = (prog / 0.82).clip(0.0, 1.0);
		var morph    = ((mA * (1.0 - xfade)) + (mB * xfade)) * 1.32;
		var apCut    = (280.0 + (shape * (860.0 + (spin * 900.0)))).clip(220.0, 3200.0);
		var softM    = morph / (1.0 + (morph * 0.72).squared).sqrt;
		var sig      = LPF.ar(softM, apCut);
		sig = HPF.ar(sig, 75.0) * 1.50 * env;
		sig = DelayN.ar(LeakDC.ar(sig) * level, 0.014, microDly);
		Out.ar(outBus, Pan2.ar(sig, panStart + ((panEnd - panStart) * prog)));
	}).add;

	// 4. 10-Archetype 4-Mode Topological Semaphore Seal Voice (Smooth Rational Bell + Volley Dispersion)
	SynthDef(\ergoSeal, { |outBus = 0, freq = 164.8, mode = 0, elem = 0, dur = 1.35, pan = 0.0, level = 0.28|
		var durSafe  = dur.max(0.28);
		var microDly = Rand(0.0, 0.009);
		var microDet = Rand(0.9986, 1.0014);
		var attT     = 0.22.min(durSafe * 0.34);
		var env      = EnvGen.ar(
			Env([0.0, 0.90, 0.0], [attT, (durSafe - attT).max(0.20)], [-1.4, -2.3]),
			doneAction: 2
		);
		var f0   = (freq * microDet).clip(48.0, 2000.0);
		var r2   = Select.kr(elem, [1.2500, 1.4142, 1.3333, 1.0667, 1.2500, 1.1892, 1.5000, 1.1250, 1.5000, 1.3333]);
		var r3   = Select.kr(elem, [1.4983, 1.7818, 1.6000, 1.4142, 1.4983, 1.4983, 2.0000, 1.4983, 2.2449, 1.7500]);
		var r4   = Select.kr(elem, [2.0000, 2.3784, 2.1333, 1.8750, 2.0000, 2.1189, 2.6667, 2.2500, 3.0000, 2.5000]);
		var lCut = Select.kr(elem, [2200.0, 2300.0, 2400.0, 1450.0, 2600.0, 1950.0, 3100.0, 2350.0, 3300.0, 2900.0]);
		var rq   = Select.kr(elem, [0.024, 0.026, 0.022, 0.034, 0.020, 0.026, 0.019, 0.030, 0.019, 0.023]);
		var det  = 1.0 + (((mode % 7) - 3.0) * 0.0035);
		var s1   = SinOscFB.ar(f0, 0.26);
		var s2   = SinOscFB.ar(f0 * r3 * det, 0.28);
		var exc  = LPF.ar(HPF.ar(PinkNoise.ar(0.16), 110.0), 1900.0) + ((s1 + s2) * 0.088);
		var modes = (
			(Resonz.ar(exc, f0.clip(75.0, 4600.0), rq) * 2.0) +
			(Resonz.ar(exc, (f0 * r2 * det).clip(75.0, 4600.0), rq) * 1.35) +
			(Resonz.ar(exc, (f0 * r3).clip(75.0, 4600.0), rq) * 1.60) +
			(Resonz.ar(exc, (f0 * r4 * det).clip(75.0, 4600.0), rq) * 1.10)
		) * 1.24;
		var softM = modes / (1.0 + (modes * 0.68).squared).sqrt;
		var sig   = LPF.ar(HPF.ar(softM, 95.0), lCut) * 1.22 * env;
		sig = DelayN.ar(LeakDC.ar(sig) * level, 0.012, microDly);
		Out.ar(outBus, Pan2.ar(sig, pan.clip(-0.85, 0.85)));
	}).add;

	// 5. Master Spatial Conditioning, K-Weighted Lookahead Dynamics, Passive 2x2 FDN & True-Peak Limiter
	SynthDef(\ergoSpatialCavern, { |outBus = 0, upperIn = 0, lowerIn = 0, solitonIn = 0, sealIn = 0,
		upperGain = 0.88, lowerGain = 0.94, solitonGain = 0.52, cavernGain = 0.34, cryo = 0.0|
		var upG  = Lag.kr(upperGain, 0.06);
		var loG  = Lag.kr(lowerGain, 0.06);
		var soG  = Lag.kr(solitonGain, 0.06);
		var cavG = Lag.kr(cavernGain, 0.06);
		var cryS = Lag.kr(cryo, 0.35);

		// Independent lookahead register levelers + per-bus ceilings: Lower Reg NEVER ducks Upper Reg!
		var upRaw  = In.ar(upperIn, 2) * upG;
		var loRaw  = HPF.ar(In.ar(lowerIn, 2) * loG, 38.0);
		var upCtl  = upRaw[0].abs.max(upRaw[1].abs);
		var loSc   = HPF.ar(loRaw, 125.0);
		var loCtl  = (loSc[0].abs.max(loSc[1].abs) * 0.72) + (loRaw[0].abs.max(loRaw[1].abs) * 0.32);
		var up     = Limiter.ar(Compander.ar(DelayN.ar(upRaw, 0.016, 0.012), upCtl, 0.52, 1.0, 0.46, 0.016, 0.24) * 1.22, 0.76, 0.018);
		var lo     = Limiter.ar(Compander.ar(DelayN.ar(loRaw, 0.018, 0.014), loCtl, 0.52, 1.0, 0.44, 0.018, 0.28) * 1.42, 0.82, 0.022);

		// Lookahead transient cushion + dedicated pre-bed ceiling so multi-semaphore bursts NEVER slam master
		var soRaw  = In.ar(solitonIn, 2) * soG;
		var seRaw  = In.ar(sealIn, 2) * soG;
		var trSum  = soRaw + seRaw;
		var trCtl  = trSum[0].abs.max(trSum[1].abs);
		var so     = Limiter.ar(Compander.ar(DelayN.ar(soRaw, 0.014, 0.010), trCtl, 0.40, 1.0, 0.30, 0.014, 0.18), 0.48, 0.008);
		var se     = Limiter.ar(Compander.ar(DelayN.ar(seRaw, 0.014, 0.010), trCtl, 0.40, 1.0, 0.30, 0.014, 0.18), 0.44, 0.008);

		var solDryScale = 0.50 - (cavG * 0.10);
		var solChamSend = 0.36 - (cavG * 0.06);
		var solCavSend  = 0.56 / (1.0 + (cavG * 0.75));

		var dry   = (up + lo + (so * solDryScale) + (se * 0.48)) * 0.98;
		var lo145 = HPF.ar(lo, 145.0);
		var lo175 = HPF.ar(lo, 175.0);
		var ch    = DelayN.ar((up * 0.24) + (lo145 * 0.22) + (so * solChamSend) + (se * 0.36), 0.05, 0.019);
		var fbIn, tankIn, dTimeL, dTimeR, tOutL, tOutR, rotL, rotR, wet, cav;
		var mixBus, mixSc, mixCtl, glued, mast, bootLin, bootGain, mono, subEnv, midEnv, cavEnv;

		ch = HPF.ar(LPF.ar(ch, 3400.0), 140.0);
		[[0.0137, 0.0149], [0.0211, 0.0227], [0.0293, 0.0311], [0.0379, 0.0401]].do { |pair|
			ch = [AllpassC.ar(ch[0], 0.05, pair[0], 0.26), AllpassC.ar(ch[1], 0.05, pair[1], 0.26)];
		};
		ch = LPF.ar(ch, 2800.0) * 0.33;

		tankIn = HPF.ar(LPF.ar((up * 0.40) + (lo175 * 0.30) + (so * solCavSend) + (se * 0.65), 4200.0), 125.0);
		tankIn = DelayN.ar(tankIn, 0.09, 0.041);
		[[0.0173, 0.0211], [0.0281, 0.0337], [0.0419, 0.0487]].do { |pair|
			tankIn = [AllpassC.ar(tankIn[0], 0.06, pair[0], 0.38), AllpassC.ar(tankIn[1], 0.06, pair[1], 0.38)];
		};

		// Strictly passive 2x2 Hadamard FDN (loop gain <= 0.87 < 1.0 even under ADI-CRYO / FDN-FLS!)
		fbIn   = LocalIn.ar(2);
		tankIn = tankIn + (fbIn * (0.82 + (cryS * 0.05)).min(0.87));
		dTimeL = 0.0743 + (SinOsc.kr(0.09, 0.0) * 0.0012);
		dTimeR = 0.0929 + (SinOsc.kr(0.11, 1.5) * 0.0012);
		tOutL  = DelayC.ar(tankIn[0], 0.16, dTimeL);
		tOutR  = DelayC.ar(tankIn[1], 0.16, dTimeR);

		rotL = (tOutL + tOutR) * 0.70710678;
		rotR = (tOutL - tOutR) * 0.70710678;
		wet  = LeakDC.ar(LPF.ar(HPF.ar([rotL, rotR], 120.0), 2400.0 + (cryS * 1300.0)));
		wet  = wet / (1.0 + (wet * 0.55).squared).sqrt;
		LocalOut.ar(wet);

		cav = wet * (cavG * 1.38);

		// Cone-safe 34 Hz subsonic filter + high-threshold K-weighted lookahead glue + -1.1 dBTP ceiling + C1 Hermite soft-start
		bootLin  = Line.kr(0.0, 1.0, 0.18);
		bootGain = (bootLin * bootLin) * (3.0 - (2.0 * bootLin));
		mixBus = LeakDC.ar(HPF.ar(HPF.ar((dry + ch + cav) * 1.26, 28.0), 34.0));
		mixSc  = HPF.ar(mixBus, 165.0);
		mixCtl = (mixSc[0].abs.max(mixSc[1].abs) * 0.78) + (mixBus[0].abs.max(mixBus[1].abs) * 0.28);
		glued  = Compander.ar(DelayN.ar(mixBus, 0.022, 0.016), mixCtl, 0.68, 1.0, 0.38, 0.018, 0.26) * 1.06;
		mast   = Limiter.ar(glued, 0.88, 0.022) * bootGain;
		Out.ar(outBus, mast);

		// Keep HUD & Vulkan audio-reactive telemetry calibrated to nominal display range
		mono   = (mast[0] + mast[1]) * 0.25;
		subEnv = Amplitude.kr(LPF.ar(mono, 120.0), 0.015, 0.14);
		midEnv = Amplitude.kr(Resonz.ar(mono, 900.0, 0.85), 0.015, 0.14);
		cavEnv = Amplitude.kr((cav[0].abs + cav[1].abs) * 0.28, 0.015, 0.14);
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
			var nCur      = if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) { ~ergoLattice.nodes.size } { 8 };
			var polyS     = (8.0 / nCur.max(4)).sqrt;
			var torsSemis = if(~ergoState.notNil) { (~ergoState.torsion ? 0.0) * 7.0 } { 0.0 };
			var torsRatio = 2.0.pow(torsSemis / 12.0);
			if(nd[\synth].notNil) { ~ergoReleaseNodeSynth.value(nd) };
			nd[\synth] = Synth(\ergoAutopoiet, [
				\upperBus,  ~ergoBuses.upper,
				\lowerBus,  ~ergoBuses.lower,
				\fundMidi,  if(~ergoState.notNil) { ~ergoState[\fundMidi] ? 28 } { 28 },
				\row,       nd.row,
				\pan,       nd.pan,
				\spin,      nd.effSpin * nd.chi,
				\energy,    nd.energy,
				\pulse,     (nd.phase ? 0.0).cos,
				\weight,    nd.weight,
				\ratio,     nd.formRatio * torsRatio,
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

	// Atomic single-bundle spawn with cavern master soft-start armed first so boot respects live faders with zero thump
	~ergoSynths = (sub: nil, nodes: [], cavern: nil);
	s.makeBundle(nil, {
		~ergoSynths[\cavern] = Synth(\ergoSpatialCavern, [
			\outBus,      0,
			\upperIn,     ~ergoBuses.upper,
			\lowerIn,     ~ergoBuses.lower,
			\solitonIn,   ~ergoBuses.soliton,
			\sealIn,      ~ergoBuses.seal,
			\upperGain,   if(~ergoState.notNil) { ~ergoState.upperGain ? 0.88 } { 0.88 },
			\lowerGain,   if(~ergoState.notNil) { ~ergoState.lowerGain ? 0.94 } { 0.94 },
			\solitonGain, if(~ergoState.notNil) { ~ergoState.solitonGain ? 0.52 } { 0.52 },
			\cavernGain,  if(~ergoState.notNil) { ~ergoState.cavernGain ? 0.34 } { 0.34 }
		], ~ergoGroups.fx);
		~ergoSynths[\sub] = Synth(\ergoSubFloor, [
			\outBus,       ~ergoBuses.lower,
			\fundMidi,     if(~ergoState.notNil) { ~ergoState[\fundMidi] ? 28 } { 28 },
			\orderR,       if(~ergoLattice.notNil) { ~ergoLattice[\orderR] ? 0.62 } { 0.62 },
			\torsionSemis, if(~ergoState.notNil) { (~ergoState.torsion ? 0.0) * 7.0 } { 0.0 }
		], ~ergoGroups.src);
		~ergoSyncAllNodeSynths.value;
	});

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
							\upperBus,  ~ergoBuses.upper,
							\lowerBus,  ~ergoBuses.lower,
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
};

// Supports both synchronous sequential boot from 00_ergo_Main.scd AND direct live hot-reload in SC IDE!
if(thisThread.isKindOf(Routine)) {
	bootAudioDSP.value;
} {
	Routine({
		bootAudioDSP.value;
		"[ERGO-AUDIO] Hot-reloaded Lower-Register Chest + Lookahead Mastering DSP live!".postln;
	}).play(SystemClock);
};
)
