// =========================================================================
// 08_ergo_AutonomyEngine.scd
// ERGOSPHERIC WAVEFIELD LAB — FIRST-PRINCIPLES AUTOPOIETIC AGENCY ENGINE
// (RECALIBRATED CARRYING-CAPACITY & STIFFNESS-COVARIANT EDITION)
// Author: A. B. Georgiev, Independent Researcher
//
// ZERO TELEOLOGY / ZERO PRNG / CLOSED THERMODYNAMIC ECOLOGY:
//   1. Finite-Bath Carrying Capacity N*(Gamma_in) = 2.2 + 11.2 * accretion:
//      - Below N*, uncontested bath surplus feeds anabolic M_irr & E_rot
//        growth while boundary vortices save a reproductive reserve to bud
//        up toward N* (even at soft ambient stiffness!).
//      - Above N*, per-node inflow dilutes and basal upkeep + competitive
//        operator solitons prune excess horizons back toward N*.
//   2. Stiffness-Covariant Homodyne Shear:
//      - Phase-drift stress scales with medium stiffness c_s so soft ambient
//        settings drift peacefully without false-alarm LOC-DMP wars, while
//        heterochiral (chi_j != chi_i) saddle tears & max-stiffness defects
//        trigger sharp topological counter-play.
//   3. Cycle-Averaged Vitality (<E_i>) & Proportional M_irr Ledger:
//      - Tracks a 1.35-tau leaky average <E_i> across phase-slip sawtooths
//        and scales Tier 1-3 semaphore costs (-0.08..-0.11 M_irr) to match
//        lived phase-slip income (+0.05 M_irr/slip).
//
// USAGE:
//   - Evaluate anytime while the lab is running (zero reboot required),
//     then press [A] or click [Auto: OFF -> Auto: LIVE] in the top bar.
// =========================================================================

(
if(~ergoLattice.isNil or: { ~ergoState.isNil }) {
	"[ERGO-AUTO] Base laboratory not running yet! Evaluate 00_ergo_Main.scd first, then evaluate 08_ergo_AutonomyEngine.scd.".warn;
} {
	var hexCol = ~ergoHexColor ? { |hexStr, alpha = 1.0|
		var clean = hexStr.replace("#", "");
		var r = ("0x" ++ clean.copyRange(0, 1)).interpret / 255.0;
		var g = ("0x" ++ clean.copyRange(2, 3)).interpret / 255.0;
		var b = ("0x" ++ clean.copyRange(4, 5)).interpret / 255.0;
		Color(r, g, b, alpha);
	};

	// Adjoint / Dual Operator Map when an Operator Soliton bounces off `CONJ-RFL`
	var conjugateOpMap = IdentityDictionary[
		3   -> 4,    // LOC-DMP  (Damping)       -> VIT-RST  (Homeostatic Restore)
		22  -> 6,    // Q-BRCH   (Breach)        -> Q-GATE   (Containment Gate)
		104 -> 120,  // E-SIPH   (Inward Siphon) -> E-DIST   (Outward Distribute)
		120 -> 104,  // E-DIST   (Outward Gift)  -> E-SIPH   (Inward Siphon)
		12  -> 13,   // VIS-PIN  (Viscous Pin)   -> SHK-IMP  (Shock Overdrive)
		46  -> 57,   // BRT-PIN  (Brittle Pin)   -> IMP-MAT  (Impedance Match)
		28  -> 13,   // CAP-HIB  (Hibernation)   -> SHK-IMP  (Shock Overdrive)
		72  -> 73,   // SUB-2X   (Octave Halve)  -> OVR-2X   (Octave Double)
		73  -> 72    // OVR-2X   (Octave Double) -> SUB-2X   (Octave Halve)
	];

	var carryingCapacity, ensureNodeMeta, findNodeIdxByUid, swapAdjacentNodes;
	var execScopedSemaphore, launchOperatorSoliton;
	var evaluateTier1And2, evaluateQuorum, evaluateCobordisms;
	var preStepAutonomy, postStepAutonomy, drawAutonomyOverlay, attachAutonomyGUI;

	// Cleanly detach any prior evaluation of `08` before re-installing
	if(~ergoDetachAutonomy.notNil) { ~ergoDetachAutonomy.value };

	~ergoState[\autonomyOn] = ~ergoState[\autonomyOn] ? false;
	~ergoNextAutoUid        = ~ergoNextAutoUid ? 1000;

	~ergoAuto = (
		globalCooldown:   0.0,  // Global phrasing refractory timer (tau)
		cobordCooldown:   0.0,  // Deque birth/death refractory timer (tau)
		buoyancyCooldown: 0.0,  // Slot-by-slot outward drift timer for sinking vortices (tau)
		rescueCooldown:   0.0,  // Prevents back-to-back global rescue spam (tau)
		nCap:             8.25, // Live carrying capacity N*(INFLOW)
		quorumCharge:     nil,  // Active 0.68s 3-node convergence state
		impendingOps:     List.new
	);

	// Environmental Carrying Capacity: ~3.3 at min INFLOW, ~8.3 at default 0.54, ~15.6 at max 1.20
	carryingCapacity = {
		(2.2 + (11.2 * (~ergoState.accretion ? 0.54))).clip(2.2, 16.0);
	};

	// ---------------------------------------------------------------------
	// 1. STRICTLY LOCAL METADATA, UID UPGRADE & VORTEX BUOYANCY SWAP
	// ---------------------------------------------------------------------
	ensureNodeMeta = { |nd|
		var degMod = (nd[\pitchStep] ? 0).mod(8);
		var prov   = #[0.10, 0.92, 0.18, 0.78, 0.12, 0.95, 0.20, 0.85][degMod];
		if(nd[\uid].isNil) {
			~ergoNextAutoUid = ~ergoNextAutoUid + 1;
			nd[\uid] = ~ergoNextAutoUid;
		};
		if(nd[\auto].isNil) {
			nd[\auto] = (
				provocateur: prov,
				cooldown:    0.6 + (degMod * 0.12),
				degeneracy:  0.0,
				collapseTau: 0.0,
				fissionTau:  0.0,
				avgEnergy:   (nd.energy ? 0.48).clip(0.15, 0.85),
				fluxInRate:  0.0,
				dLoc:        0.0,
				rLoc:        0.5,
				psiLoc:      0.0,
				reZ:         0.0,
				imZ:         0.0,
				sigCol:      0.0,
				sigRad:      0.0,
				sigShear:    0.0,
				sigDeg:      0.0
			);
		} {
			// Seamless live upgrade if hot-reloading over an older `08` session
			nd[\auto][\provocateur] = prov;
			nd[\auto][\avgEnergy]   = nd[\auto][\avgEnergy] ? (nd.energy ? 0.48).clip(0.15, 0.85);
		};
		nd[\auto];
	};

	findNodeIdxByUid = { |uid|
		var found = nil;
		if(uid.notNil) {
			~ergoLattice.nodes.do { |nd, idx|
				if(nd[\uid] == uid) { found = idx };
			};
		};
		found;
	};

	// Swaps two adjacent Deque slots while preserving their instantaneous (x, y)
	// so sinking vortices physically glide past healthy ones toward the boundary!
	swapAdjacentNodes = { |idxA, idxB|
		var nodes = ~ergoLattice.nodes;
		var n     = nodes.size;
		if((idxA >= 0) and: { idxB >= 0 } and: { idxA < n } and: { idxB < n } and: { idxA != idxB }) {
			var tmpNode = nodes[idxA];
			var edges   = ~ergoLattice.edges;
			var gauge   = ~ergoLattice[\gaugeAlpha];
			var remap   = { |k| if(k == idxA) { idxB } { if(k == idxB) { idxA } { k } } };

			nodes[idxA] = nodes[idxB];
			nodes[idxB] = tmpNode;

			if(edges.notNil and: { edges.size == n }) {
				var tmpRow = edges[idxA];
				edges[idxA] = edges[idxB];
				edges[idxB] = tmpRow;
				n.do { |r|
					var tv = edges[r][idxA];
					edges[r][idxA] = edges[r][idxB];
					edges[r][idxB] = tv;
				};
			};
			if(gauge.notNil and: { gauge.size == n }) {
				var tmpG = gauge[idxA];
				gauge[idxA] = gauge[idxB];
				gauge[idxB] = tmpG;
				n.do { |r|
					var gv = gauge[r][idxA];
					gauge[r][idxA] = gauge[r][idxB];
					gauge[r][idxB] = gv;
				};
			};

			~ergoLattice.solitons.do { |sol|
				sol.from = remap.value(sol.from);
				sol.to   = remap.value(sol.to);
			};
			nodes.do { |nd|
				if(nd[\mergePartner].notNil) { nd[\mergePartner] = remap.value(nd[\mergePartner]) };
				nd.iceTargetNode = remap.value(nd.iceTargetNode ? 0);
			};
			~ergoLattice.focusNode = remap.value(~ergoLattice.focusNode ? 0);
			~ergoState.focusSelect = ~ergoLattice.focusNode;
			if(~ergoLattice[\starHub].notNil)   { ~ergoLattice[\starHub]   = remap.value(~ergoLattice[\starHub]) };
			if(~ergoLattice[\dyadFocus].notNil) { ~ergoLattice[\dyadFocus] = remap.value(~ergoLattice[\dyadFocus]) };

			if(~ergoRelabelNodes.notNil)   { ~ergoRelabelNodes.value };
			if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
		};
	};

	// ---------------------------------------------------------------------
	// 2. FOCUS-PRESERVING SEMAPHORE EXECUTOR & OPERATOR-SOLITON LAUNCHER
	// ---------------------------------------------------------------------
	execScopedSemaphore = { |targetIdx, opIdx, headerPrefix, reasonDetail|
		var nodes = ~ergoLattice.nodes;
		var n     = nodes.size;
		if((n > 0) and: { ~ergoTriggerSemaphore.notNil } and: { ~ergoSemSpecs128.notNil }) {
			var tClp     = targetIdx.clip(0, n - 1);
			var savedFoc = (~ergoLattice.focusNode ? 0).clip(0, n - 1);
			var sp       = ~ergoSemSpecs128[opIdx.clip(0, 127)];
			~ergoLattice.focusNode = tClp;
			~ergoState.focusSelect = tClp;

			~ergoTriggerSemaphore.value(opIdx);

			~ergoLattice.focusNode = savedFoc.clip(0, ~ergoLattice.nodes.size - 1);
			~ergoState.focusSelect = ~ergoLattice.focusNode;

			if(sp.notNil and: { ~ergoLog.notNil }) {
				~ergoLog.value(
					headerPrefix ++ " -> [" ++ sp.acro ++ "] " ++ sp.name,
					sp.col,
					reasonDetail ? sp.tip
				);
			};
		};
	};

	launchOperatorSoliton = { |srcIdx, dstIdx, opIdx, mirrCost, stressTag|
		var nodes = ~ergoLattice.nodes;
		var n     = nodes.size;
		var sp    = if(~ergoSemSpecs128.notNil) { ~ergoSemSpecs128[opIdx] } { nil };
		if((sp.notNil) and: { srcIdx != dstIdx } and: { srcIdx < n } and: { dstIdx < n } and: { ~ergoEmitSoliton.notNil }) {
			var srcNd   = nodes[srcIdx];
			var dstNd   = nodes[dstIdx];
			var prevCnt = ~ergoLattice.solitons.size;

			srcNd.irrMass = (srcNd.irrMass - mirrCost).max(0.0);
			~ergoEmitSoliton.value(srcIdx, dstIdx, 0.44, false, true, sp.col, 0.86);

			if(~ergoLattice.solitons.size > prevCnt) {
				var sol = ~ergoLattice.solitons.last;
				sol[\isOpSoliton]  = true;
				sol[\opIdx]        = opIdx;
				sol[\opAcro]       = sp.acro;
				sol[\opCol]        = sp.col;
				sol[\casterUid]    = srcNd[\uid];
				sol[\wasReflected] = false;
				sol[\stressTag]    = stressTag;

				~ergoPadFlashUntil[opIdx] = Main.elapsedTime + 0.20;
				if(~ergoSyncPadLeds.notNil) { ~ergoSyncPadLeds.value(false) };
				if(~ergoLog.notNil) {
					~ergoLog.value(
						"[AUTO-SOLITON] " ++ srcNd[\shortLabel] ++ " ==[" ++ sp.acro ++ "]=> " ++ dstNd[\shortLabel],
						sp.col,
						"Spent -" ++ mirrCost.round(0.01) ++ " M_irr (" ++ stressTag ++ "); operator in causal transit at c_s."
					);
				};
			};
		};
	};

	// ---------------------------------------------------------------------
	// 3. DETERMINISTIC VARIATIONAL EVALUATORS (TIERS 1, 2, 3 & 4)
	// ---------------------------------------------------------------------
	evaluateTier1And2 = { |nCap|
		var nodes    = ~ergoLattice.nodes;
		var n        = nodes.size;
		var edges    = ~ergoLattice.edges;
		var gauge    = ~ergoLattice[\gaugeAlpha];
		var crowded  = n > (nCap + 0.45);
		var underCap = n < (nCap - 0.55);
		var bestNode = nil, bestAction = 0.0;
		var didCast  = false;

		n.do { |i|
			var nd     = nodes[i];
			var md     = nd.mods;
			var au     = nd[\auto];
			var isEdge = (i == 0) or: { i == (n - 1) };
			// Boundary nodes save a reproductive M_irr reserve when bath has room to grow!
			var minM   = if(underCap and: { isEdge } and: { au[\sigCol] < 0.58 }) { 0.54 } { 0.28 };
			var free   = (md.amp <= 0.0) and: { md.sleep <= 0.0 } and: { md.pinned <= 0.0 } and: { (md[\brittle] ? 0.0) <= 0.0 };

			if(free and: { au[\cooldown] <= 0.0 } and: { nd.irrMass >= minM }) {
				var maxSig = au[\sigCol].max(au[\sigRad]).max(au[\sigShear]).max(au[\sigDeg]);
				var act    = (0.35 + (0.65 * nd.irrMass)) * maxSig;
				if((maxSig >= 0.48) and: { act > bestAction }) {
					bestAction = act;
					bestNode   = i;
				};
			};
		};

		if(bestNode.notNil) {
			var i        = bestNode;
			var nd       = nodes[i];
			var md       = nd.mods;
			var au       = nd[\auto];
			var prov     = au[\provocateur];
			var phaseMod = (nd.phase / 2pi).wrap(0.0, 1.0);
			var cCol     = au[\sigCol];
			var cRad     = au[\sigRad];
			var cShr     = au[\sigShear];
			var cDeg     = au[\sigDeg];
			var dom      = cCol.max(cRad).max(cShr).max(cDeg);

			var richNbr = nil, richScore = 0.24;
			var needNbr = nil, needScore = 0.32;
			var foeNbr  = nil, foeScore  = 0.16;
			var allyNbr = nil, allyScore = 0.20;

			n.do { |j|
				if(j != i) {
					var wOut = edges[i][j], wIn = edges[j][i];
					if((wOut > 0.08) or: { wIn > 0.08 }) {
						var oth   = nodes[j];
						var gVal  = gauge[j][i];
						var align = (oth.phase - nd.phase - gVal).cos;
						var rSc   = wIn * (oth.energy - 0.26);
						var nSc   = wOut * ((1.0 - oth.weight) + (0.32 - oth.energy).max(0.0)) * (0.5 + (0.5 * align));
						var fSc   = (wIn + wOut) * 0.5 * ((if(oth.chi != nd.chi) { 0.70 } { 0.0 }) + (0.50 * (1.0 - align)));
						var aSc   = (wIn + wOut) * 0.5 * align * oth.weight;

						if(rSc > richScore) { richScore = rSc; richNbr = j };
						if(nSc > needScore) { needScore = nSc; needNbr = j };
						if(fSc > foeScore)  { foeScore  = fSc; foeNbr  = j };
						if(aSc > allyScore) { allyScore = aSc; allyNbr = j };
					};
				};
			};

			case
			// --- CHANNEL A: ERGOSPHERIC COLLAPSE DEFICIT (sigmaCol dominates) ---
			{ dom == cCol } {
				case
				// 1. Emergency metabolic burn of own M_irr via Hawking Bleed!
				{ (nd.energy < 0.22) and: { nd.irrMass >= 0.20 } } {
					execScopedSemaphore.value(i, 107,
						"[AUTO · " ++ nd[\shortLabel] ++ "]",
						"Starvation deficit=" ++ cCol.round(0.01) ++ ": metabolized M_irr reserve via Hawking Bleed!"
					);
					didCast = true;
				}
				// 2. Competitive Zero-Sum Siphon Soliton toward a richer neighbor
				{ richNbr.notNil and: { nd.irrMass >= 0.28 } and: { crowded or: { prov > 0.45 } or: { nd.energy < 0.16 } } } {
					launchOperatorSoliton.value(i, richNbr, 104, 0.10, "Resource Siphon=" ++ cCol.round(0.01));
					didCast = true;
				}
				// 3. Symbiotic Dyad Lifeline with strongest aligned partner (when not overcrowded)
				{ crowded.not and: { allyNbr.notNil } and: { nd.irrMass >= 0.28 } and: { (~ergoLattice[\dyadTimer] ? 0.0) <= 0.0 } } {
					launchOperatorSoliton.value(i, allyNbr, 39, 0.10, "Binding Dyad Lifeline");
					didCast = true;
				}
				// 4. Isolated vortex pinches off Satellite (+1) or opens Impedance Match
				{ (au[\dLoc] < 0.28) and: { (md[\satTimer] ? 0.0) <= 0.0 } and: { crowded.not } } {
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, 108,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Low conductance D=" ++ au[\dLoc].round(0.02) ++ ": pinched off orbital satellite (+1)."
					);
					didCast = true;
				}
				{ (md[\impMatch] ? 0.0) <= 0.0 } {
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, 57,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Opened reflectionless Impedance Match horn to harvest wave flux."
					);
					didCast = true;
				};
			}

			// --- CHANNEL B: RADIATION / BOMBARDMENT OVERLOAD (sigmaRad dominates) ---
			{ dom == cRad } {
				case
				// 1. Symbiotic Outward Gift (`E-DIST`) when bath has room & ally is needy
				{ crowded.not and: { needNbr.notNil } and: { nd.irrMass >= 0.28 } and: { prov < 0.62 } } {
					launchOperatorSoliton.value(i, needNbr, 120, 0.09, "Sharing surplus E_rot -> ally");
					didCast = true;
				}
				// 2. Under heterochiral bombardment: arm Phase-Conjugate Andreev Mirror!
				{ foeNbr.notNil and: { (md[\conjMir] ? 0.0) <= 0.0 } and: { prov >= 0.48 } } {
					nd.irrMass = (nd.irrMass - 0.09).max(0.0);
					execScopedSemaphore.value(i, 56,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.09 M]",
						"Bombardment load=" ++ cRad.round(0.01) ++ ": armed Phase-Conjugate Mirror!"
					);
					didCast = true;
				}
				// 3. High free energy + unsaturated horizon: Crystallize E_rot -> +M_irr!
				{ (nd.energy > 0.78) and: { nd.irrMass < 0.72 } and: { phaseMod < 0.65 } } {
					execScopedSemaphore.value(i, 106,
						"[AUTO · " ++ nd[\shortLabel] ++ " +M_irr]",
						"Crystallized excess E_rot into permanent horizon mass M_irr."
					);
					didCast = true;
				}
				// 4. Ballistic Packet Shield (`BAL-FLT`) or Threshold Q-Gate (`Q-GATE`)
				{ (md[\balShield] ? 0.0) <= 0.0 } {
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, 40,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Bombardment=" ++ cRad.round(0.01) ++ ": raised Ballistic Packet Shield."
					);
					didCast = true;
				}
				{ md.gate <= 0.0 } {
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, 6,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Bottled super-critical free energy inside Threshold Q-Gate (1.42)."
					);
					didCast = true;
				};
			}

			// --- CHANNEL C: STIFFNESS-COVARIANT QUADRATURE / CHIRAL SHEAR ---
			{ dom == cShr } {
				case
				// 1. Launch relational Operator Soliton at primary shear rival!
				//    Lethal `LOC-DMP` pruning is reserved for overcrowding (N > N*)
				//    or severe heterochiral clashes; under capacity, nodes negotiate phase/form!
				{ foeNbr.notNil and: { nd.irrMass >= 0.30 } and: { crowded or: { prov > 0.45 } or: { phaseMod > 0.50 } } } {
					var foe      = nodes[foeNbr];
					var hetClash = foe.chi != nd.chi;
					var opChoice = case
					{ foe.mods.shell > 0.0 }                                                   { 22 }  // Q-BRCH: shatter rival's shell
					{ crowded and: { foe.mods.damping <= 0.0 } and: { (prov > 0.40) or: { cShr > 0.56 } } } { 3 } // LOC-DMP: ecological pruning!
					{ crowded and: { foe.energy > 0.34 } }                                     { 104 } // E-SIPH: drain overcrowded rival
					{ hetClash and: { (prov > 0.78) and: { cShr > 0.78 } } }                   { 3 }   // LOC-DMP: severe chiral war
					{ hetClash }                                                               { 1 }   // CHI-INV: assimilate rival chirality!
					{ phaseMod < 0.52 }                                                        { 2 }   // SUB-PRJ: eigenfrequency overwrite
					{ true }                                                                   { 12 }; // VIS-PIN: clamp rival phase drift
					launchOperatorSoliton.value(i, foeNbr, opChoice, 0.11, "Shear=" ++ cShr.round(0.01));
					didCast = true;
				}
				// 2. Constitutional Anchor (`prov < 0.35`): Gyro Flywheel Inertia or Reflective Shell
				{ (prov < 0.35) and: { (md[\gyro] ? 0.0) <= 0.0 } } {
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, 42,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Shear=" ++ cShr.round(0.01) ++ ": engaged 4x Gyroscopic Flywheel Inertia."
					);
					didCast = true;
				}
				// 3. Liminal Provocateur (`prov >= 0.75`): Repulsive pi-Splay or Faraday Screen
				{ (prov >= 0.75) and: { (md[\repel] ? 0.0) <= 0.0 } and: { phaseMod > 0.55 } } {
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, 37,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Shear=" ++ cShr.round(0.01) ++ ": flipped local coupling K < 0 (pi-splay)."
					);
					didCast = true;
				}
				{ (md[\faraday] ? 0.0) <= 0.0 } {
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, 41,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Shear=" ++ cShr.round(0.01) ++ ": raised Faraday Screen against continuous pull."
					);
					didCast = true;
				}
				{ md.shell <= 0.0 } {
					nd.irrMass = (nd.irrMass - 0.09).max(0.0);
					execScopedSemaphore.value(i, 0,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.09 M]",
						"Shear=" ++ cShr.round(0.01) ++ ": raised golden Reflective Shell."
					);
					didCast = true;
				};
			}

			// --- CHANNEL D: RANK-1 DEGENERACY / STAGNATION (sigmaDeg dominates) ---
			{ true } {
				au[\degeneracy] = 0.0;
				case
				{ allyNbr.notNil and: { nd.irrMass >= 0.36 } and: { prov < 0.35 } and: { (md[\merger] ? 0.0) <= 0.0 } } {
					launchOperatorSoliton.value(i, allyNbr, 109, 0.11, "Degeneracy break -> Binary Merger");
					didCast = true;
				}
				{ prov >= 0.65 } {
					nd.irrMass = (nd.irrMass - 0.09).max(0.0);
					execScopedSemaphore.value(i, 1,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.09 M]",
						"Rank-1 degeneracy=" ++ cDeg.round(0.01) ++ ": spontaneous Z2 chiral symmetry break!"
					);
					didCast = true;
				}
				{ (nd.irrMass >= 0.52) and: { (md[\srcBeacon] ? 0.0) <= 0.0 } } {
					nd.irrMass = (nd.irrMass - 0.09).max(0.0);
					execScopedSemaphore.value(i, 60,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.09 M]",
						"High-mass anchor asserted Master Clock Beacon pacemaker."
					);
					didCast = true;
				}
				{ true } {
					var degOp = if(phaseMod < 0.5) { 70 } { 73 };
					nd.irrMass = (nd.irrMass - 0.08).max(0.0);
					execScopedSemaphore.value(i, degOp,
						"[AUTO · " ++ nd[\shortLabel] ++ " -0.08 M]",
						"Injected topological excitation to break rank-1 phase degeneracy."
					);
					didCast = true;
				};
			};

			if(didCast) {
				au[\cooldown] = 2.2;
				~ergoAuto[\globalCooldown] = 0.95;
			};
		};
		didCast;
	};

	// Evaluates 3-Node Phase-Locked Quorums (Rescue Triage + Chiral Sieve + Flow)
	evaluateQuorum = { |nCap|
		var nodes   = ~ergoLattice.nodes;
		var n       = nodes.size;
		var edges   = ~ergoLattice.edges;
		var gauge   = ~ergoLattice[\gaugeAlpha];
		var started = false;

		if(n >= 3) {
			var bestTriad = nil, bestQScore = 0.0;
			n.do { |hub|
				var nH = nodes[hub];
				if((nH.irrMass >= 0.42) and: { nH.weight >= 0.58 } and: { nH.mods.amp <= 0.0 }) {
					var allies = List[hub];
					n.do { |j|
						if((j != hub) and: { (edges[hub][j] + edges[j][hub]) > 0.16 }) {
							var nJ    = nodes[j];
							var align = (nJ.phase - nH.phase - gauge[j][hub]).cos;
							if((align > 0.78) and: { nJ.irrMass >= 0.38 } and: { nJ.weight >= 0.52 }) {
								allies.add(j);
							};
						};
					};
					if(allies.size >= 3) {
						var triad = allies.keep(3);
						var qSc   = triad.sum({ |idx| nodes[idx].irrMass });
						if(qSc > bestQScore) { bestQScore = qSc; bestTriad = triad };
					};
				};
			};

			if(bestTriad.notNil) {
				var hubNode   = nodes[bestTriad[0]];
				var hubProv   = hubNode[\auto][\provocateur];
				var curTopo   = ~ergoLattice[\graphTopo] ? \native;
				var onRing    = (curTopo == \c8Ring) or: { curTopo == \dirCyc };
				var meanAvgE  = bestTriad.sum({ |k| nodes[k][\auto][\avgEnergy] }) / 3.0;
				var meanShr   = bestTriad.sum({ |k| nodes[k][\auto][\sigShear] }) / 3.0;
				var meanDeg   = bestTriad.sum({ |k| nodes[k][\auto][\sigDeg] }) / 3.0;
				var hasHetDef = nodes.any({ |nd| nd.chi < 0 });
				var phSelect  = (hubNode.phase / 2pi).wrap(0.0, 1.0);
				var canRescue = (n <= (nCap + 0.4)) and: { meanAvgE > 0.44 } and: { (~ergoAuto[\rescueCooldown] ? 0.0) <= 0.0 };
				var allyDying = canRescue and: {
					(0 .. (n - 1)).any({ |m|
						var nm = nodes[m];
						(nm.weight < 0.28) and: { nm.chi == hubNode.chi } and: {
							bestTriad.any({ |k| edges[k][m] > 0.10 })
						};
					});
				};
				var qOp = nil, qReason = "", isRescue = false;

				case
				// 1. Selective Homochiral Rescue (only within bath carrying capacity N*)
				{ allyDying } {
					qOp      = if(phSelect < 0.65) { 4 } { 20 }; // VIT-RST or ECL-REV
					qReason  = "Surplus homochiral coalition rescued ally (within bath capacity N*)";
					isRescue = true;
				}
				// 2. Ergodic Anti-Stagnation / Symmetry-Breaking Quorum (escapes Ring basins!)
				{ meanDeg > 0.52 } {
					if(onRing) {
						qOp = case
						{ (~ergoLattice[\berryFluxActive] ? false).not and: { phSelect < 0.26 } } { 36 } // BER-PLQ
						{ hubProv >= 0.55 } {
							case
							{ phSelect < 0.58 } { 5 }  // WRM-RWR: fold stagnant ring into wormholes!
							{ phSelect < 0.80 } { 35 } // CHIM-2K: split ring into modular Chimera cliques!
							{ true }            { 34 } // BIP-K_AB: cross-partition bipartite weave!
						}
						{ phSelect < 0.62 } { -1 } // NAT-MET: C1-relax ring back to Native Pinned Lattice!
						{ true }            { 64 };// BLC+1: traveling Bloch wave around ring
					} {
						if(curTopo != \native) {
							qOp = case
							{ phSelect < 0.38 } { -1 } // NAT-MET: relax wormholes/cliques back to Native!
							{ phSelect < 0.64 } { 33 } // DIR-CYC: spin up directed Hatano-Nelson ring
							{ phSelect < 0.84 } { 64 } // BLC+1
							{ true }            { 54 };// AHEB-HM
						} {
							qOp = case
							{ (~ergoLattice[\berryFluxActive] ? false).not and: { phSelect < 0.28 } } { 36 } // BER-PLQ
							{ phSelect < 0.52 } { 64 } // BLC+1
							{ phSelect < 0.72 } { 33 } // DIR-CYC
							{ phSelect < 0.88 } { 5 }  // WRM-RWR
							{ true }            { 35 };// CHIM-2K
						};
					};
					bestTriad.do { |k| nodes[k][\auto][\degeneracy] = 0.0 };
					qReason = "Ergodic quorum broke stagnation out of " ++ curTopo.asString;
				}
				// 3. Ergodic Shear / Constitutional Quorum (never re-casts active graph onto itself!)
				{ meanShr > 0.48 } {
					qOp = case
					{ hasHetDef and: { hubNode.chi > 0 } and: { phSelect < 0.42 } }                   { 43 } // CHI-SIV
					{ (~ergoState.torsion.abs > 0.08) and: { (~ergoLattice[\specMode] != \farQnt) } } { 76 } // FAR-QNT
					{ (~ergoLattice[\berryFluxActive] ? false) and: { phSelect < 0.30 } }             { 52 } // GAU-FLT
					{ n > (nCap + 0.9) } {
						if((curTopo != \chimK4) and: { phSelect < 0.48 }) { 35 } { 54 }; // CHIM-2K or AHEB-HM
					}
					{ (hubNode.irrMass >= 0.70) and: { curTopo != \k17Star } and: { phSelect < 0.34 } } { 48 } // STAR-HUB
					{ onRing } {
						case
						{ (curTopo == \dirCyc) and: { phSelect < 0.36 } } { 49 } // ADJ-TRN: flip directed current!
						{ phSelect < 0.72 }                               { -1 } // NAT-MET: shed ring shear -> Native!
						{ true }                                          { 38 };// HEB-PLS: grow associative chords
					}
					{ (curTopo != \native) and: { phSelect < 0.36 } } { -1 } // NAT-MET: return to Native geometry
					{ phSelect < 0.68 }                               { 38 } // HEB-PLS
					{ true }                                          { 32 };// C_N-RNG
					qReason = "Constitutional quorum re-routed shear from " ++ curTopo.asString;
				};

				if(qOp.notNil and: { (qOp == -1) or: { ~ergoSemSpecs128[qOp].notNil } }) {
					var acroStr = if(qOp == -1) { "NAT-MET" } { ~ergoSemSpecs128[qOp].acro };
					var colStr  = if(qOp == -1) { "#38bdf8" } { ~ergoSemSpecs128[qOp].col };
					if(isRescue) { ~ergoAuto[\rescueCooldown] = 6.5 };
					~ergoAuto[\quorumCharge] = (
						uids:   bestTriad.collect({ |k| nodes[k][\uid] }).asArray,
						opIdx:  qOp,
						acro:   acroStr,
						col:    colStr,
						reason: qReason,
						age:    0.0,
						dur:    0.68
					);
					~ergoAuto[\globalCooldown] = 1.35;
					started = true;
				};
			};
		};
		started;
	};

	// Evaluates Tier-4 Cycle-Averaged Cytokinesis (+1), Buoyancy Drift & Evaporation (-1)
	evaluateCobordisms = { |dTau, nCap|
		var nodes    = ~ergoLattice.nodes;
		var n        = nodes.size;
		var rho      = n / nCap.max(1.0);
		var crowdEx  = (rho - 0.85).max(0.0);
		var reqMirr  = (0.56 + (0.34 * crowdEx)).clip(0.54, 0.96);
		var reqAvgE  = (0.42 + (0.30 * crowdEx)).clip(0.40, 0.88);
		var allowBud = n < (nCap - 0.15);
		var mutated  = false;
		var minN     = ~ergoMinNodes ? 2;
		var maxN     = ~ergoMaxNodes ? 16;

		// A. Update Schwarzschild collapse & cycle-averaged extremality integrators
		n.do { |i|
			var nd = nodes[i];
			var au = nd[\auto];
			var collapsing = (nd.weight < 0.22) or: {
				(au[\avgEnergy] < 0.12) and: { nd.irrMass < 0.06 } and: { nd.weight < 0.44 }
			};
			var extremal = allowBud and: { (i == 0) or: { i == (n - 1) } } and: {
				(nd.irrMass >= reqMirr) and: { au[\avgEnergy] >= reqAvgE } and: {
					nd.weight >= 0.84
				} and: { nd.mods.damping <= 0.0 } and: { au[\sigCol] < 0.28 }
			};

			au[\collapseTau] = if(collapsing) {
				(au[\collapseTau] + dTau).min(4.0);
			} {
				(au[\collapseTau] - (dTau * 1.10)).max(0.0);
			};

			au[\fissionTau] = if(extremal) {
				(au[\fissionTau] + dTau).min(3.0);
			} {
				(au[\fissionTau] - (dTau * 0.75)).max(0.0);
			};
		};

		// B. Hydrodynamic Buoyancy: Sinking interior vortices drift slot-by-slot to boundary!
		if((~ergoAuto[\buoyancyCooldown] <= 0.0) and: { n >= 4 }) {
			var sinkIdx = (1 .. (n - 2)).detect({ |k| nodes[k][\auto][\collapseTau] >= 0.40 });
			if(sinkIdx.notNil) {
				var dir = if(sinkIdx < (n * 0.5)) { -1 } { 1 };
				var nbr = sinkIdx + dir;
				if(nodes[nbr][\auto][\collapseTau] < (nodes[sinkIdx][\auto][\collapseTau] - 0.08)) {
					swapAdjacentNodes.value(sinkIdx, nbr);
					~ergoAuto[\buoyancyCooldown] = 0.22;
				};
			};
		};

		if(~ergoAuto[\cobordCooldown] <= 0.0) {
			// 1. Deque Boundary Schwarzschild Evaporation (Real Mortality: dN = -1 at 1.05 tau)
			if((n > minN) and: { ~ergoPopDeque.notNil }) {
				var frontDead = nodes[0][\auto][\collapseTau] >= 1.05;
				var backDead  = nodes[n - 1][\auto][\collapseTau] >= 1.05;
				if(frontDead or: { backDead }) {
					var side   = if(frontDead) { \front } { \back };
					var victim = if(frontDead) { nodes[0][\shortLabel] } { nodes[n - 1][\shortLabel] };
					~ergoPopDeque.value(side);
					~ergoAuto[\cobordCooldown] = 1.15;
					~ergoAuto[\globalCooldown] = 0.70;
					if(~ergoLog.notNil) {
						~ergoLog.value(
							"[AUTO-EVAPORATION] " ++ victim ++ " Collapsed -> N = " ++ ~ergoLattice.nodes.size ++ " (N*≈" ++ nCap.round(0.1) ++ ")",
							"#fb7185",
							"Boundary ergosphere fell below Schwarzschild maintenance floor for 1.05 tau."
						);
					};
					mutated = true;
				};
			};

			// 2. Conserved Boundary Cytokinesis Fission (Super-Critical Birth: dN = +1 at 0.90 tau)
			if(mutated.not and: { n < maxN } and: { allowBud } and: { ~ergoPushDeque.notNil }) {
				var frontReady = nodes[0][\auto][\fissionTau] >= 0.90;
				var backReady  = nodes[n - 1][\auto][\fissionTau] >= 0.90;
				if(frontReady or: { backReady }) {
					var fBias   = (3.5 - ((nodes[0][\pitchStep] ? 0) - 1 - 3.5).abs) * 0.04;
					var bBias   = (3.5 - ((nodes[n - 1][\pitchStep] ? 7) + 1 - 3.5).abs) * 0.04;
					var fScore  = nodes[0].irrMass + fBias;
					var bScore  = nodes[n - 1].irrMass + bBias;
					var isFront = frontReady and: { backReady.not or: { fScore >= bScore } };
					var side    = if(isFront) { \front } { \back };
					var pNode   = if(isFront) { nodes[0] } { nodes[n - 1] };
					var pName   = pNode[\shortLabel];
					var pAvgE   = pNode[\auto][\avgEnergy];
					var sharedE = pNode.energy * 0.40;
					var childNode;

					// Conserve M_irr (-0.28 -> 0.20 child + 0.08 work) & E_rot (60%/40%)!
					pNode.irrMass = (pNode.irrMass - 0.28).max(0.16);
					pNode.energy  = (pNode.energy - sharedE).max(0.22);
					pNode[\auto][\fissionTau] = 0.0;
					~ergoPushDeque.value(side);

					childNode = if(isFront) { ~ergoLattice.nodes.first } { ~ergoLattice.nodes.last };
					ensureNodeMeta.value(childNode);
					childNode.irrMass = 0.20;
					childNode.energy  = sharedE.clip(0.24, 0.58);
					childNode[\auto][\avgEnergy] = (pAvgE * 0.85).clip(0.28, 0.65);
					~ergoAuto[\cobordCooldown] = 1.85;
					~ergoAuto[\globalCooldown] = 0.85;

					if(~ergoLog.notNil) {
						~ergoLog.value(
							"[AUTO-FISSION] " ++ pName ++ " -> " ++ childNode[\shortLabel] ++ " (N = " ++ ~ergoLattice.nodes.size ++ ", N*≈" ++ nCap.round(0.1) ++ ")",
							if(isFront) { "#34d399" } { "#38bdf8" },
							"Boundary cytokinesis (-0.28 M_irr & 40% E_rot shared with daughter toward bath N*)."
						);
					};
					mutated = true;
				};
			};
		};
		mutated;
	};

	// ---------------------------------------------------------------------
	// 4. 60 Hz PRE/POST PHYSICS HOOKS (BATH SURPLUS, STIFFNESS & SENSING)
	// ---------------------------------------------------------------------
	preStepAutonomy = { |dt|
		var nodes  = ~ergoLattice.nodes;
		var nNodes = nodes.size;
		var suspOn = (~ergoLattice[\pktSuspendTimer] ? 0.0) > 0.0;

		nodes.do { |nd| ensureNodeMeta.value(nd) };

		~ergoAuto[\impendingOps].clear;
		~ergoLattice.solitons.do { |sol|
			if(sol[\isOpSoliton] ? false) {
				var willHit = suspOn.not and: { (sol.pos + (sol.speed * dt)) >= 1.0 };
				var dstUid  = if((sol.to >= 0) and: { sol.to < nNodes }) { nodes[sol.to][\uid] } { nil };
				~ergoAuto[\impendingOps].add((
					sol:           sol,
					prevReflected: sol.reflected,
					willHit:       willHit,
					dstUid:        dstUid
				));
			};
		};
	};

	postStepAutonomy = { |dt|
		var nodes       = ~ergoLattice.nodes;
		var nNodes      = nodes.size;
		var edges       = ~ergoLattice.edges;
		var gauge       = ~ergoLattice[\gaugeAlpha];
		var coup        = (~ergoState.coupling ? 0.56).clip(0.08, 1.0);
		var accRate     = ~ergoState.accretion ? 0.54;
		var ocMult      = if((~ergoLattice.overclockTimer ? 0.0) > 0.0) { 1.85 } { 1.0 };
		var fwOn        = (~ergoLattice.firewallTimer ? 0.0) > 0.0;
		var merOn       = (~ergoLattice[\meridionalTimer] ? 0.0) > 0.0;
		var dTau        = dt / ((~ergoLattice.tripSec ? 4.4).max(0.8));
		var fluxDecay   = exp(dt.neg / 0.65);
		var avgAlpha    = 1.0 - exp(dTau.neg / 1.35);
		var stiffScale  = 0.24 + (0.76 * coup.pow(1.35));
		var hetStiff    = 0.55 + (0.45 * coup);
		var nCap        = carryingCapacity.value;
		var bathShare   = (nCap / nNodes.max(1).asFloat).clip(0.16, 1.40);
		var surplusFrac = (bathShare - 1.0).max(0.0);
		var crowdFrac   = (1.0 - bathShare).max(0.0);
		var autoLive    = ~ergoState[\autonomyOn] ? false;
		var topoSpec    = ~ergoCurrentTopoSpec.value;
		var qc          = ~ergoAuto[\quorumCharge];

		~ergoAuto[\nCap] = nCap;
		nodes.do { |nd| ensureNodeMeta.value(nd) };

		// Smoothly glide buoyancy-swapped coordinates into their new pinned sites
		if(~ergoTopoMorphRoutine.isNil and: { topoSpec.notNil } and: { (topoSpec[\nNodes] ? 0) == nNodes }) {
			var glideAlpha = (dt * 5.5).min(1.0);
			nNodes.do { |i|
				var nd = nodes[i];
				var tx = topoSpec[\physXY][i][0], ty = topoSpec[\physXY][i][1];
				var tp = topoSpec[\pans][i];
				nd.x   = nd.x   + ((tx - nd.x)   * glideAlpha);
				nd.y   = nd.y   + ((ty - nd.y)   * glideAlpha);
				nd.pan = nd.pan + ((tp - nd.pan) * glideAlpha);
			};
		};

		// A. Resolve Operator-Soliton Reflections, Andreev Conjugations & Arrivals
		~ergoAuto[\impendingOps].do { |rec|
			var sol        = rec[\sol];
			var stillAlive = ~ergoLattice.solitons.includes(sol);

			if(stillAlive) {
				if(rec[\prevReflected].not and: { sol.reflected }) {
					var reflIdx = findNodeIdxByUid.value(rec[\dstUid]);
					var reflNd  = if(reflIdx.notNil) { nodes[reflIdx] } { nil };
					var isConj  = reflNd.notNil and: { (reflNd.mods[\conjMir] ? 0.0) > 0.0 };

					sol[\wasReflected] = true;
					if(isConj) {
						var dualOp = conjugateOpMap[sol[\opIdx]] ? sol[\opIdx];
						var sp     = ~ergoSemSpecs128[dualOp];
						sol[\opIdx]  = dualOp;
						sol[\opAcro] = if(sp.notNil) { sp.acro } { sol[\opAcro] };
						sol[\opCol]  = "#d946ef";
						if(~ergoLog.notNil) {
							~ergoLog.value(
								"[CONJ-MIRROR] " ++ reflNd[\shortLabel] ++ " Inverted Soliton -> [" ++ sol[\opAcro] ++ "]",
								"#d946ef",
								"Andreev reflection phase-conjugated incoming operator into its dual!"
							);
						};
					} {
						if(reflNd.notNil and: { ~ergoLog.notNil }) {
							~ergoLog.value(
								"[SHIELD-BOUNCE] " ++ reflNd[\shortLabel] ++ " Reflected [" ++ sol[\opAcro] ++ "]",
								"#fbbf24",
								"Operator soliton bounced elastically back toward its emitter!"
							);
						};
					};
				};
			} {
				if(rec[\willHit]) {
					var dstIdx = findNodeIdxByUid.value(rec[\dstUid]);
					if(dstIdx.notNil) {
						var dstNd = nodes[dstIdx];
						if((dstNd.mods.amp ? 0.0) <= 0.0) {
							execScopedSemaphore.value(
								dstIdx,
								sol[\opIdx],
								"[OP-IMPACT on " ++ dstNd[\shortLabel] ++ "]",
								if(sol[\wasReflected] ? false) {
									"Reflected operator soliton struck back at emitter!"
								} {
									"Causal operator soliton arrived (" ++ (sol[\stressTag] ? "field work") ++ ")."
								}
							);
						};
					};
				};
			};
		};
		~ergoAuto[\impendingOps].clear;

		// B. Stiffness-Covariant Sensing & Closed Finite-Bath Energetics
		if((nNodes > 0) and: { edges.notNil } and: { edges.size == nNodes }) {
			nNodes.do { |i|
				var nd       = nodes[i];
				var md       = nd.mods;
				var au       = nd[\auto];
				var dLoc     = 0.0, reZ = 0.0, imZ = 0.0, hetShear = 0.0;
				var rLoc, sigCol, sigRad, sigShear;

				nNodes.do { |j|
					if(j != i) {
						var wIn = edges[j][i];
						if(wIn > 0.01) {
							var oth      = nodes[j];
							var blockEq  = fwOn  and: { ~ergoCrossesEquatorialSeam.value(j, i) };
							var blockMer = merOn and: { ~ergoCrossesMeridionalSeam.value(j, i) };
							if(blockEq.not and: { blockMer.not } and: { (oth.mods[\sinkDiode] ? 0.0) <= 0.0 }) {
								var wEff = wIn * oth.weight;
								var gVal = if(gauge.notNil and: { j < gauge.size } and: { i < gauge[j].size }) { gauge[j][i] } { 0.0 };
								var dPhi = oth.phase - nd.phase - gVal;
								dLoc = dLoc + wEff;
								reZ  = reZ  + (wEff * dPhi.cos);
								imZ  = imZ  + (wEff * dPhi.sin);
								if(oth.chi != nd.chi) { hetShear = hetShear + wEff };
							};
						};
					};
				};

				rLoc = if(dLoc > 0.04) { (hypot(reZ, imZ) / dLoc).clip(0.0, 1.0) } { 0.0 };
				au[\dLoc]       = dLoc;
				au[\rLoc]       = rLoc;
				au[\reZ]        = reZ;
				au[\imZ]        = imZ;
				au[\psiLoc]     = atan2(imZ, reZ);
				au[\fluxInRate] = (au[\fluxInRate] * fluxDecay) + (nd.inEnergyBuf * dt * 2.2);

				// Stiffness-covariant shear: gentle drift in soft ambient media, sharp torque at high stiffness or chiral clash!
				sigShear = if(dLoc > 0.06) {
					var dSafe     = dLoc.max(0.15);
					var driftTerm = (((1.0 - rLoc) * 0.62) + ((imZ.abs / dSafe) * 0.48)) * stiffScale;
					var chirTerm  = (hetShear / dSafe) * 0.78 * hetStiff;
					((driftTerm + chirTerm) * (0.45 + (0.55 * dLoc.min(1.2)))).clip(0.0, 1.25);
				} {
					0.0;
				};

				// Closed Finite-Bath Thermodynamics (when Autonomy is LIVE)
				if(autoLive and: { md.amp <= 0.0 } and: { md.sleep <= 0.0 }) {
					var capE     = if(md.gate > 0.0) { 1.42 } { 1.12 };
					var slipBell = if(nd.slipProg > 0.0) { (pi * nd.slipProg).sin.squared } { 0.0 };
					var rawIn    = nd.weight * (0.045 + (accRate * 0.16)) * (0.45 + (nd.effSpin * 0.85)) * ocMult * (1.0 - slipBell);
					var crowdTax = crowdFrac * rawIn * dt;
					var surplusE = surplusFrac * 0.026 * nd.weight * ocMult * (1.0 - slipBell) * dt;
					var basalE   = (0.008 + (0.012 * nd.effSpin) + (0.020 * crowdFrac) + (0.012 * sigShear)) * dt;
					var anabolM  = if((nd.weight > 0.75) and: { au[\avgEnergy] > 0.36 }) { surplusFrac * 0.042 * dTau } { 0.0 };
					var basalM   = (0.004 + (0.016 * (1.0 - nd.weight)) + (0.010 * crowdFrac) + (0.006 * sigShear)) * dTau;

					if(((~ergoLattice.adiabaticTimer ? 0.0) > 0.0) or: { md.iceStorm > 0.0 }) {
						crowdTax = crowdTax * 0.62;
						surplusE = surplusE * 0.62;
					};

					nd.energy  = (nd.energy + surplusE - crowdTax - basalE).clip(0.0, capE);
					nd.irrMass = (nd.irrMass + anabolM - basalM).clip(0.0, 1.0);

					// Maturana-Varela Boundary Wilt: without E_rot or M_irr reserves, vacuum squeezes w_i shut!
					if((nd.energy < 0.15) and: { nd.irrMass < 0.08 }) {
						var deficit = 1.0 - (nd.energy / 0.15);
						var wilt    = (0.045 + (0.25 * deficit * (1.0 + (0.65 * sigShear) + (0.65 * crowdFrac)))) * dTau;
						nd.weight = (nd.weight - wilt).max(0.04);
					};
				};

				// Update 1.35-tau cycle-averaged metabolic vitality <E_i>
				au[\avgEnergy] = (au[\avgEnergy] * (1.0 - avgAlpha)) + (nd.energy * avgAlpha);

				sigCol = (
					((1.0 - nd.weight).squared * 1.45) +
					((0.24 - au[\avgEnergy]).max(0.0) * 1.75) +
					((0.20 - dLoc).max(0.0) * 1.25)
				).clip(0.0, 1.25);

				// Radiation overload responds to external bombardment & bottled super-criticality (not normal sawtooths)
				sigRad = (
					((nd.energy - 0.96).max(0.0) * 1.65) +
					(nd.inEnergyBuf * 1.45) +
					(au[\fluxInRate] * 0.95)
				).clip(0.0, 1.25);

				if((rLoc > 0.88) and: { sigCol < 0.25 } and: { au[\avgEnergy] > 0.30 } and: { dLoc > 0.20 }) {
					au[\degeneracy] = (au[\degeneracy] + (dTau * (0.32 + (0.28 * au[\provocateur])))).min(3.4);
				} {
					au[\degeneracy] = (au[\degeneracy] - (dTau * 0.65)).max(0.0);
				};

				au[\sigCol]   = sigCol;
				au[\sigRad]   = sigRad;
				au[\sigShear] = sigShear;
				au[\sigDeg]   = (au[\degeneracy] / 2.6).clip(0.0, 1.20);
				au[\cooldown] = (au[\cooldown] - dTau).max(0.0);
			};
		};

		~ergoAuto[\globalCooldown]   = (~ergoAuto[\globalCooldown]   - dTau).max(0.0);
		~ergoAuto[\cobordCooldown]   = (~ergoAuto[\cobordCooldown]   - dTau).max(0.0);
		~ergoAuto[\buoyancyCooldown] = (~ergoAuto[\buoyancyCooldown] - dTau).max(0.0);
		~ergoAuto[\rescueCooldown]   = (~ergoAuto[\rescueCooldown]   - dTau).max(0.0);

		// C. Advance Active 3-Node Quorum Convergence Arc
		if(qc.notNil) {
			qc[\age] = qc[\age] + dt;
			if(qc[\age] >= qc[\dur]) {
				var validIdxs = qc[\uids].collect({ |u| findNodeIdxByUid.value(u) }).select(_.notNil);
				~ergoAuto[\quorumCharge] = nil;
				if(autoLive and: { validIdxs.size >= 2 }) {
					validIdxs.do { |idx|
						nodes[idx].irrMass = (nodes[idx].irrMass - 0.09).max(0.0);
						nodes[idx][\auto][\cooldown] = 2.4;
					};
					if(qc[\opIdx] == -1) {
						var fNode = nodes[validIdxs.first];
						var e2    = (~ergoState.fundMidi + 12).midicps * fNode.formRatio;
						~ergoLattice[\graphTopo]   = \native;
						~ergoLattice[\dirReversed] = false;
						if(~ergoSetTopology.notNil) {
							~ergoSetTopology.value(~ergoState[\activeTopology] ? 0);
						} {
							~ergoApplyGraphMode.value(\native, false);
						};
						if(~ergoPlaySealSynth.notNil) {
							~ergoPlaySealSynth.value(e2, 31, 4, 1.25, fNode.pan, 0.22);
						};
						if(~ergoSpawnVfx.notNil) {
							~ergoSpawnVfx.value(\graphMorph, (topoSym: \native, col: "#38bdf8", maxAge: 0.85));
						};
						if(~ergoLog.notNil) {
							~ergoLog.value(
								"[QUORUM · " ++ validIdxs.size ++ "x-0.09 M] -> [NAT-MET] Native Pinned Metric",
								"#38bdf8",
								qc[\reason] ++ " (preserved M_irr, spins & phases)."
							);
						};
					} {
						execScopedSemaphore.value(
							validIdxs.first,
							qc[\opIdx],
							"[QUORUM · " ++ validIdxs.size ++ "x-0.09 M]",
							qc[\reason]
						);
					};
				};
			};
		};

		// D. Trigger Autonomous Cobordisms, Quorums, or Single-Horizon Actions
		if(autoLive) {
			var didMutate = evaluateCobordisms.value(dTau, nCap);
			if(didMutate.not and: { ~ergoAuto[\quorumCharge].isNil } and: { ~ergoAuto[\globalCooldown] <= 0.0 }) {
				var qStarted = evaluateQuorum.value(nCap);
				if(qStarted.not) { evaluateTier1And2.value(nCap) };
			};
		};
	};

	// ---------------------------------------------------------------------
	// 5. QT6 RADAR OVERLAY (OPERATOR SOLITONS, QUORUMS, N* BATH & CUES)
	// ---------------------------------------------------------------------
	drawAutonomyOverlay = { |uv|
		if(~ergoLattice.notNil and: { ~ergoState.notNil } and: { ~ergoLattice.nodes.notEmpty }) {
			var lat       = ~ergoLattice;
			var nodes     = lat.nodes;
			var nNodes    = nodes.size;
			var s         = (~ergoUiScale ? 1.25).clip(0.85, 2.0);
			var w         = uv.bounds.width, h = uv.bounds.height;
			var cx        = w * 0.5, cy = h * 0.5;
			var userZoom  = (if(~ergoState.notNil) { ~ergoState[\radarUserZoom] ? 1.0 } { 1.0 }).clip(0.54, 1.85);
			var densitySc = (8.0 / nNodes.max(3).asFloat).pow(0.56).clip(0.60, 1.24);
			var cellR     = ((w * 0.108).min(h * 0.168)) * densitySc * userZoom;
			var edgesMat  = lat.edges;
			var nEdg      = if(edgesMat.notNil) { edgesMat.size.min(nNodes) } { 0 };
			var now       = Main.elapsedTime;
			var fontTag   = Font("JetBrains Mono", (8.2 * s).round(0.5), true);
			var pts       = Array.fill(nNodes, { |i| ~ergoRadarProjectXY.value(w, h, nodes[i].x, nodes[i].y) });
			var qc        = ~ergoAuto[\quorumCharge];
			var opPt;

			opPt = { |i, j, t|
				var pA  = pts[i], pB = pts[j];
				var wAB = if((i < nEdg) and: { j < edgesMat[i].size }) { edgesMat[i][j] } { 0.0 };
				var wBA = if((j < nEdg) and: { i < edgesMat[j].size }) { edgesMat[j][i] } { 0.0 };
				var mx  = (pA.x + pB.x) * 0.5, my = (pA.y + pB.y) * 0.5;
				var dx  = pB.x - pA.x, dy = pB.y - pA.y;
				var len = hypot(dx, dy).max(1.0);
				var nx  = dy.neg / len, ny = dx / len;
				var bow = 0.0, ctrl, u = 1.0 - t;

				if((wAB - wBA).abs > 0.12) {
					bow = 0.11 * len;
				} {
					if(lat.rewired or: { len > (cellR * 3.15) }) {
						var rx = mx - cx, ry = my - cy, rDist = hypot(rx, ry);
						var symSgn = if(dx.abs > 1.0) { dx.sign } { if(dy >= 0.0) { 1.0 } { -1.0 } };
						var occ = (0 .. (nNodes - 1)).any({ |k|
							(k != i) and: { k != j } and: { hypot(pts[k].x - mx, pts[k].y - my) < (cellR * 0.85) }
						});
						bow = if(occ) {
							symSgn * (cellR * 1.15);
						} {
							if(rDist < (cellR * 0.35)) { symSgn * (len * 0.14) } {
								(if(((nx * rx) + (ny * ry)) >= 0.0) { 1.0 } { -1.0 }) * (len * 0.14);
							};
						};
					};
				};
				ctrl = Point(mx + (nx * bow), my + (ny * bow));
				Point(
					(u * u * pA.x) + (2.0 * u * t * ctrl.x) + (t * t * pB.x),
					(u * u * pA.y) + (2.0 * u * t * ctrl.y) + (t * t * pB.y)
				);
			};

			// 1. Rotating Diamond Vector-Boson Sigil & [ACRO] Pill on Operator Solitons
			lat.solitons.do { |sol|
				if((sol[\isOpSoliton] ? false) and: { sol.from >= 0 } and: { sol.to >= 0 } and: { sol.from < nNodes } and: { sol.to < nNodes }) {
					var hp   = opPt.value(sol.from, sol.to, sol.pos.clip(0.0, 1.0));
					var colS = sol[\opCol] ? sol.color;
					var dr   = 10.5 * s * densitySc.clip(0.75, 1.15);

					Pen.use {
						Pen.translate(hp.x, hp.y);
						Pen.rotate(now * 4.2 * sol.chi);
						Pen.strokeColor = hexCol.value(colS, 0.96);
						Pen.width = 2.0 * s;
						Pen.moveTo(Point(0, dr.neg));
						Pen.lineTo(Point(dr, 0));
						Pen.lineTo(Point(0, dr));
						Pen.lineTo(Point(dr.neg, 0));
						Pen.lineTo(Point(0, dr.neg));
						Pen.stroke;
					};

					Pen.use {
						var pillR = Rect(hp.x - (28 * s), hp.y - dr - (15 * s), 56 * s, 13 * s);
						Pen.fillColor = Color(0.04, 0.06, 0.10, 0.88);
						Pen.addRoundedRect(pillR, 3 * s, 3 * s);
						Pen.fill;
						Pen.strokeColor = hexCol.value(colS, 0.85);
						Pen.width = 1.0 * s;
						Pen.addRoundedRect(pillR, 3 * s, 3 * s);
						Pen.stroke;
						Pen.stringCenteredIn(sol[\opAcro] ? "OP", pillR, fontTag, hexCol.value(colS, 1.0));
					};
				};
			};

			// 2. 3-Node Quorum Convergence Beams & Impending Operator Badge
			if(qc.notNil) {
				var qIdxs = qc[\uids].collect({ |u| findNodeIdxByUid.value(u) }).select(_.notNil);
				if(qIdxs.size >= 2) {
					var u   = (qc[\age] / qc[\dur].max(0.1)).clip(0.0, 1.0);
					var qx  = qIdxs.sum({ |k| pts[k].x }) / qIdxs.size;
					var qy  = qIdxs.sum({ |k| pts[k].y }) / qIdxs.size;
					var qPt = Point(qx, qy);
					var rr  = ((1.0 - u) * cellR * 1.45).max(8.0 * s);

					Pen.use {
						Pen.strokeColor = hexCol.value(qc[\col], 0.35 + (u * 0.55));
						Pen.width = (1.6 + (u * 1.4)) * s;
						qIdxs.do { |k|
							var np = pts[k];
							var bx = np.x + ((qx - np.x) * u);
							var by = np.y + ((qy - np.y) * u);
							Pen.moveTo(np); Pen.lineTo(qPt); Pen.stroke;
							Pen.fillColor = hexCol.value(qc[\col], 0.95);
							Pen.addOval(Rect(bx - (3.5 * s), by - (3.5 * s), 7 * s, 7 * s));
							Pen.fill;
						};
						Pen.addOval(Rect(qx - rr, qy - rr, rr * 2, rr * 2));
						Pen.stroke;

						Pen.fillColor = Color(0.04, 0.06, 0.10, 0.90);
						Pen.addRoundedRect(Rect(qx - (44 * s), qy - (8 * s), 88 * s, 16 * s), 4 * s, 4 * s);
						Pen.fill;
						Pen.stringCenteredIn("QUORUM · " ++ qc[\acro], Rect(qx - (44 * s), qy - (8 * s), 88 * s, 16 * s), fontTag, hexCol.value(qc[\col], 1.0));
					};
				};
			};

			// 3. Carrying-Capacity Pill + Cytokinesis Budding & Collapse Pinch Cues
			if(~ergoState[\autonomyOn] ? false) {
				var nCap    = ~ergoAuto[\nCap] ? 8.25;
				var meanM   = ((nodes.sum(_.irrMass) / nNodes.asFloat) * 100).round.asInteger;
				var overCap = nNodes > (nCap + 0.5);
				var underC  = nNodes < (nCap - 0.6);
				var pillCol = case { overCap } { "#fb7185" } { underC } { "#34d399" } { true } { "#fbbf24" };
				var hudRect = Rect(10 * s, h - (24 * s), 222 * s, 16 * s);

				Pen.use {
					Pen.fillColor = Color(0.04, 0.06, 0.10, 0.86);
					Pen.addRoundedRect(hudRect, 4 * s, 4 * s);
					Pen.fill;
					Pen.strokeColor = hexCol.value(pillCol, 0.65);
					Pen.width = 1.0 * s;
					Pen.addRoundedRect(hudRect, 4 * s, 4 * s);
					Pen.stroke;
					Pen.stringCenteredIn(
						"AUTO · Bath N*≈" ++ nCap.round(0.1) ++ " · <M_irr> " ++ meanM ++ "%",
						hudRect,
						fontTag,
						hexCol.value(pillCol, 0.96)
					);
				};

				nNodes.do { |i|
					var nd = nodes[i];
					var au = nd[\auto];
					if(au.notNil) {
						var pt = pts[i];
						if(au[\fissionTau] > 0.12) {
							var fu = (au[\fissionTau] / 0.90).clip(0.0, 1.0);
							var fr = cellR * (0.72 + (0.18 * (now * 6.0).sin.abs));
							Pen.strokeColor = Color(0.20, 0.92, 0.68, fu * 0.82);
							Pen.width = 1.8 * s;
							Pen.addOval(Rect(pt.x - fr, pt.y - (fr * 0.78), fr * 2, fr * 1.56));
							Pen.stroke;
						};
						if(au[\collapseTau] > 0.20) {
							var cu = ((au[\collapseTau] - 0.20) / 0.85).clip(0.0, 1.0);
							var cr = (cellR * (0.60 - (cu * 0.30))).max(6.0 * s);
							Pen.use {
								Pen.lineDash = FloatArray[3.0 * s, 3.0 * s];
								Pen.strokeColor = Color(0.98, 0.28, 0.45, 0.35 + (cu * 0.60));
								Pen.width = 1.9 * s;
								Pen.addOval(Rect(pt.x - cr, pt.y - cr, cr * 2, cr * 2));
								Pen.stroke;
							};
						};
					};
				};
			};
		};
	};

	// ---------------------------------------------------------------------
	// 6. GUI BUTTON, KEY `[A]` BINDING & CLEAN HOT-DETACH / RELOAD HOOKS
	// ---------------------------------------------------------------------
	~ergoSetAutonomy = { |flag|
		var on   = flag.asBoolean;
		var nCap = carryingCapacity.value.round(0.1);
		~ergoState[\autonomyOn] = on;
		if(on.not) { ~ergoAuto[\quorumCharge] = nil };
		if(~ergoAutoBtn.notNil) {
			{
				if(~ergoWin.notNil and: { ~ergoWin.isClosed.not }) {
					~ergoAutoBtn.value = if(on) { 1 } { 0 };
				};
			}.defer;
		};
		if(~ergoLog.notNil) {
			~ergoLog.value(
				if(on) { "AUTOPOIETIC ECOLOGY -> LIVE (Bath N* ≈ " ++ nCap ++ ")" } { "AUTOPOIETIC ECOLOGY -> STANDBY" },
				if(on) { "#fde047" } { "#94a3b8" },
				if(on) {
					"Stiffness-covariant shear, cycle-averaged cytokinesis & finite-bath carrying capacity N* active."
				} {
					"Autonomous casting & metabolic upkeep paused; manual studio play active."
				}
			);
		};
	};

	~ergoToggleAutonomy = {
		~ergoSetAutonomy.value((~ergoState[\autonomyOn] ? false).not);
	};

	attachAutonomyGUI = {
		if(~ergoWin.notNil and: { ~ergoWin.isClosed.not }) {
			var s       = (~ergoUiScale ? 1.25).clip(0.85, 2.0);
			var fontSm  = Font("JetBrains Mono", (9.2 * s).round(0.5), true);
			var topBar  = ~ergoWin.view.children.detect({ |v| v.isKindOf(View) and: { v.children.any(_.isKindOf(StaticText)) } });
			var prevKey = ~ergoWin.view.keyDownAction;

			if(~ergoAutoBtn.notNil) { try { ~ergoAutoBtn.remove } {}; ~ergoAutoBtn = nil };

			if(topBar.notNil) {
				~ergoAutoBtn = Button(topBar)
				.canFocus_(false)
				.states_([
					["Auto: OFF",  hexCol.value("#cbd5e1"), hexCol.value("#1e293b")],
					["Auto: LIVE", hexCol.value("#090c12"), hexCol.value("#fbbf24")]
				])
				.font_(fontSm)
				.toolTip_("Toggle Closed-Ecology Autopoietic Agency [Key A] (INFLOW sets Carrying Capacity N*)")
				.value_(if(~ergoState[\autonomyOn] ? false) { 1 } { 0 })
				.action_({ |b| ~ergoSetAutonomy.value(b.value == 1) });

				if(topBar.layout.notNil) {
					topBar.layout.insert(~ergoAutoBtn, 2);
				};
			};

			if((~ergoAutoKeyWrapped ? false).not) {
				~ergoBaseKeyDownAction = prevKey;
				~ergoAutoKeyWrapped = true;
				~ergoWin.view.keyDownAction = { |v, char, mod, unicode, keycode, key|
					if((char == $a) or: { char == $A }) {
						~ergoToggleAutonomy.value;
					} {
						if(~ergoBaseKeyDownAction.notNil) {
							~ergoBaseKeyDownAction.value(v, char, mod, unicode, keycode, key);
						};
					};
				};
			};
		};
	};

	// Wrap 60 Hz Physics, Radar Renderer & Re-Open GUI Hook Idempotently
	~ergoBaseStepPhysics   = ~ergoBaseStepPhysics   ? ~ergoStepPhysics;
	~ergoBaseRadarDrawFunc = ~ergoBaseRadarDrawFunc ? ~ergoRadarDrawFunc;
	~ergoBaseOpenGUI       = ~ergoBaseOpenGUI       ? ~ergoOpenGUI;

	~ergoStepPhysics = { |dt|
		preStepAutonomy.value(dt);
		if(~ergoBaseStepPhysics.notNil) { ~ergoBaseStepPhysics.value(dt) };
		postStepAutonomy.value(dt);
	};

	~ergoRadarDrawFunc = { |uv|
		if(~ergoBaseRadarDrawFunc.notNil) { ~ergoBaseRadarDrawFunc.value(uv) };
		drawAutonomyOverlay.value(uv);
	};
	if(~ergoBindRadarDrawFunc.notNil) { { ~ergoBindRadarDrawFunc.value }.defer };

	~ergoOpenGUI = {
		if(~ergoBaseOpenGUI.notNil) { ~ergoBaseOpenGUI.value };
		{
			~ergoAutoKeyWrapped = false;
			~ergoBaseRadarDrawFunc = ~ergoRadarDrawFunc;
			attachAutonomyGUI.value;
		}.defer(0.08);
	};

	~ergoDetachAutonomy = {
		if(~ergoBaseStepPhysics.notNil)   { ~ergoStepPhysics   = ~ergoBaseStepPhysics };
		if(~ergoBaseRadarDrawFunc.notNil) { ~ergoRadarDrawFunc = ~ergoBaseRadarDrawFunc };
		if(~ergoBaseOpenGUI.notNil)       { ~ergoOpenGUI       = ~ergoBaseOpenGUI };
		if(~ergoBindRadarDrawFunc.notNil) { { ~ergoBindRadarDrawFunc.value }.defer };
		{
			if(~ergoAutoBtn.notNil) { try { ~ergoAutoBtn.remove } {}; ~ergoAutoBtn = nil };
			if(~ergoWin.notNil and: { ~ergoWin.isClosed.not } and: { ~ergoBaseKeyDownAction.notNil }) {
				~ergoWin.view.keyDownAction = ~ergoBaseKeyDownAction;
			};
			~ergoAutoKeyWrapped = false;
		}.defer;
	};

	~ergoLattice.nodes.do { |nd| ensureNodeMeta.value(nd) };
	{ attachAutonomyGUI.value }.defer;

	"[ERGO-AUTO] Recalibrated Autonomy Engine armed (N* = 2.2 + 11.2 * INFLOW). Evaluate live — zero reboot needed!".postln;
};
)