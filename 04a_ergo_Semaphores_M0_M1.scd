// =========================================================================
// 04a_ergo_Semaphores_M0_M1.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N SEMAPHORES: MODES 0 & 1 (00..63)
//
//   Slots 00..31 (Mode 0: HOT CUE)  : Horizon, Coherence & Core Perturbations
//   Slots 32..63 (Mode 1: PAD FX 1) : Variable-N Laplacians, Gauge & Valves
//
// BUNDLING CONTRACT:
//   - Defines shared registry (`~ergoSemSpecs128`, `~ergoRegSemSpec`,
//     `~ergoTriggerSemaphore`) and populates exact slots 00..63.
//   - Ends with an explicit `);` expression terminator at Slot 63 (`SYM-HER`)
//     so `04b_ergo_Semaphores_M2_M3.scd` (Slots 64..127) can either be loaded
//     separately or concatenated directly below this file without edits.
// =========================================================================

(
var isWard8 = { |nd| (nd.mods.amp > 0.0) or: { nd.mods.shell > 0.0 } };
var ndSafe  = { |idx|
	var ns = ~ergoLattice.nodes;
	ns[idx.clip(0, ns.size - 1)];
};

~ergoSemSpecs128   = ~ergoSemSpecs128   ? Array.newClear(128);
~ergoSemHandlers   = ~ergoSemHandlers   ? IdentityDictionary.new;
~ergoSemActiveFn   = ~ergoSemActiveFn   ? IdentityDictionary.new;
~ergoPadFlashUntil = ~ergoPadFlashUntil ? FloatArray.fill(128, { 0.0 });
~ergoActiveRelays  = ~ergoActiveRelays  ? IdentityDictionary.new;
~ergoGrimoireSpecs = ~ergoSemSpecs128;

~ergoRegSemSpec = { |idx, id, acro, name, elem, col, isGlobal, palBias, shear, tip, activeFn, runFn|
	~ergoSemSpecs128[idx] = (
		idx:      idx,
		id:       id,
		acro:     acro,
		name:     name,
		mode:     (idx / 32).floor.asInteger,
		elem:     elem,
		col:      col,
		isGlobal: isGlobal,
		palBias:  palBias,
		shear:    shear,
		tip:      tip
	);
	~ergoSemHandlers[id] = runFn;
	if(activeFn.notNil) { ~ergoSemActiveFn[id] = activeFn } { ~ergoSemActiveFn.removeAt(id) };
};

// Unified Variable-N 128-Operator Semaphore Dispatcher
~ergoTriggerSemaphore = { |opIdx|
	var idx  = opIdx.clip(0, 127).asInteger;
	var spec = ~ergoSemSpecs128[idx];
	if(spec.notNil and: { ~ergoLattice.notNil } and: { ~ergoLattice.nodes.notEmpty }) {
		var nodes  = ~ergoLattice.nodes;
		var nNodes = nodes.size;
		var fIdx   = (~ergoLattice.focusNode ? 0).clip(0, nNodes - 1);
		var fNode  = nodes[fIdx];
		var e2     = (~ergoState.fundMidi + 12).midicps * fNode.formRatio;
		var tSpec  = ~ergoCurrentTopoSpec.value;
		var ctx    = (
			fi:    fIdx,
			fn:    fNode,
			n:     nNodes,
			nodes: nodes,
			row:   fNode.row,
			e2:    e2,
			spec:  spec,
			topo:  tSpec
		);
		var detail = ~ergoSemHandlers[spec.id].value(ctx);
		var tag    = "[M" ++ spec.mode ++ " · " ++ spec.acro ++ "] " ++ spec.name;

		~ergoPadFlashUntil[idx] = Main.elapsedTime + 0.22;

		~ergoLattice.lastWave = (
			x:          fNode.x,
			y:          fNode.y,
			age:        0.0,
			color:      spec.col,
			isGlobal:   spec.isGlobal,
			palBias:    spec.palBias,
			shearBoost: spec.shear,
			semId:      spec.id,
			mode:       spec.mode
		);

		if(~ergoLog.notNil)           { ~ergoLog.value(tag, spec.col, detail ? spec.tip) };
		if(~ergoPlaySealSynth.notNil) { ~ergoPlaySealSynth.value(e2, idx, spec.elem, 1.30, fNode.pan, 0.26) };
		if(~ergoSyncPadLeds.notNil)   { ~ergoSyncPadLeds.value(false) };
	};
};

// =========================================================================
// 1. MODE 0 — HOT CUE (SLOTS 00..31): HORIZON, COHERENCE & PERTURBATIONS
// =========================================================================
~ergoRegSemSpec.value(0, \shlR, "SHL-R", "Reflective Shell", 0, "#f59e0b", false, 0.10, 0.028,
	"Partial reflective boundary (6.5 tau): blocks pull & reflects solitons (pierced by macro-modes).",
	{ |f| ndSafe.value(f).mods.shell > 0.0 },
	{ |c| c.fn.mods.shell = 6.5; "Encased " ++ c.fn.name ++ " in 6.5 tau Reflective Shell." });

~ergoRegSemSpec.value(1, \chiInv, "CHI-INV", "Local Parity Flip", 1, "#f97316", false, 0.36, 0.028,
	"Single-node Z2 spinor inversion (chi -> -chi), reversing spiral shear & chiral FM sideband.",
	{ |f| ndSafe.value(f).chi < 0 },
	{ |c|
		if(c.fn.mods.amp <= 0.0) { c.fn.chi = c.fn.chi.neg };
		c.fn.name ++ " parity set to " ++ (if(c.fn.chi > 0) { "+1 (CCW)" } { "-1 (CW)" }) ++ ".";
	});

~ergoRegSemSpec.value(2, \subPrj, "SUB-PRJ", "Subgraph Eigen-Proj", 2, "#a855f7", false, 0.28, 0.028,
	"Rank-1 frequency projection r_j <- r_focus across coupled subgraph (4.0 tau).",
	{ |f| (ndSafe.value(f).mods.projection > 0.0) and: { ~ergoLattice[\specMode] != \glbPrj } },
	{ |c|
		var targets = List.new;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.1 }) and: { nd.mods.amp <= 0.0 }) {
				nd.formRatio = c.fn.baseRatio; nd.mods.projection = 4.0; nd.mods[\specTag] = \subPrj;
				targets.add(j);
			};
		};
		~ergoSpawnVfx.value(\energyFlow, (fromNodes: [c.fi], toNodes: targets.asArray, inward: false, col: "#a855f7", maxAge: 0.75));
		"Projected eigenratio of " ++ c.fn.name ++ " onto subgraph (4.0 tau).";
	});

~ergoRegSemSpec.value(3, \locDmp, "LOC-DMP", "Asymptotic Damping", 3, "#84cc16", false, -0.10, 0.028,
	"Exponential coupling weight decay w_i -> 0.04 gravitational eclipse floor (6.0 tau).",
	{ |f| (ndSafe.value(f).mods.damping > 0.0) and: { ndSafe.value(f).mods.cloudKill <= 0.0 } },
	{ |c|
		if(isWard8.value(c.fn).not) { c.fn.mods.damping = 6.0 };
		"Attached 6.0 tau asymptotic weight decay to " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(4, \vitRst, "VIT-RST", "Homeostatic Restore", 4, "#10b981", true, -0.26, 0.028,
	"Purges active weight damping across all N autopoiets and restores +0.65 coupling weight.", nil,
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			nd.mods.damping = 0.0; nd.mods.cloudKill = 0.0;
			nd.weight = (nd.weight + 0.65).clip(0.35, 1.0);
		};
		~ergoSpawnVfx.value(\vitalityWave, (nodes: (0 .. (c.n - 1)), col: "#10b981", maxAge: 0.90));
		"Purged weight damping & restored vitality across all " ++ c.n ++ " autopoiets.";
	});

~ergoRegSemSpec.value(5, \wrmRwr, "WRM-RWR", "Stochastic Wormholes", 5, "#d946ef", true, 0.28, 0.090,
	"Global non-local adjacency rewiring (short-throat Einstein-Rosen bridges across active N).",
	{ ~ergoLattice[\graphTopo] == \wormhole },
	{ |c|
		~ergoApplyGraphMode.value(\wormhole, true);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \wormhole, col: "#d946ef", maxAge: 0.85));
		"Rewired " ++ c.n ++ "x" ++ c.n ++ " adjacency into non-local stochastic wormholes.";
	});

~ergoRegSemSpec.value(6, \qGate, "Q-GATE", "Threshold Q-Gate", 5, "#d97706", false, 0.18, 0.028,
	"Raises critical slip barrier E_crit -> 1.42 on focused node for 1.8 tau.",
	{ |f| ndSafe.value(f).mods.gate > 0.0 },
	{ |c|
		if(c.fn.mods.amp <= 0.0) { c.fn.mods.gate = 1.8 };
		"Raised critical phase-slip barrier to 1.42 on " ++ c.fn.name ++ " (1.8 tau).";
	});

~ergoRegSemSpec.value(7, \adClk, "AD-CLK", "Adiabatic Cloak", 6, "#38bdf8", false, -0.18, 0.028,
	"Weak-coupling phantom propagation on focused node (zero M_irr horizon trace, 3.0 tau).",
	{ |f| ndSafe.value(f).mods.cloak > 0.0 },
	{ |c| c.fn.mods.cloak = 3.0; c.fn.name ++ " entered 3.0 tau adiabatic phantom cloak." });

~ergoRegSemSpec.value(8, \rowSyn, "ROW-SYN", "Collinear Phase Sync", 9, "#fbbf24", true, 0.22, 0.090,
	"Shortest-arc 1:1 register row lock (2.2 tau) + coherent collinear solitons.",
	{ |f| ndSafe.value(f).mods.rowLock > 0.0 },
	{ |c|
		var tPhi   = c.fn.phase, tOut = c.fn.outerGeoPhase;
		var rowSet = (0 .. (c.n - 1)).select({ |j| c.nodes[j].row == c.row });
		if(rowSet.size <= 1) { rowSet = (0 .. (c.n - 1)) };
		rowSet.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) {
				nd.phaseLockDelta = nd.phaseLockDelta + (tPhi - nd.phase).wrap(-pi, pi);
				nd.outerLockDelta = nd.outerLockDelta + (tOut - nd.outerGeoPhase).wrap(-pi, pi);
				nd.mods.rowLock = 2.2; nd.thermalGlow = 1.05;
				if((j != c.fi) and: { ~ergoEmitSoliton.notNil }) {
					~ergoEmitSoliton.value(c.fi, j, 0.50, false, false, "#fbbf24", 1.15);
				};
			};
		};
		"Locked Register Row " ++ (c.row + 1) ++ " (" ++ rowSet.size ++ " nodes) into 2.2 tau phase sync.";
	});

~ergoRegSemSpec.value(9, \rowQnc, "ROW-QNC", "Register Quench", 3, "#ef4444", true, 0.38, 0.028,
	"Drains E_rot -> 0.02 across unshielded oscillators in focused row + E1 substrate thud.", nil,
	{ |c|
		var hit = List.new;
		c.n.do { |j|
			var nd = c.nodes[j];
			if((nd.row == c.row) and: { isWard8.value(nd).not }) {
				nd.energy = 0.02; nd.slipProg = 0.0; nd.inEnergyBuf = 0.0; nd.thermalGlow = 0.08;
				hit.add(j);
			};
		};
		if(~ergoTriggerSubQuake.notNil) { ~ergoTriggerSubQuake.value };
		~ergoSpawnVfx.value(\quenchImplode, (nodes: hit.asArray, col: "#ef4444", maxAge: 0.75));
		"Quenched rotational free energy across Row " ++ (c.row + 1) ++ " to vacuum.";
	});

~ergoRegSemSpec.value(10, \eSurge, "E-SURGE", "Uniform Energy Surge", 4, "#60a5fa", true, 0.16, 0.028,
	"Step injection +0.52 E_rot across all N active oscillators simultaneously.", nil,
	{ |c|
		c.n.do { |j| c.nodes[j].energy = (c.nodes[j].energy + 0.52).clip(0.0, 1.25) };
		~ergoSpawnVfx.value(\surgeStar, (nodes: (0 .. (c.n - 1)), col: "#60a5fa", maxAge: 0.80));
		"Injected +0.52 rotational free energy across all " ++ c.n ++ " oscillators.";
	});

~ergoRegSemSpec.value(11, \adAnnl, "AD-ANNL", "Global Cryo Anneal", 8, "#7dd3fc", true, -0.40, 0.028,
	"Pierces SHL-R: 3.0 tau global 82% shortest-arc pull & modal dispersion damping.",
	{ ~ergoLattice.adiabaticTimer > 0.0 },
	{ |c|
		var mPhi = ~ergoLattice.meanPhase.wrap(0.0, 2pi), mOut = (mPhi * 0.64).wrap(0.0, 2pi);
		~ergoLattice.adiabaticTimer = 3.0;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) {
				nd.phaseLockDelta = nd.phaseLockDelta + ((mPhi - nd.phase).wrap(-pi, pi) * 0.82);
				nd.outerLockDelta = nd.outerLockDelta + ((mOut - nd.outerGeoPhase).wrap(-pi, pi) * 0.82);
			};
		};
		"Global cryo anneal: 82% shortest-arc lock & 3.0 tau dispersion damping.";
	});

~ergoRegSemSpec.value(12, \visPin, "VIS-PIN", "Viscous Phase Pin", 5, "#94a3b8", false, -0.15, 0.028,
	"Clamps dphi/dt = 0 on subgraph (3.0 tau); arriving solitons chip -0.75 tau off pin.",
	{ |f| ndSafe.value(f).mods.pinned > 0.0 },
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.2 }) and: { isWard8.value(nd).not }) {
				nd.mods.pinned = 3.0;
			};
		};
		"Viscous phase pin clamped subgraph around " ++ c.fn.name ++ " (3.0 tau).";
	});

~ergoRegSemSpec.value(13, \shkImp, "SHK-IMP", "Shock Overdrive", 7, "#f43f5e", false, 0.38, 0.028,
	"1.2 tau +0.30 spin surge firing fast (1.45x c_s) shock solitons to coupled neighbors.",
	{ |f| (ndSafe.value(f).mods.impulse > 0.0) or: { ndSafe.value(f).mods.impulseRecv > 0.0 } },
	{ |c|
		c.fn.mods.impulse = 1.2; c.fn.thermalGlow = 1.18; c.fn.impulseHalo = 0.01;
		c.n.do { |j|
			if((~ergoLattice.edges[c.fi][j] > 0.15) and: { ~ergoEmitSoliton.notNil }) {
				~ergoEmitSoliton.value(c.fi, j, 0.42, false, true, "#f43f5e", 1.0);
			};
		};
		"Launched fast shock solitons from " ++ c.fn.name ++ " (+0.30 spin).";
	});

~ergoRegSemSpec.value(14, \metOvc, "MET-OVC", "Metric Overclock", 9, "#34d399", true, -0.22, 0.028,
	"Global 1.85x boost to acoustic speed c_s and metabolic integration rate (4.0 tau).",
	{ ~ergoLattice.overclockTimer > 0.0 },
	{
		~ergoLattice.overclockTimer = 4.0; ~ergoLattice[\dilationTimer] = 0.0;
		"Metric Overclock active (4.0 tau): 1.85x c_s & metabolic rate.";
	});

~ergoRegSemSpec.value(15, \modClr, "MOD-CLR", "Modifier Dispel", 0, "#cbd5e1", true, 0.00, 0.015,
	"Strips transient modifiers m(t) -> 0 while preserving active Deque N, graph A_ij & M_irr.", nil,
	{ |c|
		if(~ergoHellfireRoutine.notNil) { ~ergoHellfireRoutine.stop; ~ergoHellfireRoutine = nil };
		~ergoLattice.overclockTimer = 0.0; ~ergoLattice.adiabaticTimer = 0.0; ~ergoLattice.firewallTimer = 0.0;
		~ergoLattice[\globalRepelTimer] = 0.0; ~ergoLattice[\hebbianTimer] = 0.0; ~ergoLattice[\antiHebbTimer] = 0.0;
		~ergoLattice[\meridionalTimer] = 0.0; ~ergoLattice[\dilationTimer] = 0.0; ~ergoLattice[\newtonTimer] = 0.0;
		~ergoLattice[\quadratureTimer] = 0.0; ~ergoLattice[\pktSuspendTimer] = 0.0; ~ergoLattice[\cipherTimer] = 0.0;
		~ergoLattice[\specMode] = \none; ~ergoLattice[\specModeTimer] = 0.0;
		c.n.do { |j|
			var nd = c.nodes[j];
			nd.chi = 1; nd.formRatio = nd.baseRatio;
			nd.phaseLockDelta = 0.0; nd.outerLockDelta = 0.0; nd[\mergePartner] = nil;
			nd.mods.keys.do { |mk| nd.mods[mk] = if(mk == \specTag) { nil } { 0.0 } };
		};
		"Dispelled transient modifiers across all " ++ c.n ++ " autopoiets (kept Deque N, A_ij & M_irr).";
	});

// --- MODE 0 +SHIFT (SLOTS 16..31) ---
~ergoRegSemSpec.value(16, \neumH, "NEUM-H", "Neumann Horizon", 0, "#fde047", false, 0.14, 0.028,
	"Exact Neumann boundary isolation d_n Psi = 0 (8.0 tau): total immunity to pull & macro-modes.",
	{ |f| ndSafe.value(f).mods.amp > 0.0 },
	{ |c| c.fn.mods.amp = 8.0; c.fn.mods.shell = 0.0; c.fn.name ++ " sealed in 8.0 tau Neumann Horizon (d_n Psi = 0)." });

~ergoRegSemSpec.value(17, \rowChi, "ROW-CHI", "Row Parity Flip", 1, "#ea580c", true, 0.42, 0.085,
	"Register-row Z2 spinor inversion (chi -> -chi across all oscillators in focused row).",
	{ |f|
		var r  = ndSafe.value(f).row;
		var rs = ~ergoLattice.nodes.select({ |n| n.row == r });
		rs.notEmpty and: { rs.every({ |n| n.chi < 0 }) };
	},
	{ |c|
		c.n.do { |j| var nd = c.nodes[j]; if((nd.row == c.row) and: { nd.mods.amp <= 0.0 }) { nd.chi = nd.chi.neg } };
		"Inverted Z2 spinor chirality across Register Row " ++ (c.row + 1) ++ ".";
	});

~ergoRegSemSpec.value(18, \glbPrj, "GLB-PRJ", "Global Eigen-Collapse", 2, "#c084fc", true, 0.32, 0.045,
	"Global rank-1 eigenfrequency collapse onto focused ratio across all N nodes (8.0 tau).",
	{ ~ergoLattice[\specMode] == \glbPrj },
	{ |c|
		~ergoLattice[\specMode] = \glbPrj; ~ergoLattice[\specModeTimer] = 8.0;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) { nd.formRatio = c.fn.baseRatio; nd.mods.projection = 8.0; nd.mods[\specTag] = \glbPrj };
		};
		~ergoSpawnVfx.value(\energyFlow, (fromNodes: [c.fi], toNodes: (0 .. (c.n - 1)).reject(_ == c.fi), inward: false, col: "#c084fc", maxAge: 0.90));
		"Collapsed all " ++ c.n ++ " eigenfrequencies onto " ++ c.fn.name ++ " unison (8.0 tau).";
	});

~ergoRegSemSpec.value(19, \subDmp, "SUB-DMP", "Subgraph Eclipse", 3, "#4d7c0f", false, -0.18, 0.035,
	"Accelerated 1.65x weight decay across focused subgraph & row toward 0.04 eclipse floor.",
	{ |f| ndSafe.value(f).mods.cloudKill > 0.0 },
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { nd.row == c.row } or: { ~ergoLattice.edges[c.fi][j] > 0.12 }) and: { isWard8.value(nd).not }) {
				nd.mods.damping = 6.0; nd.mods.cloudKill = 6.0;
			};
		};
		"Subgraph Eclipse draining focused row & neighbors toward 0.04 floor.";
	});

~ergoRegSemSpec.value(20, \eclRev, "ECL-REV", "Eclipse Revival", 4, "#34d399", true, -0.30, 0.040,
	"Step-revives eclipsed/quenched nodes to w=1.0, E=0.50 & clears stases/breaches.", nil,
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			nd.mods.damping = 0.0; nd.mods.cloudKill = 0.0; nd.mods.pinned = 0.0;
			nd.mods.sleep = 0.0; nd.mods[\brittle] = 0.0; nd.mods.iceStorm = 0.0; nd.mods.armorBreak = 0.0;
			if(nd.weight < 0.90) { nd.weight = 1.0 };
			if(nd.energy < 0.45) { nd.energy = 0.50 };
		};
		if(~ergoPlaySealSynth.notNil) { ~ergoPlaySealSynth.value(c.e2 * 1.5, 20, 4, 1.8, -0.4, 0.19) };
		~ergoSpawnVfx.value(\vitalityWave, (nodes: (0 .. (c.n - 1)), col: "#34d399", maxAge: 1.10));
		"Revived all " ++ c.n ++ " oscillators to w=1.0, E=0.50.";
	});

~ergoRegSemSpec.value(21, \bijPrm, "BIJ-PRM", "Spectral Permutation", 5, "#e879f9", true, 0.24, 0.055,
	"Random bijection sigma in S_N permuting active eigenratios {r_i} for 5.0 tau at fixed A_ij.",
	{ ~ergoLattice[\cipherTimer] > 0.0 },
	{ |c|
		var permIdx  = (0 .. (c.n - 1)).scramble;
		var baseRats = c.nodes.collect({ |nd| nd.baseRatio });
		~ergoLattice[\cipherTimer] = 5.0;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) {
				nd.formRatio = baseRats[permIdx[j]]; nd.mods.projection = 5.0; nd.mods[\specTag] = \bijPrm;
			};
		};
		~ergoSpawnVfx.value(\cipherArcs, (permMap: permIdx, col: "#e879f9", maxAge: 0.95));
		"Applied S_" ++ c.n ++ " bijective permutation to active eigenratios (5.0 tau).";
	});

~ergoRegSemSpec.value(22, \qBrch, "Q-BRCH", "Containment Breach", 3, "#b45309", false, 0.30, 0.040,
	"Strips SHL-R on subgraph & drops critical barrier to E_crit = 0.52 (3.5 tau micro-shedding).",
	{ |f| ndSafe.value(f).mods.armorBreak > 0.0 },
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.12 }) and: { nd.mods.amp <= 0.0 }) {
				nd.mods.shell = 0.0; nd.mods.armorBreak = 3.5;
			};
		};
		"Containment Breach dropped slip barrier to 0.52 around " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(23, \modRev, "MOD-REV", "Phantom Collapse", 6, "#0284c7", true, -0.20, 0.025,
	"Collapses all adiabatic cloaks & ghost packets into strong coupling + stereo scan.", nil,
	{ |c|
		c.n.do { |j| c.nodes[j].mods.cloak = 0.0 };
		~ergoLattice.solitons.do { |sol| if(sol.phantom) { sol.phantom = false; sol.color = "#38bdf8" } };
		~ergoSpawnVfx.value(\sonarSweep, (col: "#38bdf8", maxAge: 0.95));
		"Collapsed all phantom cloaks & ghost packets into strong coupling.";
	});

~ergoRegSemSpec.value(24, \eqCut, "EQ-CUT", "Equatorial Seam Cut", 7, "#f97316", true, 0.34, 0.065,
	"4.0 tau equatorial/hub barrier decoupling partitions while superheating crossing solitons.",
	{ ~ergoLattice.firewallTimer > 0.0 },
	{
		~ergoLattice.firewallTimer = 4.0;
		"Equatorial Seam Cut active (4.0 tau): decoupled cross-seam Kuramoto pull.";
	});

~ergoRegSemSpec.value(25, \glbQnc, "GLB-QNC", "Global Vacuum Quench", 3, "#991b1b", true, 0.44, 0.095,
	"Pierces SHL-R: dumps E_rot -> 0.03 across all N nodes & commits +0.03 M_irr.", nil,
	{ |c|
		var hit = List.new;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) {
				nd.energy = 0.03; nd.slipProg = 0.0; nd.inEnergyBuf = 0.0;
				nd.irrMass = (nd.irrMass + 0.03).min(1.0);
				hit.add(j);
			};
		};
		if(~ergoTriggerSubQuake.notNil) { ~ergoTriggerSubQuake.value };
		~ergoSpawnVfx.value(\quenchImplode, (nodes: hit.asArray, col: "#dc2626", maxAge: 0.90));
		"Global Vacuum Quench drained E_rot across " ++ hit.size ++ " nodes & consolidated +0.03 M_irr.";
	});

~ergoRegSemSpec.value(26, \poisBmb, "POIS-BMB", "Poisson Bombardment", 7, "#dc2626", true, 0.48, 0.085,
	"Asynchronous N-impact superradiant thermal bombardment over 2.0s (pierces SHL-R).",
	{ ~ergoHellfireRoutine.notNil },
	{ |c|
		var nSnap = c.n;
		var ord   = (0 .. (nSnap - 1)).scramble;
		var dtW   = (2.0 / nSnap.max(2)).clip(0.11, 0.35);
		if(~ergoHellfireRoutine.notNil) { ~ergoHellfireRoutine.stop };
		~ergoHellfireRoutine = Routine({
			var baseE2 = (~ergoState.fundMidi + 12).midicps;
			ord.do { |ni, st|
				if(ni < ~ergoLattice.nodes.size) {
					var nd = ~ergoLattice.nodes[ni];
					if(nd.mods.amp <= 0.0) {
						nd.energy = (nd.energy + 0.58).clip(0.0, 1.30);
						nd.thermalGlow = 1.22; nd.impulseHalo = 0.01;
						if(~ergoPlaySealSynth.notNil) { ~ergoPlaySealSynth.value(baseE2 * nd.formRatio, 26 + st, 7, 1.2, nd.pan, 0.21) };
						~ergoSpawnVfx.value(\meteorImpact, (node: ni, col: "#dc2626", maxAge: 0.65));
					};
				};
				dtW.wait;
			};
			~ergoHellfireRoutine = nil;
		}).play(SystemClock);
		"Initiated " ++ nSnap ++ "-impact Poisson superradiant bombardment.";
	});

~ergoRegSemSpec.value(27, \subCryo, "SUB-CRYO", "Subgraph Cryo Lock", 8, "#06b6d4", false, -0.28, 0.030,
	"4.0 tau local cryo basin: cools subgraph spin by 0.52x & phase-locks to focal anchor.",
	{ |f| ndSafe.value(f).mods.iceStorm > 0.0 },
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.15 }) and: { isWard8.value(nd).not }) {
				nd.mods.iceStorm = 4.0; nd.iceTargetNode = c.fi;
			};
		};
		"Subgraph Cryo Lock anchored around " ++ c.fn.name ++ " (4.0 tau).";
	});

~ergoRegSemSpec.value(28, \capHib, "CAP-HIB", "Capacitive Hibernation", 5, "#6366f1", false, -0.22, 0.020,
	"4.0 tau deep stasis on focused node; amplifies first arriving wake-up soliton by 2x.",
	{ |f| ndSafe.value(f).mods.sleep > 0.0 },
	{ |c|
		if(c.fn.mods.amp <= 0.0) { c.fn.mods.sleep = 4.0 };
		c.fn.name ++ " entered 4.0 tau Capacitive Hibernation (2x wake-up gain).";
	});

~ergoRegSemSpec.value(29, \dispFan, "DISP-FAN", "Dispersive Broadcast", 9, "#818cf8", true, 0.20, 0.040,
	"Launches (N-1) slow-drifting (0.48x c_s) dispersive homing solitons to all other nodes.", nil,
	{ |c|
		if(~ergoEmitSoliton.notNil) {
			(0 .. (c.n - 1)).reject(_ == c.fi).do { |dst| ~ergoEmitSoliton.value(c.fi, dst, 0.34, false, false, "#818cf8", 0.48) };
		};
		"Broadcast " ++ (c.n - 1) ++ " dispersive homing solitons from " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(30, \pktCap, "PKT-CAP", "Packet Convergence", 5, "#2dd4bf", true, 0.15, 0.050,
	"Redirects all in-flight solitons across the hypergraph onto the focused sink.", nil,
	{ |c|
		var cnt = 0, srcs = List.new;
		~ergoLattice.solitons.do { |sol|
			if(sol.to != c.fi) {
				srcs.add(sol.from);
				sol.from = sol.to; sol.to = c.fi; sol.pos = sol.pos * 0.35; sol.color = "#2dd4bf";
				cnt = cnt + 1;
			};
		};
		if((cnt < 2) and: { ~ergoEmitSoliton.notNil }) {
			c.n.do { |j|
				var nd = c.nodes[j];
				if((j != c.fi) and: { ~ergoLattice.edges[j][c.fi] > 0.1 } and: { nd.energy > 0.28 }) {
					nd.energy = (nd.energy - 0.22).max(0.08);
					~ergoEmitSoliton.value(j, c.fi, 0.38, false, false, "#2dd4bf", 1.25);
					srcs.add(j);
					cnt = cnt + 1;
				};
			};
		};
		~ergoSpawnVfx.value(\pktCoalesce, (target: c.fi, sources: srcs.asArray, col: "#2dd4bf", maxAge: 0.75));
		"Converged " ++ cnt ++ " soliton packet(s) onto " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(31, \canPbk, "CAN-PBK", "Canonical Pullback", 4, "#f8fafc", true, 0.00, 0.000,
	"Full pullback to active N-node topology metric, flat gauge alpha=0, chi=+1 & M_irr=0.", nil,
	{ |c|
		if(~ergoHellfireRoutine.notNil) { ~ergoHellfireRoutine.stop; ~ergoHellfireRoutine = nil };
		~ergoLattice[\dyadTimer] = 0.0; ~ergoLattice[\dyadFocus] = nil;
		~ergoApplyTopologyAdjacency.value;
		~ergoLattice[\gaugeAlpha] = Array.fill(c.n, { FloatArray.fill(c.n, { 0.0 }) });
		~ergoLattice[\berryFluxActive] = false;
		~ergoLattice.overclockTimer = 0.0; ~ergoLattice.adiabaticTimer = 0.0; ~ergoLattice.firewallTimer = 0.0;
		~ergoLattice[\globalRepelTimer] = 0.0; ~ergoLattice[\hebbianTimer] = 0.0; ~ergoLattice[\antiHebbTimer] = 0.0;
		~ergoLattice[\meridionalTimer] = 0.0; ~ergoLattice[\dilationTimer] = 0.0; ~ergoLattice[\newtonTimer] = 0.0;
		~ergoLattice[\quadratureTimer] = 0.0; ~ergoLattice[\pktSuspendTimer] = 0.0; ~ergoLattice[\cipherTimer] = 0.0;
		~ergoLattice[\specMode] = \none; ~ergoLattice[\specModeTimer] = 0.0;
		~ergoLattice.solitons.clear;
		c.n.do { |j|
			var nd = c.nodes[j];
			var ps = ~ergoPitchSpecForStep.value(nd[\pitchStep] ? j);
			nd.spinTarget     = ps[\defSpin];
			nd.baseRatio      = ps[\ratio];
			nd.formRatio      = ps[\ratio];
			nd.chi            = 1;
			nd.weight         = 1.0;
			nd.irrMass        = 0.0;
			nd.irrMassSmooth  = 0.0;
			nd.inEnergyBuf    = 0.0;
			nd.inPhaseBuf     = 0.0;
			nd.phaseLockDelta = 0.0;
			nd.outerLockDelta = 0.0;
			nd[\mergePartner] = nil;
			nd.mods.keys.do { |mk| nd.mods[mk] = if(mk == \specTag) { nil } { 0.0 } };
		};
		if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \native, col: "#f8fafc", maxAge: 0.70));
		"Canonical Pullback complete for N = " ++ c.n ++ " (native metric, flat gauge, chi=+1 & M_irr=0).";
	});

// =========================================================================
// 2. MODE 1 — PAD FX 1 (SLOTS 32..63): VARIABLE-N LAPLACIANS, GAUGE & VALVES
// =========================================================================
~ergoRegSemSpec.value(32, \c8Ring, "C_N-RNG", "Circulant Ring (C_N)", 5, "#2dd4bf", true, 0.12, 0.055,
	"Rewires A_ij into the active topology's non-crossing N-cycle C_N.",
	{ ~ergoLattice[\graphTopo] == \c8Ring },
	{ |c|
		~ergoApplyGraphMode.value(\c8Ring, false);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \c8Ring, col: "#2dd4bf", maxAge: 0.85));
		"Wired symmetric non-crossing Circulant Ring (C_" ++ c.n ++ ") on active topology.";
	});

~ergoRegSemSpec.value(33, \dirCyc, "DIR-CYC", "Directed Chiral Ring", 1, "#f97316", true, 0.30, 0.070,
	"Non-reciprocal Hatano-Nelson directed N-cycle along the active topology's perimeter.",
	{ ~ergoLattice[\graphTopo] == \dirCyc },
	{ |c|
		~ergoLattice[\dirReversed] = false;
		~ergoApplyGraphMode.value(\dirCyc, false);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \dirCyc, col: "#f97316", maxAge: 0.85));
		"Wired non-reciprocal Hatano-Nelson Directed Ring (N = " ++ c.n ++ ").";
	});

~ergoRegSemSpec.value(34, \k44Bip, "BIP-K_AB", "Bipartite Graph", 2, "#a855f7", true, 0.22, 0.065,
	"Pure inter-partition coupling (Part A <-> Part B complete bipartite, zero intra-part links).",
	{ ~ergoLattice[\graphTopo] == \k44Bip },
	{
		~ergoApplyGraphMode.value(\k44Bip, false);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \k44Bip, col: "#a855f7", maxAge: 0.85));
		"Wired complete Bipartite Graph across active Upper/Lower partitions.";
	});

~ergoRegSemSpec.value(35, \chimK4, "CHIM-2K", "Modular Cliques (2K)", 5, "#ec4899", true, 0.26, 0.075,
	"Spatial Left & Right cliques + weak central bridge — spontaneous Chimera state generator.",
	{ ~ergoLattice[\graphTopo] == \chimK4 },
	{
		~ergoApplyGraphMode.value(\chimK4, false);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \chimK4, col: "#ec4899", maxAge: 0.85));
		"Formed spatial Left/Right modular Chimera cliques + weak bridge.";
	});

~ergoRegSemSpec.value(36, \berPlq, "BER-PLQ", "Plaquette Berry Flux", 2, "#eab308", true, 0.32, 0.060,
	"Injects Sakaguchi-Kuramoto gauge frustration alpha_ij = +-pi/2 around active cycle & dyads.",
	{ ~ergoLattice[\berryFluxActive] },
	{
		~ergoLattice[\gaugeAlpha] = ~ergoComputeBerryMatrix.value;
		~ergoLattice[\berryFluxActive] = true;
		~ergoSpawnVfx.value(\berryPlaquette, (active: true, col: "#eab308", maxAge: 1.00));
		"Injected topology-aware Abelian Berry gauge flux (alpha_ij = +-pi/2).";
	});

~ergoRegSemSpec.value(37, \locSpl, "LOC-SPL", "Local pi-Repulsion", 1, "#fb7185", false, 0.28, 0.035,
	"Flips coupling sign K < 0 on focused node's edges for 4.5 tau (antiferromagnetic splay).",
	{ |f| ndSafe.value(f).mods[\repel] > 0.0 },
	{ |c| c.fn.mods[\repel] = 4.5; "Inverted Kuramoto sign (K < 0) on " ++ c.fn.name ++ " (4.5 tau)." });

~ergoRegSemSpec.value(38, \hebPls, "HEB-PLS", "Hebbian Plasticity", 4, "#34d399", true, -0.18, 0.035,
	"4.5 tau associative plasticity: dA_ij/dt ~ +cos(phi_i - phi_j - alpha_ij) wires sync clusters.",
	{ ~ergoLattice[\hebbianTimer] > 0.0 },
	{
		~ergoLattice[\hebbianTimer] = 4.5; ~ergoLattice[\antiHebbTimer] = 0.0; ~ergoLattice.rewired = true;
		"Hebbian plasticity active (4.5 tau): strengthening phase-synchronous links.";
	});

~ergoRegSemSpec.value(39, \dydCol, "DYD-COL", "Intrinsic Dyad Lock", 4, "#38bdf8", false, -0.14, 0.030,
	"Binds focused oscillator strongly (A=0.95) to its intrinsic geometric dyad partner (5.0 tau).",
	{ |f|
		var dyd  = ~ergoCurrentTopoSpec.value[\dyadMap];
		var fClp = f.clip(0, dyd.size - 1);
		var mate = dyd[fClp];
		(~ergoLattice[\dyadTimer] > 0.0) and: { (~ergoLattice[\dyadFocus] == fClp) or: { ~ergoLattice[\dyadFocus] == mate } };
	},
	{ |c|
		var mate = c.topo[\dyadMap][c.fi];
		if(mate != c.fi) {
			~ergoLattice.edges[c.fi][mate] = 0.95; ~ergoLattice.edges[mate][c.fi] = 0.95;
		};
		~ergoLattice[\dyadFocus] = c.fi; ~ergoLattice[\dyadTimer] = 5.0;
		~ergoSpawnVfx.value(\energyFlow, (fromNodes: [c.fi], toNodes: [mate], inward: false, col: "#38bdf8", maxAge: 0.80));
		"Bound geometric dyad " ++ c.fn.name ++ " <-> " ++ c.nodes[mate].name ++ " (5.0 tau).";
	});

~ergoRegSemSpec.value(40, \balFlt, "BAL-FLT", "Ballistic Packet Shield", 0, "#10b981", false, -0.10, 0.025,
	"Reflects discrete solitons while keeping continuous Kuramoto pull open (5.5 tau).",
	{ |f| ndSafe.value(f).mods[\balShield] > 0.0 },
	{ |c| c.fn.mods[\balShield] = 5.5; c.fn.name ++ " armed 5.5 tau Ballistic Shield (bounces packets, passes field)." });

~ergoRegSemSpec.value(41, \farScr, "FAR-SCR", "Faraday Field Screen", 6, "#06b6d4", false, -0.16, 0.025,
	"Zeroes continuous Kuramoto field pull while accepting discrete solitons (5.5 tau).",
	{ |f| ndSafe.value(f).mods[\faraday] > 0.0 },
	{ |c| c.fn.mods[\faraday] = 5.5; c.fn.name ++ " armed 5.5 tau Faraday Screen (blocks pull, accepts solitons)." });

~ergoRegSemSpec.value(42, \gyrLoc, "GYR-LOC", "Local Gyro Inertia", 0, "#60a5fa", false, -0.08, 0.020,
	"4x rotational flywheel inertia on focused node (suppresses recoil & phase kicks, 5.5 tau).",
	{ |f| ndSafe.value(f).mods[\gyro] > 0.0 },
	{ |c| c.fn.mods[\gyro] = 5.5; "Increased rotational flywheel inertia 4x on " ++ c.fn.name ++ " (5.5 tau)." });

~ergoRegSemSpec.value(43, \chiSiv, "CHI-SIV", "Homochiral Sieve", 4, "#2dd4bf", true, -0.24, 0.035,
	"Symmetry-breaking filter: boosts chi=+1 nodes (+0.22 E, +w) while quenching chi=-1 defects.", nil,
	{ |c|
		var boosted = List.new;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.chi > 0) {
				nd.weight = (nd.weight + 0.25).min(1.0); nd.energy = (nd.energy + 0.22).min(1.15);
				boosted.add(j);
			} {
				if(nd.mods.amp <= 0.0) { nd.energy = 0.04; nd.weight = (nd.weight * 0.55).max(0.08) };
			};
		};
		~ergoSpawnVfx.value(\vitalityWave, (nodes: boosted.asArray, col: "#2dd4bf", maxAge: 0.85));
		"Applied Homochiral Sieve: amplified chi=+1 domain & quenched chi=-1 defects.";
	});

~ergoRegSemSpec.value(44, \snkDio, "SNK-DIO", "Causal Sink Diode", 5, "#818cf8", false, -0.12, 0.025,
	"One-way causal observer on focus (absorbs pull & packets, emits zero outgoing pull, 4.5 tau).",
	{ |f| ndSafe.value(f).mods[\sinkDiode] > 0.0 },
	{ |c| c.fn.mods[\sinkDiode] = 4.5; c.fn.mods[\srcBeacon] = 0.0; c.fn.name ++ " configured as Causal Sink Diode (4.5 tau)." });

~ergoRegSemSpec.value(45, \metDil, "MET-DIL", "Relativistic Dilation", 8, "#6366f1", true, -0.26, 0.045,
	"Slows wave propagation speed c_s by 0.42x (4.0 tau), deepening causal retardation cones.",
	{ ~ergoLattice[\dilationTimer] > 0.0 },
	{
		~ergoLattice[\dilationTimer] = 4.0; ~ergoLattice[\newtonTimer] = 0.0; ~ergoLattice.overclockTimer = 0.0;
		"Relativistic Dilation (4.0 tau): c_s * 0.42 deep retardation horizon.";
	});

~ergoRegSemSpec.value(46, \brtPin, "BRT-PIN", "Brittle Phase Pin", 8, "#bae6fd", false, -0.20, 0.020,
	"Clamps dphi/dt = 0 on focus (4.5 tau), shattering into crystal shards on first hit.",
	{ |f| ndSafe.value(f).mods[\brittle] > 0.0 },
	{ |c|
		if(c.fn.mods.amp <= 0.0) { c.fn.mods[\brittle] = 4.5 };
		"Froze " ++ c.fn.name ++ " in 4.5 tau Brittle Glass Pin (shatters on first hit).";
	});

~ergoRegSemSpec.value(47, \lapNrm, "LAP-NRM", "Sinkhorn Degree Norm", 4, "#94a3b8", true, -0.10, 0.020,
	"Normalizes outgoing row conductance sums across A_ij so all N nodes share balanced degree.", nil,
	{
		var nEdg = ~ergoLattice.edges.size;
		nEdg.do { |i|
			var rowSum = ~ergoLattice.edges[i].sum;
			if(rowSum > 0.05) { nEdg.do { |j| ~ergoLattice.edges[i][j] = (~ergoLattice.edges[i][j] / rowSum) * 1.65 } };
		};
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \lapNrm, col: "#94a3b8", maxAge: 0.65));
		"Normalized outgoing Laplacian degree conductances across all " ++ nEdg ++ " nodes.";
	});

// --- MODE 1 +SHIFT (SLOTS 48..63) ---
~ergoRegSemSpec.value(48, \k17Star, "STAR-HUB", "Focal Star Hub", 0, "#fbbf24", true, 0.20, 0.065,
	"Rewires A_ij into a pure star graph K_{1,N-1} routing all peripherals through focused hub.",
	{ ~ergoLattice[\graphTopo] == \k17Star },
	{ |c|
		~ergoLattice[\starHub] = c.fi;
		~ergoApplyGraphMode.value(\k17Star, false);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \k17Star, col: "#fbbf24", maxAge: 0.85));
		"Wired Star Hub K_{1," ++ (c.n - 1) ++ "} centered on " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(49, \adjTrn, "ADJ-TRN", "Adjoint Transpose (A^T)", 1, "#fb923c", true, 0.24, 0.045,
	"Transposes directed adjacency matrix A <- A^T & conjugates gauge phases alpha <- -alpha^T.", nil,
	{
		var nEdg = ~ergoLattice.edges.size;
		var oldE = ~ergoLattice.edges.collect(_.copy), oldG = ~ergoLattice[\gaugeAlpha].collect(_.copy);
		~ergoLattice[\dirReversed] = (~ergoLattice[\dirReversed] ? false).not;
		nEdg.do { |i|
			nEdg.do { |j|
				~ergoLattice.edges[i][j] = oldE[j][i];
				if((j < oldG.size) and: { i < oldG[j].size }) {
					~ergoLattice[\gaugeAlpha][i][j] = oldG[j][i].neg;
				};
			};
		};
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \adjTrn, col: "#fb923c", maxAge: 0.75));
		"Transposed directed adjacency A -> A^T and reversed chiral edge currents.";
	});

~ergoRegSemSpec.value(50, \antXbr, "ANT-XBR", "Antipodal Crossbar", 2, "#c084fc", true, 0.26, 0.060,
	"Pairs each node exclusively with its intrinsic geometric antipode on the active topology.",
	{ ~ergoLattice[\graphTopo] == \antXbr },
	{
		~ergoApplyGraphMode.value(\antXbr, false);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \antXbr, col: "#c084fc", maxAge: 0.85));
		"Wired intrinsic antipodal crossbar bridges across active topology.";
	});

~ergoRegSemSpec.value(51, \k8Mean, "K_N-MEAN", "Complete Mean-Field", 4, "#38bdf8", true, -0.18, 0.040,
	"Uniform all-to-all Kuramoto mean-field coupling graph K_N (scaled by 1/(N-1)).",
	{ ~ergoLattice[\graphTopo] == \k8Mean },
	{ |c|
		~ergoApplyGraphMode.value(\k8Mean, false);
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \k8Mean, col: "#38bdf8", maxAge: 0.85));
		"Engaged uniform all-to-all K_" ++ c.n ++ " mean-field coupling.";
	});

~ergoRegSemSpec.value(52, \gauFlt, "GAU-FLT", "Flat Gauge (alpha -> 0)", 4, "#fde047", true, -0.16, 0.020,
	"Purges all Abelian Berry phase frustration back to zero-curl flat connection (alpha_ij = 0).", nil,
	{ |c|
		~ergoLattice[\gaugeAlpha] = Array.fill(c.n, { FloatArray.fill(c.n, { 0.0 }) });
		~ergoLattice[\berryFluxActive] = false;
		~ergoSpawnVfx.value(\berryPlaquette, (active: false, col: "#fde047", maxAge: 0.70));
		"Cleared plaquette Berry curl to flat gauge connection (alpha_ij = 0).";
	});

~ergoRegSemSpec.value(53, \glbSpl, "GLB-SPL", "Global pi-Frustration", 1, "#f43f5e", true, 0.40, 0.080,
	"Flips global Kuramoto coupling negative (K < 0) for 4.0 tau, driving antiferromagnetic splay.",
	{ ~ergoLattice[\globalRepelTimer] > 0.0 },
	{
		~ergoLattice[\globalRepelTimer] = 4.0;
		"Global antiferromagnetic Kuramoto repulsion (K < 0) active for 4.0 tau.";
	});

~ergoRegSemSpec.value(54, \ahebHm, "AHEB-HM", "Anti-Hebbian Homeostasis", 3, "#a3e635", true, 0.14, 0.045,
	"4.5 tau homeostatic plasticity: prunes over-locked cliques & wires phase-diverse pairs.",
	{ ~ergoLattice[\antiHebbTimer] > 0.0 },
	{
		~ergoLattice[\antiHebbTimer] = 4.5; ~ergoLattice[\hebbianTimer] = 0.0; ~ergoLattice.rewired = true;
		"Anti-Hebbian homeostasis active (4.5 tau): diversifying over-locked links.";
	});

~ergoRegSemSpec.value(55, \merCut, "MER-CUT", "Meridional Seam Cut", 7, "#0ea5e9", true, -0.22, 0.065,
	"4.0 tau vertical barrier decoupling spatial Left | Right hemispheres & phase-shifting cross-packets.",
	{ ~ergoLattice[\meridionalTimer] > 0.0 },
	{
		~ergoLattice[\meridionalTimer] = 4.0;
		"Meridional Seam Cut active (4.0 tau): split spatial Left <-> Right hemispheres.";
	});

~ergoRegSemSpec.value(56, \conjRfl, "CONJ-RFL", "Phase-Conjugate Mirror", 2, "#d946ef", false, 0.24, 0.035,
	"Andreev-like horizon mirror on focus (5.5 tau): reflects solitons with -phi & inverted -chi.",
	{ |f| ndSafe.value(f).mods[\conjMir] > 0.0 },
	{ |c| c.fn.mods[\conjMir] = 5.5; c.fn.name ++ " armed 5.5 tau Phase-Conjugate Mirror (-phi, -chi reflection)." });

~ergoRegSemSpec.value(57, \impMat, "IMP-MAT", "Impedance Match", 4, "#2dd4bf", false, -0.15, 0.025,
	"Zero-reflection perfectly matched horizon on focus (5.0 tau, 125% resonant packet transfer).",
	{ |f| ndSafe.value(f).mods[\impMatch] > 0.0 },
	{ |c|
		c.fn.mods.shell = 0.0; c.fn.mods[\balShield] = 0.0; c.fn.mods[\conjMir] = 0.0;
		c.fn.mods[\impMatch] = 5.0;
		"Impedance-matched " ++ c.fn.name ++ " for 100% reflectionless absorption.";
	});

~ergoRegSemSpec.value(58, \gyrRow, "GYR-ROW", "Row Gyro Inertia", 0, "#3b82f6", true, -0.12, 0.030,
	"Applies 4x flywheel inertia across all oscillators in focused register row (5.5 tau).",
	{ |f|
		var r  = ndSafe.value(f).row;
		var rs = ~ergoLattice.nodes.select({ |n| n.row == r });
		rs.notEmpty and: { rs.every({ |n| n.mods[\gyro] > 0.0 }) };
	},
	{ |c|
		c.n.do { |j| if(c.nodes[j].row == c.row) { c.nodes[j].mods[\gyro] = 5.5 } };
		"Applied 4x Gyro Inertia across Register Row " ++ (c.row + 1) ++ " (5.5 tau).";
	});

~ergoRegSemSpec.value(59, \neelChi, "NEEL-CHI", "Neel Checkerboard chi", 1, "#f97316", true, 0.38, 0.080,
	"Imprints topology-aware alternating Neel spinor parity across all N nodes.",
	{
		var par  = ~ergoCurrentTopoSpec.value[\paritySign];
		var nNow = ~ergoLattice.nodes.size.min(par.size);
		(nNow > 0) and: { (0 .. (nNow - 1)).every({ |j| ~ergoLattice.nodes[j].chi == par[j] }) };
	},
	{ |c|
		var par = c.topo[\paritySign];
		c.n.do { |j| var nd = c.nodes[j]; if(nd.mods.amp <= 0.0) { nd.chi = par[j] } };
		"Imprinted topology-aware alternating Neel chiral checkerboard.";
	});

~ergoRegSemSpec.value(60, \srcBcn, "SRC-BCN", "Master Clock Beacon", 9, "#fde047", false, 0.20, 0.035,
	"Unperturbable pacemaker on focus (in=0, out=1.65x Kuramoto drive, 4.5 tau).",
	{ |f| ndSafe.value(f).mods[\srcBeacon] > 0.0 },
	{ |c| c.fn.mods[\srcBeacon] = 4.5; c.fn.mods[\sinkDiode] = 0.0; c.fn.name ++ " promoted to Master Clock Beacon (4.5 tau)." });

~ergoRegSemSpec.value(61, \newLim, "NEW-LIM", "Quasi-Static Limit", 9, "#a7f3d0", true, -0.28, 0.040,
	"Boosts wave propagation speed c_s by 3.2x (3.5 tau) toward instantaneous Newtonian limit.",
	{ ~ergoLattice[\newtonTimer] > 0.0 },
	{
		~ergoLattice[\newtonTimer] = 3.5; ~ergoLattice[\dilationTimer] = 0.0;
		"Quasi-Static Limit active (3.5 tau): c_s * 3.2 near-instantaneous transit.";
	});

~ergoRegSemSpec.value(62, \brtSub, "BRT-SUB", "Brittle Subgraph Glass", 8, "#7dd3fc", false, -0.24, 0.030,
	"Freezes focused subgraph into fragile glass stasis (4.5 tau), shattered by first hit.",
	{ |f|
		var nNow = ~ergoLattice.nodes.size;
		var fClp = f.clip(0, nNow - 1);
		var sub  = (0 .. (nNow - 1)).select({ |j|
			(j == fClp) or: { (fClp < ~ergoLattice.edges.size) and: { j < ~ergoLattice.edges[fClp].size } and: { ~ergoLattice.edges[fClp][j] > 0.15 } }
		});
		sub.notEmpty and: { sub.every({ |j| ~ergoLattice.nodes[j].mods[\brittle] > 0.0 }) };
	},
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.15 }) and: { nd.mods.amp <= 0.0 }) {
				nd.mods[\brittle] = 4.5;
			};
		};
		"Froze subgraph around " ++ c.fn.name ++ " into Brittle Glass.";
	});

~ergoRegSemSpec.value(63, \symHer, "SYM-HER", "Hermitian Symmetrize", 4, "#cbd5e1", true, -0.08, 0.020,
	"Symmetrizes directed couplings A <- 0.5*(A + A^T) and enforces skew-Hermitian gauge.", nil,
	{
		var nEdg = ~ergoLattice.edges.size;
		var oldE = ~ergoLattice.edges.collect(_.copy), oldG = ~ergoLattice[\gaugeAlpha].collect(_.copy);
		~ergoLattice[\dirReversed] = false;
		nEdg.do { |i|
			nEdg.do { |j|
				~ergoLattice.edges[i][j] = (oldE[i][j] + oldE[j][i]) * 0.5;
				if((j < oldG.size) and: { i < oldG[j].size }) {
					~ergoLattice[\gaugeAlpha][i][j] = (oldG[i][j] - oldG[j][i]) * 0.5;
				};
			};
		};
		~ergoSpawnVfx.value(\graphMorph, (topoSym: \symHer, col: "#cbd5e1", maxAge: 0.65));
		"Restored symmetric undirected conductance A = A^T.";
	});
)
// === END OF 04a (SLOT 63) — 04b BEGINS AT SLOT 64 ===