// =========================================================================
// 03_ergo_PhysicsEngine.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N 60 Hz KURAMOTO, GAUGE & VFX ENGINE
//
// Dynamically adapts to live Deque expansion & contraction (N = 2..16):
//   - Normalizes Kuramoto order parameter R = |sum e^{i phi}| / N and scales
//     active soliton polyphony ceiling with N.
//   - Auto-guards adjacency & Berry gauge matrices across asynchronous push/pop
//     mutations so 60 Hz integration never encounters out-of-bounds indices.
//   - Computes exact Z_2 anti-phase parity for N = 2 dimers and branch-cut-free
//     complex Bloch winding charge m around `cycleOrder` for N >= 3.
// =========================================================================

(
var emitSoliton, fireOptimalFrom, stepPhysics;

if(~ergoStopPhysics.notNil) { ~ergoStopPhysics.value };

~ergoActiveRelays = ~ergoActiveRelays ? IdentityDictionary.new;
~ergoGuiFpsDiv    = ~ergoGuiFpsDiv ? 1; // 1 = 60 FPS Qt6 Radar (backpressure-latched)

// -------------------------------------------------------------------------
// 1. VARIABLE-N UNITARY SOLITON DISPATCHER & LIGHTNING-ADMITTANCE ROUTER
// -------------------------------------------------------------------------
emitSoliton = { |srcIdx, dstIdx, energyAmt, isPhantom = false, isImpulse = false, customCol = nil, speedScale = 1.0|
	var nodes   = ~ergoLattice.nodes;
	var nNodes  = nodes.size;
	var nActive = ~ergoLattice.solitons.size;
	var maxSol  = (nNodes * 4).clip(16, 48);

	if((nActive < maxSol) and: { srcIdx != dstIdx } and: { srcIdx >= 0 } and: { dstIdx >= 0 } and: { srcIdx < nNodes } and: { dstIdx < nNodes }) {
		var nA        = nodes[srcIdx];
		var nB        = nodes[dstIdx];
		var edges     = ~ergoLattice.edges;
		var wEdge     = if((srcIdx < edges.size) and: { dstIdx < edges[srcIdx].size }) { edges[srcIdx][dstIdx] } { 0.0 };
		var eucDist   = hypot(nB.x - nA.x, nB.y - nA.y).max(0.22);
		var dist      = if(~ergoLattice.rewired and: { wEdge > 0.08 }) {
			(0.92 - (wEdge * 0.58)).clip(0.22, 0.85);
		} {
			eucDist;
		};
		var metricMul = (if(~ergoLattice.overclockTimer > 0.0) { 1.65 } { 1.0 }) *
			(if((~ergoLattice[\dilationTimer] ? 0.0) > 0.0) { 0.42 } { 1.0 }) *
			(if((~ergoLattice[\newtonTimer] ? 0.0) > 0.0)   { 3.20 } { 1.0 });
		var speedMul  = (if(isImpulse) { 1.45 } { 1.0 }) * speedScale;
		var cEff      = ((0.45 + (~ergoState.coupling * 1.35)) * metricMul * speedMul).max(0.14);
		var travelSec = (dist / cEff).clip(0.09, 3.20);
		var durSec    = (travelSec * 1.65).clip(0.62, 3.10);
		var colStr    = customCol ? (if(nA.chi > 0) { "#2dd4bf" } { "#fb923c" });

		~ergoLattice.solitons.add((
			from:        srcIdx,
			to:          dstIdx,
			pos:         0.0,
			speed:       1.0 / travelSec,
			speedScale:  speedMul,
			energy:      energyAmt,
			phase:       nA.phase,
			chi:         nA.chi,
			phantom:     isPhantom,
			isImpulse:   isImpulse,
			reflected:   false,
			crossedWall: false,
			crossedMer:  false,
			color:       colStr
		));

		if(~ergoPlaySolitonSynth.notNil) {
			~ergoPlaySolitonSynth.value(nA, nB, durSec, isPhantom, nActive);
		};
	};
};
~ergoEmitSoliton = emitSoliton;

fireOptimalFrom = { |srcIdx, charge = 0.48, col = nil, speedScale = 1.0|
	var nodes  = ~ergoLattice.nodes;
	var nNodes = nodes.size;
	var sIdx   = srcIdx.clip(0, nNodes - 1);
	var nd     = nodes[sIdx];
	var edges  = ~ergoLattice.edges;
	var gaugeM = ~ergoLattice[\gaugeAlpha];
	var fwOn   = ~ergoLattice.firewallTimer > 0.0;
	var merOn  = (~ergoLattice[\meridionalTimer] ? 0.0) > 0.0;
	var bestJ  = nil, bestAdm = -1.0;

	nNodes.do { |j|
		var wEdge = if((sIdx < edges.size) and: { j < edges[sIdx].size }) { edges[sIdx][j] } { 0.0 };
		if((j != sIdx) and: { wEdge > 0.05 }) {
			var other    = nodes[j];
			var oMd      = other.mods;
			var gVal     = if(gaugeM.notNil and: { sIdx < gaugeM.size } and: { j < gaugeM[sIdx].size }) { gaugeM[sIdx][j] } { 0.0 };
			var head     = (1.05 - other.energy - other.inEnergyBuf).max(0.08);
			var cTens    = 1.0 + (0.72 * nd.chi * (nd.phase - other.phase - gVal).sin);
			var crossEq  = fwOn  and: { ~ergoCrossesEquatorialSeam.value(sIdx, j) };
			var crossMer = merOn and: { ~ergoCrossesMeridionalSeam.value(sIdx, j) };
			var wallFac  = (if(crossEq) { 0.42 } { 1.0 }) * (if(crossMer) { 0.42 } { 1.0 });
			var clkFac   = if(oMd.cloak > 0.0) { 0.25 } { 1.0 };
			var matFac   = if((oMd[\impMatch] ? 0.0) > 0.0) { 1.35 } { 1.0 };
			var adm      = wEdge * other.weight.max(0.12) * head * cTens * wallFac * clkFac * matFac * rrand(0.95, 1.05);
			if(adm > bestAdm) { bestAdm = adm; bestJ = j };
		};
	};
	if(bestJ.isNil and: { nNodes > 1 }) {
		var cyc = ~ergoCurrentTopoSpec.value[\cycleOrder];
		var pos = cyc.indexOf(sIdx) ? 0;
		bestJ = cyc[(pos + 1) % cyc.size];
		if(bestJ == sIdx) { bestJ = (sIdx + 1) % nNodes };
	};
	if(bestJ.notNil) {
		emitSoliton.value(sIdx, bestJ, charge, nd.mods.cloak > 0.0, false, col, speedScale);
	};
	bestJ ? sIdx;
};
~ergoFireOptimalFrom = fireOptimalFrom;

// -------------------------------------------------------------------------
// 2. 60 Hz SAKAGUCHI-KURAMOTO, COBORISM & EPHEMERAL VFX INTEGRATOR
// -------------------------------------------------------------------------
stepPhysics = { |dt|
	var nodes        = ~ergoLattice.nodes;
	var nNodes       = nodes.size.max(1);
	var coup         = ~ergoState.coupling;
	var accRate      = ~ergoState.accretion;
	var ocMult       = if(~ergoLattice.overclockTimer > 0.0) { 1.85 } { 1.0 };
	var speedMods    = (if(~ergoLattice.overclockTimer > 0.0) { 1.65 } { 1.0 }) *
		(if((~ergoLattice[\dilationTimer] ? 0.0) > 0.0) { 0.42 } { 1.0 }) *
		(if((~ergoLattice[\newtonTimer] ? 0.0) > 0.0)   { 3.20 } { 1.0 });
	var slipDur      = 1.65 / ocMult;
	var fwOn         = ~ergoLattice.firewallTimer > 0.0;
	var merOn        = (~ergoLattice[\meridionalTimer] ? 0.0) > 0.0;
	var glbRepel     = (~ergoLattice[\globalRepelTimer] ? 0.0) > 0.0;
	var topoSpec     = ~ergoCurrentTopoSpec.value;
	var cycOrder     = topoSpec[\cycleOrder];
	var nCyc         = cycOrder.size;
	var gaugeMat, edgesMat, dTau, recoilDec, glowRise, glowFall, kCoupling, dispScale;
	var rowMeanSin   = [0.0, 0.0], rowMeanCos = [0.0, 0.0], rowPhi;
	var inFlightLoad = FloatArray.fill(nNodes, { 0.0 });
	var sumSin       = 0.0, sumCos = 0.0;
	var blochSin     = 0.0, blochCos = 0.0;

	// A. Ensure edge & Berry gauge matrices always match current Deque size N
	if(~ergoLattice.edges.isNil or: { ~ergoLattice.edges.size != nNodes }) {
		~ergoApplyGraphMode.value(~ergoLattice[\graphTopo] ? \native, false);
	};
	if(~ergoLattice[\gaugeAlpha].isNil or: { ~ergoLattice[\gaugeAlpha].size != nNodes }) {
		~ergoLattice[\gaugeAlpha] = if(~ergoLattice[\berryFluxActive] ? false) {
			~ergoComputeBerryMatrix.value;
		} {
			Array.fill(nNodes, { FloatArray.fill(nNodes, { 0.0 }) });
		};
	};
	edgesMat = ~ergoLattice.edges;
	gaugeMat = ~ergoLattice[\gaugeAlpha];

	// B. Age & prune ephemeral Qt6 VFX items
	if(~ergoVfxPool.notNil) {
		(~ergoVfxPool.size - 1).forBy(0, -1, { |vi|
			var ev = ~ergoVfxPool[vi];
			ev[\age] = ev[\age] + dt;
			if(ev[\age] >= ev[\maxAge]) { ~ergoVfxPool.removeAt(vi) };
		});
	};

	~ergoLattice.tripSec = 4.8 / ((0.55 + accRate) * ocMult);
	~ergoLattice.cSpeed  = ((0.45 + (coup * 1.35)) * speedMods).clip(0.14, 5.80);
	dTau = dt / (~ergoLattice.tripSec.max(0.8));

	// C. Advance global field timers in emergent tau units
	[\overclockTimer, \adiabaticTimer, \firewallTimer, \globalRepelTimer,
	 \hebbianTimer, \antiHebbTimer, \dyadTimer, \meridionalTimer,
	 \dilationTimer, \newtonTimer, \quadratureTimer, \pktSuspendTimer,
	 \fdnFlushTimer, \cipherTimer, \specModeTimer].do { |tk|
		if((~ergoLattice[tk] ? 0.0) > 0.0) {
			~ergoLattice[tk] = (~ergoLattice[tk] - dTau).max(0.0);
			if((tk == \specModeTimer) and: { ~ergoLattice[tk] <= 0.0 }) {
				~ergoLattice[\specMode] = \none;
			};
		};
	};

	recoilDec = exp(dt.neg / 1.12);
	glowRise  = exp(dt.neg / 0.48);
	glowFall  = exp(dt.neg / 1.12);
	kCoupling = ((coup.pow(1.55)) * 1.45) + (if(~ergoLattice.adiabaticTimer > 0.0) { 1.25 } { 0.0 });
	dispScale = if(~ergoLattice.adiabaticTimer > 0.0) { 0.18 } { 1.0 };

	// D. Gauge-covariant Hebbian / Anti-Hebbian synaptic plasticity on A_ij
	if(((~ergoLattice[\hebbianTimer] ? 0.0) > 0.0) or: { (~ergoLattice[\antiHebbTimer] ? 0.0) > 0.0 }) {
		var dir = if((~ergoLattice[\hebbianTimer] ? 0.0) > 0.0) { 1.0 } { -1.0 };
		nNodes.do { |a|
			nNodes.do { |b|
				if(a != b) {
					var corr = (nodes[a].phase - nodes[b].phase - gaugeMat[a][b]).cos;
					edgesMat[a][b] = (edgesMat[a][b] + (dir * 0.24 * corr * dTau)).clip(0.0, 0.95);
				};
			};
		};
	};

	nNodes.do { |i|
		var r  = (nodes[i].row ? 0).clip(0, 1);
		var ph = nodes[i].phase;
		rowMeanSin[r] = rowMeanSin[r] + ph.sin;
		rowMeanCos[r] = rowMeanCos[r] + ph.cos;
	};
	rowPhi = [atan2(rowMeanSin[0], rowMeanCos[0]), atan2(rowMeanSin[1], rowMeanCos[1])];

	// Prune any orphaned solitons & accumulate space-charge back-pressure
	(~ergoLattice.solitons.size - 1).forBy(0, -1, { |si|
		var sol = ~ergoLattice.solitons[si];
		if((sol.from < 0) or: { sol.to < 0 } or: { sol.from >= nNodes } or: { sol.to >= nNodes }) {
			~ergoLattice.solitons.removeAt(si);
		} {
			if(sol.phantom.not) {
				inFlightLoad[sol.to] = inFlightLoad[sol.to] + (sol.energy * (1.0 - (sol.pos * 0.5)));
			};
		};
	});

	// E. Integrate all N Active Relativistic Vortex Oscillators
	nNodes.do { |i|
		var nd         = nodes[i];
		var md         = nd.mods;
		var nRow       = (nd.row ? 0).clip(0, 1);
		var isSleeping = md.sleep > 0.0;
		var isBrittle  = (md[\brittle] ? 0.0) > 0.0;
		var isStasis   = (md.pinned > 0.0) or: { isSleeping } or: { isBrittle };
		var warded     = (md.shell > 0.0) or: { md.amp > 0.0 } or: { (md[\faraday] ? 0.0) > 0.0 } or: { (md[\srcBeacon] ? 0.0) > 0.0 };
		var drainRate  = if(md.cloudKill > 0.0) { 0.27 } { 0.165 };
		var iceScale   = if(md.iceStorm > 0.0) { 0.52 } { 1.0 };
		var gyroScale  = if((md[\gyro] ? 0.0) > 0.0) { 0.25 } { 1.0 };
		var critE      = if(md.armorBreak > 0.0) { 0.52 } { 1.0 };
		var prevPh     = nd.phase;
		var eInfuse, pInfuse, lockStep, outLockStep, slipProg, sSin, slipBell;
		var recoilDrive, impBoost, satMod, kuramotoPull, capE, dE, dShed, massTgt;

		md.keys.do { |mk|
			if((mk != \specTag) and: { md[mk].isNumber } and: { md[mk] > 0.0 }) {
				md[mk] = (md[mk] - dTau).max(0.0);
				if((mk == \projection) and: { md[mk] <= 0.0 }) {
					nd.formRatio = nd.baseRatio;
					md[\specTag] = nil;
				};
				if((mk == \merger) and: { md[mk] <= 0.0 }) {
					nd[\mergePartner] = nil;
				};
			};
		};

		if(nd[\mergePartner].notNil and: { (nd[\mergePartner] < 0) or: { nd[\mergePartner] >= nNodes } }) {
			nd[\mergePartner] = nil;
			md[\merger] = 0.0;
		};

		if(nd.impulseHalo > 0.0) {
			nd.impulseHalo = nd.impulseHalo + (dt * 1.65);
			if(nd.impulseHalo >= 1.0) { nd.impulseHalo = 0.0 };
		};

		// Satellite Fission (+1) orbital micro-oscillator & periastron VFX
		satMod = 0.0;
		if((md[\satTimer] ? 0.0) > 0.0) {
			var prevSat = nd[\satPhase] ? 0.0;
			var nextSat = prevSat + (dt * (2.6 + (nd.effSpin * 5.2)));
			if(nextSat >= 2pi) {
				var baseE2 = (~ergoState.fundMidi + 12).midicps;
				nextSat = nextSat % 2pi;
				nd.energy = (nd.energy + 0.045).min(1.25);
				if(~ergoPlaySealSynth.notNil) {
					~ergoPlaySealSynth.value(baseE2 * nd.formRatio * 2.0, 108 + i, 6, 0.42, nd.pan, 0.08);
				};
				if(~ergoSpawnVfx.notNil) {
					~ergoSpawnVfx.value(\satPing, (node: i, satPhase: nextSat, col: "#2dd4bf", maxAge: 0.55));
				};
			};
			nd[\satPhase] = nextSat;
			satMod = nextSat.sin * 0.05;
		};

		nd.weight = if((md.damping > 0.0) and: { isSleeping.not }) {
			(nd.weight - (drainRate * dTau)).max(0.04);
		} {
			(nd.weight + (0.04 * dTau)).min(1.0);
		};

		eInfuse = nd.inEnergyBuf * ((1.45 * dt).min(0.25));
		nd.inEnergyBuf = nd.inEnergyBuf - eInfuse;

		pInfuse = nd.inPhaseBuf * ((2.20 * dt).min(0.22));
		nd.inPhaseBuf = nd.inPhaseBuf - pInfuse;

		lockStep = nd.phaseLockDelta * ((6.5 * dt).min(0.32));
		nd.phaseLockDelta = nd.phaseLockDelta - lockStep;

		outLockStep = nd.outerLockDelta * ((6.5 * dt).min(0.32));
		nd.outerLockDelta = nd.outerLockDelta - outLockStep;

		if(nd.energy <= 0.05) { nd.slipProg = 0.0 };
		slipProg = nd.slipProg;
		sSin     = if(slipProg > 0.0) { (pi * slipProg).sin } { 0.0 };
		slipBell = sSin * sSin;

		recoilDrive = 0.16 * slipBell * gyroScale;
		nd.recoil   = ((nd.recoil * recoilDec) + (recoilDrive * 2.72 * (1.0 - recoilDec))).min(0.24);
		impBoost    = (if(md.impulse > 0.0) { 0.30 } { 0.0 }) + (if(md.impulseRecv > 0.0) { 0.22 } { 0.0 }) + satMod;
		nd.effSpin  = ((nd.spinTarget - nd.recoil + impBoost) * iceScale).clip(0.04, 1.18);

		kuramotoPull = 0.0;
		if(warded.not and: { isSleeping.not }) {
			nNodes.do { |j|
				var wEdge = edgesMat[j][i];
				var other = nodes[j];
				var oMd   = other.mods;
				var blockedEq  = fwOn  and: { ~ergoCrossesEquatorialSeam.value(j, i) };
				var blockedMer = merOn and: { ~ergoCrossesMeridionalSeam.value(j, i) };
				if((i != j) and: { wEdge > 0.01 } and: { blockedEq.not } and: { blockedMer.not } and: { (oMd[\sinkDiode] ? 0.0) <= 0.0 }) {
					var signK  = if(glbRepel or: { (md[\repel] ? 0.0) > 0.0 } or: { (oMd[\repel] ? 0.0) > 0.0 }) { -1.0 } { 1.0 };
					var srcMul = if((oMd[\srcBeacon] ? 0.0) > 0.0) { 1.65 } { 1.0 };
					var alpha  = gaugeMat[j][i];
					kuramotoPull = kuramotoPull + (signK * srcMul * wEdge * other.weight * (other.phase - nd.phase - alpha).sin);
				};
			};
			if(md.rowLock > 0.0) {
				kuramotoPull = kuramotoPull + (2.4 * (rowPhi[nRow] - nd.phase).sin);
			};
			if((~ergoLattice[\quadratureTimer] ? 0.0) > 0.0) {
				var qTgt = if(nRow == 0) { rowPhi[1] + (0.5 * pi) } { rowPhi[0] - (0.5 * pi) };
				kuramotoPull = kuramotoPull + (1.9 * (qTgt - nd.phase).sin);
			};
			if(md.iceStorm > 0.0) {
				var iceIdx    = (nd.iceTargetNode ? i).clip(0, nNodes - 1);
				var iceAnchor = nodes[iceIdx];
				kuramotoPull  = kuramotoPull + (2.1 * (iceAnchor.phase - nd.phase).sin);
			};
			if(((md[\merger] ? 0.0) > 0.0) and: { nd[\mergePartner].notNil }) {
				var binMate  = nodes[nd[\mergePartner].clip(0, nNodes - 1)];
				kuramotoPull = kuramotoPull + (3.2 * (binMate.phase - nd.phase).sin);
			};
		};

		if(isStasis.not) {
			var modalDisp = (if(md.rowLock > 0.0) { 0.0 } { 0.28 * nd.formRatio.max(0.125).log2 }) * dispScale;
			var slipDrag  = -1.45 * slipBell * nd.chi;
			var dPhi      = (((nd.chi * (0.9 + (nd.effSpin * 3.4) + modalDisp)) + slipDrag + (kCoupling * kuramotoPull)) * dt * ocMult) + (pInfuse * gyroScale);
			nd.phase         = (nd.phase + dPhi + lockStep).wrap(0.0, 2pi);
			nd.outerGeoPhase = (nd.outerGeoPhase + (dPhi * 0.64) + outLockStep).wrap(0.0, 2pi);

			// Piezoelectric 2pi phase-wrap spike + crystal needle VFX
			if((md[\piezo] ? 0.0) > 0.0) {
				var wrapped = if(nd.chi > 0) {
					(prevPh > 5.0) and: { nd.phase < 1.2 };
				} {
					(prevPh < 1.2) and: { nd.phase > 5.0 };
				};
				if(wrapped) {
					var baseE2 = (~ergoState.fundMidi + 12).midicps;
					if(~ergoPlaySealSynth.notNil) {
						~ergoPlaySealSynth.value(baseE2 * nd.formRatio * 2.0, 124 + i, 8, 0.36, nd.pan, 0.085);
					};
					if(~ergoSpawnVfx.notNil) {
						~ergoSpawnVfx.value(\piezoSpark, (node: i, phase: nd.phase, col: "#38bdf8", maxAge: 0.42));
					};
				};
			};
		};
		nd[\prevPhase] = nd.phase;

		sumSin = sumSin + nd.phase.sin;
		sumCos = sumCos + nd.phase.cos;

		capE = if(md.gate > 0.0) { 1.42 } { 1.12 };
		dE   = nd.weight * (0.045 + (accRate * 0.16)) * (0.45 + (nd.effSpin * 0.85)) * ocMult * (1.0 - slipBell);
		if((~ergoLattice.adiabaticTimer > 0.0) or: { md.iceStorm > 0.0 }) { dE = dE * 0.62 };

		dShed = 0.0;
		if(slipProg > 0.0) {
			var sNext = (slipProg + (dt / slipDur)).min(1.0);
			var drop  = if(nd.slipDrop > 0.0) { nd.slipDrop } { 0.85 };
			dShed = drop * ((sNext - slipProg) - (((2pi * sNext).sin - (2pi * slipProg).sin) / 2pi));
			nd.slipProg = if(sNext >= 1.0) { 0.0 } { sNext };
		};

		nd.energy = (nd.energy + (dE * dt) + eInfuse - dShed).clip(0.0, capE);
		nd.thermalGlow = if(nd.energy > nd.thermalGlow) {
			(nd.thermalGlow * glowRise) + (nd.energy * (1.0 - glowRise));
		} {
			(nd.thermalGlow * glowFall) + (nd.energy * (1.0 - glowFall));
		};

		// Superradiant Threshold -> Unitary Lightning-Admittance Soliton Discharge
		if((nd.energy >= critE) and: { nd.slipProg <= 0.0 } and: { md.gate <= 0.0 } and: { isStasis.not } and: { nd.weight > 0.12 }) {
			var outCharge = nd.energy * 0.52 * (0.55 + (coup * 0.65));
			var bestTarget = nil, bestAdmittance = -1.0;

			nd.slipProg = 0.0001;
			nd.slipDrop = (nd.energy - (if(md.armorBreak > 0.0) { 0.10 } { 0.12 })).max(0.36);
			if(md.cloak <= 0.0) {
				nd.irrMass = (nd.irrMass + (if(md.armorBreak > 0.0) { 0.025 } { 0.05 })).min(1.0);
			};

			nNodes.do { |j|
				var wEdge = edgesMat[i][j];
				if((j != i) and: { wEdge > 0.08 }) {
					var other       = nodes[j];
					var oMd         = other.mods;
					var otherCrit   = case
						{ oMd.armorBreak > 0.0 } { 0.52 }
						{ oMd.gate > 0.0 }       { 1.42 }
						{ true }                 { 1.00 };
					var effLoad     = other.energy + other.inEnergyBuf + (inFlightLoad[j] * 0.55);
					var headroom    = (otherCrit - effLoad).max(0.08);
					var conductance = wEdge * other.weight.max(0.12);
					var chiralTens  = 1.0 + (0.72 * nd.chi * (nd.phase - other.phase - gaugeMat[i][j]).sin);
					var crossesWall = fwOn  and: { ~ergoCrossesEquatorialSeam.value(i, j) };
					var crossesMer  = merOn and: { ~ergoCrossesMeridionalSeam.value(i, j) };
					var wallFactor  = (if(crossesWall) { 0.42 } { 1.0 }) * (if(crossesMer) { 0.42 } { 1.0 });
					var cloakFactor = if(oMd.cloak > 0.0) { 0.25 } { 1.0 };
					var matchFactor = if((oMd[\impMatch] ? 0.0) > 0.0) { 1.35 } { 1.0 };
					var admittance  = conductance * headroom * chiralTens * wallFactor * cloakFactor * matchFactor * rrand(0.96, 1.04);

					if(admittance > bestAdmittance) {
						bestAdmittance = admittance;
						bestTarget     = j;
					};
				};
			};

			if(bestTarget.notNil) {
				inFlightLoad[bestTarget] = inFlightLoad[bestTarget] + outCharge;
				emitSoliton.value(i, bestTarget, outCharge, md.cloak > 0.0, false, nil, 1.0);
				if(~ergoSpawnVfx.notNil and: { md.cloak <= 0.0 }) {
					~ergoSpawnVfx.value(\phaseSlip, (
						node: i, target: bestTarget, chi: nd.chi,
						col: if(nd.chi > 0) { "#2dd4bf" } { "#fb923c" }, maxAge: 0.55
					));
				};
			};
		};

		massTgt = (nd.irrMass + (if((md[\merger] ? 0.0) > 0.0) { 0.28 } { 0.0 })).min(1.0);
		nd.irrMassSmooth = nd.irrMassSmooth + ((massTgt - nd.irrMassSmooth) * ((dt * 3.5).min(1.0)));
	};

	~ergoLattice.orderR    = (hypot(sumSin, sumCos) / nNodes.asFloat).clip(0.0, 1.0);
	~ergoLattice.meanPhase = atan2(sumSin, sumCos);

	// F. Variable-N Bloch Winding Charge Estimator around active cycleOrder
	if(nCyc >= 3) {
		nCyc.do { |k|
			var idxA = cycOrder[k];
			var idxB = cycOrder[(k + 1) % nCyc];
			if((idxA < nNodes) and: { idxB < nNodes }) {
				var dPh = nodes[idxB].phase - nodes[idxA].phase;
				blochSin = blochSin + dPh.sin;
				blochCos = blochCos + dPh.cos;
			};
		};
		~ergoLattice[\windingCoh] = (hypot(blochSin, blochCos) / nCyc.asFloat).clip(0.0, 1.0);
		~ergoLattice[\windingM]   = ((atan2(blochSin, blochCos) * nCyc.asFloat) / 2pi).round.asInteger;
	} {
		if(nNodes == 2) {
			var dPhAbs = (nodes[1].phase - nodes[0].phase).wrap(-pi, pi).abs;
			~ergoLattice[\windingM]   = if(dPhAbs > (0.65 * pi)) { 1 } { 0 };
			~ergoLattice[\windingCoh] = if(dPhAbs > (0.65 * pi)) { (dPhAbs / pi).clip(0.0, 1.0) } { 0.0 };
		} {
			~ergoLattice[\windingM]   = 0;
			~ergoLattice[\windingCoh] = 0.0;
		};
	};

	// G. Soliton Transit, Seam Crossings, Valve Reflections & Shatter VFX
	if((~ergoLattice[\pktSuspendTimer] ? 0.0) <= 0.0) {
		(~ergoLattice.solitons.size - 1).forBy(0, -1, { |idx|
			var sol = ~ergoLattice.solitons[idx];
			if((sol.from >= nNodes) or: { sol.to >= nNodes }) {
				~ergoLattice.solitons.removeAt(idx);
			} {
				var src        = nodes[sol.from];
				var dst        = nodes[sol.to];
				var crossesEq  = ~ergoCrossesEquatorialSeam.value(sol.from, sol.to);
				var crossesMer = ~ergoCrossesMeridionalSeam.value(sol.from, sol.to);

				sol.pos = sol.pos + (sol.speed * dt);

				if(fwOn and: { crossesEq } and: { sol.crossedWall.not } and: { sol.pos >= 0.5 }) {
					sol.crossedWall = true;
					sol.energy      = sol.energy * 1.35;
					sol.color       = "#f97316";
					if(~ergoSpawnVfx.notNil) {
						~ergoSpawnVfx.value(\seamSpark, (
							x: (src.x + dst.x) * 0.5, y: (src.y + dst.y) * 0.5,
							col: "#f97316", maxAge: 0.48
						));
					};
				};
				if(merOn and: { crossesMer } and: { (sol[\crossedMer] ? false).not } and: { sol.pos >= 0.5 }) {
					sol[\crossedMer] = true;
					sol.phase        = (sol.phase + (0.5 * pi)).wrap(0.0, 2pi);
					sol.color        = "#0ea5e9";
					if(~ergoSpawnVfx.notNil) {
						~ergoSpawnVfx.value(\seamSpark, (
							x: (src.x + dst.x) * 0.5, y: (src.y + dst.y) * 0.5,
							col: "#0ea5e9", maxAge: 0.48
						));
					};
				};

				if(sol.pos >= 1.0) {
					var dMd         = dst.mods;
					var conjReflect = ((dMd[\conjMir] ? 0.0) > 0.0) and: { sol.reflected.not };
					var stdReflect  = ((dMd.amp > 0.0) or: { dMd.shell > 0.0 } or: { (dMd[\balShield] ? 0.0) > 0.0 }) and: { sol.reflected.not };
					var hitAngle    = atan2(src.y - dst.y, src.x - dst.x);

					if(conjReflect) {
						var tmp = sol.from;
						sol.from = sol.to; sol.to = tmp; sol.pos = 0.0;
						sol.phase = (2pi - sol.phase).wrap(0.0, 2pi);
						sol.chi   = sol.chi.neg;
						sol.reflected = true;
						sol.color = "#d946ef";
						if(~ergoSpawnVfx.notNil) {
							~ergoSpawnVfx.value(\shieldBounce, (node: sol.from, angle: hitAngle, col: "#d946ef", conj: true, maxAge: 0.55));
						};
					} {
						if(stdReflect) {
							var bCol = case
								{ dMd.amp > 0.0 }                 { "#fde047" }
								{ (dMd[\balShield] ? 0.0) > 0.0 } { "#10b981" }
								{ true }                          { "#fbbf24" };
							var tmp = sol.from;
							sol.from = sol.to; sol.to = tmp; sol.pos = 0.0;
							sol.reflected = true;
							sol.color = bCol;
							if(~ergoSpawnVfx.notNil) {
								~ergoSpawnVfx.value(\shieldBounce, (node: sol.from, angle: hitAngle, col: bCol, conj: false, maxAge: 0.50));
							};
						} {
							var align    = (0.55 + (0.45 * (sol.phase - dst.phase).cos)).max(0.15);
							var wakeMult = if((dMd[\impMatch] ? 0.0) > 0.0) { 1.25 } { 1.0 };

							if(((dMd[\impMatch] ? 0.0) > 0.0) and: { ~ergoSpawnVfx.notNil }) {
								~ergoSpawnVfx.value(\impAbsorb, (node: sol.to, col: "#2dd4bf", maxAge: 0.45));
							};

							// Brittle Glass Pin shatters into flying crystal shards on first hit!
							if(((dMd[\brittle] ? 0.0) > 0.0) and: { sol.phantom.not }) {
								var e2 = (~ergoState.fundMidi + 12).midicps * dst.formRatio;
								dMd[\brittle]   = 0.0;
								dst.impulseHalo = 0.01;
								if(~ergoPlaySealSynth.notNil) {
									~ergoPlaySealSynth.value(e2 * 2.25, 46, 8, 0.75, dst.pan, 0.18);
								};
								if(~ergoSpawnVfx.notNil) {
									~ergoSpawnVfx.value(\shatter, (
										node: sol.to, seed: rrand(0.0, 2pi),
										col: "#bae6fd", maxAge: 0.85
									));
								};
							};

							// Capacitive Hibernation: 2x resonant wake-up discharge
							if((dMd.sleep > 0.0) and: { sol.phantom.not }) {
								var e2 = (~ergoState.fundMidi + 12).midicps * dst.formRatio;
								dMd.sleep       = 0.0;
								wakeMult        = wakeMult * 2.0;
								dst.impulseHalo = 0.01;
								dst.thermalGlow = 1.20;
								if(~ergoPlaySealSynth.notNil) {
									~ergoPlaySealSynth.value(e2 * 2.0, 28, 5, 1.1, dst.pan, 0.22);
								};
								if(~ergoSpawnVfx.notNil) {
									~ergoSpawnVfx.value(\wakeBurst, (node: sol.to, col: "#818cf8", maxAge: 0.75));
								};
							};

							if((dMd.pinned > 0.0) and: { sol.phantom.not }) {
								dMd.pinned = (dMd.pinned - 0.75).max(0.0);
							};

							if(sol.isImpulse) {
								var e2 = (~ergoState.fundMidi + 12).midicps * dst.formRatio;
								dst.inEnergyBuf = (dst.inEnergyBuf + (0.42 * wakeMult)).clip(0.0, 1.15);
								dMd.impulseRecv = 0.85;
								dst.impulseHalo = 0.01;
								dst.thermalGlow = dst.thermalGlow.max(1.08);
								if(~ergoPlaySealSynth.notNil) {
									~ergoPlaySealSynth.value(e2 * 1.5, 13, 7, 1.15, dst.pan, 0.19);
								};
							} {
								if(sol.phantom.not and: { (dMd[\srcBeacon] ? 0.0) <= 0.0 }) {
									dst.inEnergyBuf = (dst.inEnergyBuf + (sol.energy * align * coup * wakeMult)).clip(0.0, 1.10);
									if((dMd.pinned <= 0.0) and: { dMd.sleep <= 0.0 } and: { (dMd[\brittle] ? 0.0) <= 0.0 }) {
										dst.inPhaseBuf = (dst.inPhaseBuf + (0.38 * coup * wakeMult * (sol.phase - dst.phase).sin)).clip(-0.85, 0.85);
									};
								};
							};
							~ergoLattice.solitons.removeAt(idx);
						};
					};
				};
			};
		});
	};

	if(~ergoLattice.lastWave.age < 1.5) {
		~ergoLattice.lastWave.age = ~ergoLattice.lastWave.age + (dt * 1.4);
	};

	if(~ergoPushAudioBundle.notNil) { ~ergoPushAudioBundle.value };
	if(~ergoScintStep.notNil)       { ~ergoScintStep.value(dt) };
};
~ergoStepPhysics = stepPhysics;

// -------------------------------------------------------------------------
// 3. UNTHROTTLED 60 Hz SYSTEMCLOCK LOOP (WITH BACKPRESSURE-LATCHED GUI)
// -------------------------------------------------------------------------
~ergoStartPhysics = {
	if(~ergoSimRoutine.notNil) { ~ergoSimRoutine.stop; ~ergoSimRoutine = nil };
	~ergoSimRoutine = Routine({
		var lastT      = Main.elapsedTime;
		var tick       = 0;
		var guiPending = false;
		loop {
			var now = Main.elapsedTime;
			var dt  = (now - lastT).clip(0.004, 0.04);
			lastT = now;

			~ergoStepPhysics.value(dt);

			tick = tick + 1;
			if(guiPending.not and: { (tick % (~ergoGuiFpsDiv ? 1)) == 0 }) {
				guiPending = true;
				{
					try { if(~ergoRefreshGui.notNil) { ~ergoRefreshGui.value } } {};
					guiPending = false;
				}.defer;
			};
			if(((tick & 3) == 0) and: { ~ergoSyncPadLeds.notNil }) {
				~ergoSyncPadLeds.value(false);
			};

			(1.0 / 60.0).wait;
		};
	}).play(SystemClock);
};

~ergoStopPhysics = {
	if(~ergoHellfireRoutine.notNil) { ~ergoHellfireRoutine.stop; ~ergoHellfireRoutine = nil };
	if(~ergoActiveRelays.notNil) {
		~ergoActiveRelays.do { |r| try { r.stop } {} };
		~ergoActiveRelays.clear;
	};
	if(~ergoSimRoutine.notNil) { ~ergoSimRoutine.stop; ~ergoSimRoutine = nil };
};

~ergoStartPhysics.value;
)