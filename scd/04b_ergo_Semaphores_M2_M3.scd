// =========================================================================
// 04b_ergo_Semaphores_M2_M3.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N SEMAPHORES: MODES 2 & 3 (64..127)
//
//   Slots 64..95  (Mode 2: BEAT JUMP) : C_N Bloch Modes, Symmetries & Ratios
//   Slots 96..127 (Mode 3: SAMPLER)   : Solitons, M_irr, Cobordisms & Regs
//
// SEAMLESS BUNDLING NOTE:
//   Wrapped as `{ ... }.value;` so it runs both as a standalone module via
//   `00_ergo_Main.scd` AND if pasted inside `04a` right above `04a`'s
//   closing `);` (avoiding sclang's multi-block `unexpected VAR` limitation).
// =========================================================================

// === START OF 04b (SLOTS 64..127) ===
{
var ndSafe = { |idx|
var ns = ~ergoLattice.nodes;
ns[idx.clip(0, ns.size - 1)];
};
var fareyMantissas = [
1.0, 16.0 / 15.0, 9.0 / 8.0, 6.0 / 5.0, 5.0 / 4.0, 4.0 / 3.0,
7.0 / 5.0, 10.0 / 7.0, 1.5, 8.0 / 5.0, 5.0 / 3.0, 7.0 / 4.0, 15.0 / 8.0, 2.0
];
var imprintBloch, snapshotState, restoreState;

imprintBloch = { |mWind, colHex = "#2dd4bf"|
	var nodes   = ~ergoLattice.nodes;
	var nNodes  = nodes.size;
	var cyc     = ~ergoCurrentTopoSpec.value[\cycleOrder];
	var nCyc    = cyc.size.max(1);
	var basePhi = nodes[cyc[0].clip(0, nNodes - 1)].phase;

	nCyc.do { |k|
		var ni = cyc[k];
		if(ni < nNodes) {
			var nd = nodes[ni];
			if(nd.mods.amp <= 0.0) {
				var tgt = (basePhi + ((2pi * mWind * k) / nCyc.asFloat)).wrap(0.0, 2pi);
				nd.phaseLockDelta = nd.phaseLockDelta + (tgt - nd.phase).wrap(-pi, pi);
				nd.outerLockDelta = nd.outerLockDelta + (((tgt * 0.64).wrap(0.0, 2pi)) - nd.outerGeoPhase).wrap(-pi, pi);
			};
		};
	};
	~ergoSpawnVfx.value(\blochWheel, (mWind: mWind, col: colHex, maxAge: 1.35));
};

// Variable-N Holographic Boundary Snapshot (Captures Exact Deque Size N)
snapshotState = {
	var nodes = ~ergoLattice.nodes;
	var n     = nodes.size;
	(
		nNodes:      n,
		pitchSteps:  Array.fill(n, { |i| nodes[i][\pitchStep] ? i }),
		phases:      Array.fill(n, { |i| nodes[i].phase }),
		outerPh:     Array.fill(n, { |i| nodes[i].outerGeoPhase }),
		xs:          Array.fill(n, { |i| nodes[i].x }),
		ys:          Array.fill(n, { |i| nodes[i].y }),
		pans:        Array.fill(n, { |i| nodes[i].pan }),
		spins:       Array.fill(n, { |i| nodes[i].spinTarget }),
		chis:        Array.fill(n, { |i| nodes[i].chi }),
		baseRatios:  Array.fill(n, { |i| nodes[i].baseRatio }),
		ratios:      Array.fill(n, { |i| nodes[i].formRatio }),
		energies:    Array.fill(n, { |i| nodes[i].energy }),
		weights:     Array.fill(n, { |i| nodes[i].weight }),
		irrMasses:   Array.fill(n, { |i| nodes[i].irrMass }),
		edges:       ~ergoLattice.edges.collect(_.copy),
		gaugeAlpha:  ~ergoLattice[\gaugeAlpha].collect(_.copy),
		berry:       ~ergoLattice[\berryFluxActive],
		graphTopo:   ~ergoLattice[\graphTopo],
		dirReversed: ~ergoLattice[\dirReversed],
		starHub:     ~ergoLattice[\starHub],
		rewired:     ~ergoLattice.rewired
	);
};

restoreState = { |snap, slotSym, colHex|
	if(snap.notNil) {
		var nodes  = ~ergoLattice.nodes;
		var nSnap  = (snap[\nNodes] ? snap[\phases].size).clip(~ergoMinNodes ? 2, ~ergoMaxNodes ? 16);
		var prevXY = Array.fill(nSnap, { |i|
			if(i < nodes.size) { [nodes[i].x, nodes[i].y] } { [0.0, 0.0] };
		});
		var tSpec;

		if(~ergoTopoMorphRoutine.notNil) { ~ergoTopoMorphRoutine.stop; ~ergoTopoMorphRoutine = nil };

		// Reconcile Deque cardinality N (evaporate excess or nucleate missing nodes)
		while { nodes.size > nSnap } {
			var rem = nodes.pop;
			if(~ergoReleaseNodeSynth.notNil) { ~ergoReleaseNodeSynth.value(rem) };
		};
		while { nodes.size < nSnap } {
			var k     = nodes.size;
			var pStep = if(snap[\pitchSteps].notNil) { snap[\pitchSteps][k] } { k };
			var newNd = ~ergoMakeNode.value(k, pStep, snap[\xs][k], snap[\ys][k], nil);
			nodes.add(newNd);
			if(~ergoSpawnNodeSynth.notNil) { ~ergoSpawnNodeSynth.value(newNd) };
		};

		// Prune any solitons referencing indices beyond restored N
		(~ergoLattice.solitons.size - 1).forBy(0, -1, { |si|
			var sol = ~ergoLattice.solitons[si];
			if((sol.from >= nSnap) or: { sol.to >= nSnap }) { ~ergoLattice.solitons.removeAt(si) };
		});

		if(~ergoRefreshTopologiesForN.notNil) { ~ergoRefreshTopologiesForN.value(nSnap) };
		tSpec = ~ergoCurrentTopoSpec.value;
		~ergoState[\radarZoomScale] = tSpec[\zoomScale];
		~ergoState[\radarIsoMix]    = tSpec[\isoMix];
		~ergoLattice.nativeEdges    = tSpec[\edges].collect(_.copy);

		nSnap.do { |i|
			var nd = nodes[i];
			nd[\pitchStep]     = if(snap[\pitchSteps].notNil) { snap[\pitchSteps][i] } { i };
			nd.baseRatio       = if(snap[\baseRatios].notNil) { snap[\baseRatios][i] } { nd.baseRatio };
			nd.formRatio       = snap[\ratios][i];
			nd.mods.projection = if((nd.formRatio - nd.baseRatio).abs > 0.001) { 6.0 } { 0.0 };
			nd.x               = snap[\xs][i];
			nd.y               = snap[\ys][i];
			nd.pan             = if(snap[\pans].notNil) { snap[\pans][i] } { (nd.x * 1.25).clip(-0.84, 0.84) };
			nd.spinTarget      = snap[\spins][i];
			nd.chi             = snap[\chis][i];
			nd.energy          = snap[\energies][i];
			nd.weight          = snap[\weights][i];
			nd.irrMass         = snap[\irrMasses][i];
			nd.phaseLockDelta  = (snap[\phases][i] - nd.phase).wrap(-pi, pi);
			nd.outerLockDelta  = (snap[\outerPh][i] - nd.outerGeoPhase).wrap(-pi, pi);
			nd[\mergePartner]  = nil;
			nd.mods[\merger]   = 0.0;
		};

		if(~ergoRelabelNodes.notNil)      { ~ergoRelabelNodes.value };
		if(~ergoSyncAllNodeSynths.notNil) { ~ergoSyncAllNodeSynths.value };

		~ergoLattice.focusNode          = (~ergoLattice.focusNode ? 0).clip(0, nSnap - 1);
		~ergoState.focusSelect          = ~ergoLattice.focusNode;
		~ergoLattice.edges              = snap[\edges].collect(_.copy);
		~ergoLattice[\gaugeAlpha]       = snap[\gaugeAlpha].collect(_.copy);
		~ergoLattice[\berryFluxActive]  = snap[\berry];
		~ergoLattice[\graphTopo]        = snap[\graphTopo];
		~ergoLattice[\dirReversed]      = snap[\dirReversed] ? false;
		~ergoLattice[\starHub]          = (snap[\starHub] ? 0).clip(0, nSnap - 1);
		~ergoLattice[\dyadFocus]        = nil;
		~ergoLattice[\dyadTimer]        = 0.0;
		~ergoLattice.rewired            = snap[\rewired];

		if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
		if(~ergoSyncDequeGUI.notNil)   { { ~ergoSyncDequeGUI.value }.defer };
		if(~ergoSyncPadLeds.notNil)    { ~ergoSyncPadLeds.value(true) };

		~ergoSpawnVfx.value(\hologramTunnel, (
			slot:    slotSym,
			isWrite: false,
			ghostXY: snap[\xs].collect({ |x, i| [x, snap[\ys][i]] }),
			prevXY:  prevXY,
			col:     colHex,
			maxAge:  0.95
		));
	};
};

// =====================================================================
// 1. MODE 2 — BEAT JUMP (SLOTS 64..95): BLOCH MODES, PHASE & SPECTRAL
// =====================================================================
~ergoRegSemSpec.value(64, \blcP1, "BLC+1", "Bloch Wave m=+1", 6, "#2dd4bf", true, -0.14, 0.045,
	"Imprints forward Bloch phase wheel phi_k = 2pi*k/N around active topology cycle (m = +1).", nil,
	{ |c| imprintBloch.value(1, "#2dd4bf"); "Imprinted forward C_" ++ c.n ++ " Bloch phase wheel (m = +1)." });

~ergoRegSemSpec.value(65, \blcM1, "BLC-1", "Bloch Wave m=-1", 6, "#38bdf8", true, -0.14, 0.045,
	"Imprints reverse Bloch phase wheel phi_k = -2pi*k/N around active topology cycle (m = -1).", nil,
	{ |c| imprintBloch.value(-1, "#38bdf8"); "Imprinted reverse C_" ++ c.n ++ " Bloch phase wheel (m = -1)." });

~ergoRegSemSpec.value(66, \quadP2, "QUAD+2", "Quadrupole m=+2", 2, "#a855f7", true, 0.18, 0.055,
	"Imprints double-winding quadrupole phase wheel (m = +2) around active N-cycle.", nil,
	{ |c| imprintBloch.value(2, "#a855f7"); "Imprinted double-winding quadrupole wheel (m = +2, N = " ++ c.n ++ ")." });

~ergoRegSemSpec.value(67, \neelPi, "NEEL-PI", "Neel pi-Checkerboard", 1, "#f97316", true, 0.30, 0.075,
	"Imprints topology-aware 180-deg alternating Neel phase crystal across active N nodes.", nil,
	{ |c|
		var p0  = c.fn.phase;
		var par = c.topo[\paritySign];
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) {
				var tgt = (p0 + (if(par[j] < 0) { pi } { 0.0 })).wrap(0.0, 2pi);
				nd.phaseLockDelta = nd.phaseLockDelta + (tgt - nd.phase).wrap(-pi, pi);
			};
		};
		~ergoSpawnVfx.value(\blochWheel, (mWind: (c.n / 2).floor.asInteger, col: "#f97316", maxAge: 1.15));
		"Imprinted topology-aware 180-deg Neel pi-checkerboard (N = " ++ c.n ++ ").";
	});

~ergoRegSemSpec.value(68, \losch, "LOSCH", "Loschmidt Echo", 5, "#e879f9", true, 0.22, 0.065,
	"Full time-reversal involution: conjugates phases phi -> -phi & reverses all solitons v -> -v.", nil,
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) {
				nd.phase         = (2pi - nd.phase).wrap(0.0, 2pi);
				nd.outerGeoPhase = (2pi - nd.outerGeoPhase).wrap(0.0, 2pi);
			};
		};
		~ergoLattice.solitons.do { |sol|
			var t = sol.from;
			sol.from = sol.to; sol.to = t; sol.pos = (1.0 - sol.pos).clip(0.0, 0.99); sol.color = "#e879f9";
		};
		~ergoSpawnVfx.value(\loschmidtEcho, (fullEcho: true, col: "#e879f9", maxAge: 1.00));
		"Executed Loschmidt Echo across " ++ c.n ++ " horizons & time-reversed solitons.";
	});

~ergoRegSemSpec.value(69, \entDep, "ENT-DEP", "Thermal Dephase", 7, "#fb7185", true, 0.28, 0.070,
	"Injects pure uniform phase entropy phi ~ U[0, 2pi) (R -> 0) at invariant free energy E_rot.", nil,
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) {
				var rnd = rrand(0.0, 2pi);
				nd.phaseLockDelta = (rnd - nd.phase).wrap(-pi, pi);
				nd.outerLockDelta = (((rnd * 0.64).wrap(0.0, 2pi)) - nd.outerGeoPhase).wrap(-pi, pi);
			};
		};
		~ergoSpawnVfx.value(\entropyScatter, (nodes: (0 .. (c.n - 1)), col: "#fb7185", maxAge: 0.80));
		"Injected uniform phase entropy (R -> 0) across all " ++ c.n ++ " oscillators.";
	});

~ergoRegSemSpec.value(70, \defPi, "DEF-PI", "Point pi-Defect", 9, "#facc15", false, 0.16, 0.030,
	"Injects a quantized +pi topological phase slip onto the focused oscillator.", nil,
	{ |c|
		if(c.fn.mods.amp <= 0.0) {
			c.fn.phaseLockDelta = c.fn.phaseLockDelta + pi;
			c.fn.outerLockDelta = c.fn.outerLockDelta + (pi * 0.64);
		};
		~ergoSpawnVfx.value(\entropyScatter, (nodes: [c.fi], col: "#facc15", maxAge: 0.70));
		"Injected +pi topological phase defect on " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(71, \qdr90, "QDR-90", "Row Quadrature (pi/2)", 6, "#38bdf8", true, -0.16, 0.045,
	"Locks Upper Register at +pi/2 quadrature lead relative to Lower Register for 3.5 tau.",
	{ ~ergoLattice[\quadratureTimer] > 0.0 },
	{
		~ergoLattice[\quadratureTimer] = 3.5;
		"Locked Upper & Lower registers into 90-deg quadrature (3.5 tau).";
	});

~ergoRegSemSpec.value(72, \sub2x, "SUB-2X", "Local Octave Halving", 3, "#10b981", false, -0.18, 0.025,
	"Period-doubling bifurcation r_focus -> 0.5 * r_base on focused node (5.0 tau).",
	{ |f| (ndSafe.value(f).mods.projection > 0.0) and: { ndSafe.value(f).mods[\specTag] == \sub2x } },
	{ |c|
		c.fn.formRatio = (c.fn.baseRatio * 0.5).max(0.25); c.fn.mods.projection = 5.0; c.fn.mods[\specTag] = \sub2x;
		"Halved eigenfrequency of " ++ c.fn.name ++ " down 1 octave (5.0 tau).";
	});

~ergoRegSemSpec.value(73, \ovr2x, "OVR-2X", "Local Octave Doubling", 6, "#34d399", false, 0.14, 0.025,
	"Harmonic frequency doubling r_focus -> 2.0 * r_base on focused node (5.0 tau).",
	{ |f| (ndSafe.value(f).mods.projection > 0.0) and: { ndSafe.value(f).mods[\specTag] == \ovr2x } },
	{ |c|
		c.fn.formRatio = (c.fn.baseRatio * 2.0).min(16.0); c.fn.mods.projection = 5.0; c.fn.mods[\specTag] = \ovr2x;
		"Doubled eigenfrequency of " ++ c.fn.name ++ " up 1 octave (5.0 tau).";
	});

~ergoRegSemSpec.value(74, \fif32, "FIF-32", "Subgraph 3:2 Fifth", 4, "#60a5fa", false, 0.12, 0.030,
	"Transposes focused subgraph by pure 3/2 fifth harmonic ratio for 4.5 tau.",
	{ |f| (ndSafe.value(f).mods.projection > 0.0) and: { ndSafe.value(f).mods[\specTag] == \fif32 } },
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.12 }) and: { nd.mods.amp <= 0.0 }) {
				nd.formRatio = (nd.baseRatio * 1.5).min(16.0); nd.mods.projection = 4.5; nd.mods[\specTag] = \fif32;
			};
		};
		"Transposed subgraph around " ++ c.fn.name ++ " by pure 3:2 fifth (4.5 tau).";
	});

~ergoRegSemSpec.value(75, \undLoc, "UND-LOC", "Subgraph Undertone", 2, "#818cf8", false, -0.20, 0.035,
	"Reflects subgraph ratios into subharmonic undertone dual r_j <- 3.2 / r_base (5.0 tau).",
	{ |f| (ndSafe.value(f).mods.projection > 0.0) and: { ndSafe.value(f).mods[\specTag] == \undLoc } },
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.12 }) and: { nd.mods.amp <= 0.0 }) {
				nd.formRatio = (3.2 / nd.baseRatio.max(0.25)).clip(0.25, 12.8); nd.mods.projection = 5.0; nd.mods[\specTag] = \undLoc;
			};
		};
		"Reflected subgraph around " ++ c.fn.name ++ " into undertone dual (5.0 tau).";
	});

~ergoRegSemSpec.value(76, \farQnt, "FAR-QNT", "Farey Tongue Snap", 0, "#fbbf24", true, -0.12, 0.025,
	"Octave-invariant Farey Arnold-tongue quantizer across all N torsion-sheared pitches (6.0 tau).",
	{ ~ergoLattice[\specMode] == \farQnt },
	{ |c|
		var torsMul = 2.0.pow((~ergoState.torsion * 7.0) / 12.0);
		~ergoLattice[\specMode] = \farQnt; ~ergoLattice[\specModeTimer] = 6.0;
		c.n.do { |j|
			var nd     = c.nodes[j];
			var eff    = (nd.baseRatio * torsMul).max(0.125);
			var oct2   = eff.log2.floor;
			var mant   = eff / (2.0.pow(oct2));
			var snapped = fareyMantissas.minItem({ |q| (q - mant).abs }) * (2.0.pow(oct2));
			nd.formRatio = (snapped / torsMul).clip(0.25, 16.0);
			nd.mods.projection = 6.0; nd.mods[\specTag] = \farQnt;
		};
		"Quantized all " ++ c.n ++ " sheared pitches onto exact Farey rationals (6.0 tau).";
	});

~ergoRegSemSpec.value(77, \irrDet, "IRR-DET", "Quasi-Periodic Detune", 5, "#f472b6", false, 0.20, 0.035,
	"Applies golden-ratio quasi-periodic micro-detuning across all N nodes (4.5 tau shimmer).",
	{ ~ergoLattice[\specMode] == \irrDet },
	{ |c|
		var phiG = 1.6180339887;
		~ergoLattice[\specMode] = \irrDet; ~ergoLattice[\specModeTimer] = 4.5;
		c.n.do { |j|
			var nd  = c.nodes[j];
			var det = 1.0 + ((((j * phiG) % 1.0) - 0.5) * 0.045);
			nd.formRatio = nd.baseRatio * det; nd.mods.projection = 4.5; nd.mods[\specTag] = \irrDet;
		};
		"Applied golden-ratio quasi-periodic micro-detuning across " ++ c.n ++ " nodes (4.5 tau).";
	});

~ergoRegSemSpec.value(78, \couRmp, "COU-RMP", "Couette Spin Ramp", 6, "#38bdf8", true, 0.10, 0.035,
	"Imprints left-to-right spatial Couette shear profile (18% -> 92%) across active N nodes.", nil,
	{ |c|
		var denom = (c.n - 1).max(1).asFloat;
		var xRank = (0 .. (c.n - 1)).sort({ |a, b| c.nodes[a].x < c.nodes[b].x });
		c.n.do { |rank|
			var j = xRank[rank], v = 0.18 + ((rank / denom) * 0.74);
			c.nodes[j].spinTarget = v;
		};
		if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
		"Imprinted spatial Couette spin shear gradient (18% -> 92%) across " ++ c.n ++ " nodes.";
	});

~ergoRegSemSpec.value(79, \isoSpn, "ISO-SPN", "Spin Equipartition", 4, "#94a3b8", true, -0.15, 0.020,
	"Equalizes all N active spin targets to the current ensemble mean spin.", nil,
	{ |c|
		var meanS = (c.nodes.sum(_.spinTarget) / c.n.asFloat).clip(0.08, 0.98);
		c.n.do { |j| c.nodes[j].spinTarget = meanS };
		if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
		"Equalized all " ++ c.n ++ " spin targets to ensemble mean (" ++ (meanS * 100).round ++ "%).";
	});

// --- MODE 2 +SHIFT (SLOTS 80..95) ---
~ergoRegSemSpec.value(80, \cntBlc, "CNT-BLC", "Counter-Row Bloch", 1, "#fb923c", true, 0.28, 0.070,
	"Imprints opposing traveling phase waves sorted along X: m=+1 on Part A vs m=-1 on Part B.", nil,
	{ |c|
		var rowA = c.topo[\partA].select({ |i| i < c.n }).sort({ |a, b| c.nodes[a].x < c.nodes[b].x });
		var rowB = c.topo[\partB].select({ |i| i < c.n }).sort({ |a, b| c.nodes[a].x < c.nodes[b].x });
		rowA.do { |ni, k|
			var nd = c.nodes[ni], tgt = ((2pi * k) / rowA.size.max(1)).wrap(0.0, 2pi);
			nd.phaseLockDelta = (tgt - nd.phase).wrap(-pi, pi);
		};
		rowB.do { |ni, k|
			var nd = c.nodes[ni], tgt = ((-2pi * k) / rowB.size.max(1)).wrap(0.0, 2pi);
			nd.phaseLockDelta = (tgt - nd.phase).wrap(-pi, pi);
		};
		~ergoSpawnVfx.value(\blochWheel, (mWind: 0, counter: true, col: "#fb923c", maxAge: 1.25));
		"Imprinted counter-propagating Upper (m=+1) vs Lower (m=-1) Bloch waves.";
	});

~ergoRegSemSpec.value(81, \parSym, "PAR-SYM", "Bilateral Mirror Sync", 4, "#5eead4", true, -0.18, 0.035,
	"Enforces bilateral reflection symmetry using the active N-node topology's mirrorMap.", nil,
	{ |c|
		var mir = c.topo[\mirrorMap];
		c.n.do { |a|
			var b = mir[a];
			if(a <= b) {
				var nA  = c.nodes[a], nB = c.nodes[b];
				var mid = atan2(nA.phase.sin + nB.phase.sin, nA.phase.cos + nB.phase.cos).wrap(0.0, 2pi);
				nA.phaseLockDelta = (mid - nA.phase).wrap(-pi, pi);
				nB.phaseLockDelta = (mid - nB.phase).wrap(-pi, pi);
			};
		};
		"Symmetrized bilateral mirror phases across all " ++ c.n ++ " nodes.";
	});

~ergoRegSemSpec.value(82, \hexP3, "HEX+3", "Hexapole m=+3", 2, "#c084fc", true, 0.24, 0.060,
	"Imprints triple-winding hexapole vortex wheel (m = +3) around active N-cycle.", nil,
	{ |c| imprintBloch.value(3, "#c084fc"); "Imprinted triple-winding hexapole wheel (m = +3, N = " ++ c.n ++ ")." });

~ergoRegSemSpec.value(83, \bipPi, "BIP-PI", "Register pi-Opposition", 7, "#ef4444", true, 0.36, 0.085,
	"Locks focused register at 0 and opposite register at pi — maximizes Biot-Savart shear flux.", nil,
	{ |c|
		var p0 = c.fn.phase, p1 = (p0 + pi).wrap(0.0, 2pi);
		c.n.do { |j|
			var nd  = c.nodes[j];
			var tgt = if(nd.row == c.row) { p0 } { p1 };
			nd.phaseLockDelta = (tgt - nd.phase).wrap(-pi, pi);
		};
		"Set Upper & Lower registers into exact 180-deg anti-phase opposition.";
	});

~ergoRegSemSpec.value(84, \velInv, "VEL-INV", "Packet Time-Reversal", 5, "#d946ef", true, 0.16, 0.040,
	"Reverses velocity vectors v_k -> -v_k of all in-flight solitons without altering node phases.", nil,
	{
		~ergoLattice.solitons.do { |sol|
			var t = sol.from;
			sol.from = sol.to; sol.to = t; sol.pos = (1.0 - sol.pos).clip(0.0, 0.99); sol.color = "#d946ef";
		};
		~ergoSpawnVfx.value(\loschmidtEcho, (fullEcho: false, col: "#d946ef", maxAge: 0.85));
		"Reversed propagation direction of all " ++ ~ergoLattice.solitons.size ++ " in-flight solitons.";
	});

~ergoRegSemSpec.value(85, \cluR2, "CLU-R2", "Bimodal pi-Cluster", 2, "#a855f7", true, 0.22, 0.055,
	"Splits spatial Left & Right hemispheres into antipodal pi-clusters (R_1 -> 0, R_2 = 1).", nil,
	{ |c|
		var p0   = c.fn.phase, p1 = (p0 + pi).wrap(0.0, 2pi);
		var left = c.topo[\leftSet];
		c.n.do { |j|
			var nd  = c.nodes[j];
			var tgt = if(left.includes(j)) { p0 } { p1 };
			nd.phaseLockDelta = (tgt - nd.phase).wrap(-pi, pi);
		};
		"Formed spatial Left/Right bimodal pi-cluster state across " ++ c.n ++ " nodes.";
	});

~ergoRegSemSpec.value(86, \domWal, "DOM-WAL", "Subgraph Domain Wall", 9, "#fbbf24", false, 0.24, 0.050,
	"Shifts focused subgraph by +pi, carving a sharp topological phase domain wall.", nil,
	{ |c|
		var hit = List.new;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.15 }) and: { nd.mods.amp <= 0.0 }) {
				nd.phaseLockDelta = nd.phaseLockDelta + pi;
				hit.add(j);
			};
		};
		~ergoSpawnVfx.value(\entropyScatter, (nodes: hit.asArray, col: "#fbbf24", maxAge: 0.75));
		"Carved +pi topological domain wall around " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(87, \hil90, "HIL-90", "Global Hilbert +pi/2", 6, "#7dd3fc", true, -0.10, 0.030,
	"Applies a global U(1) +pi/2 Hilbert quadrature phase rotation across all N oscillators.", nil,
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			nd.phaseLockDelta = nd.phaseLockDelta + (0.5 * pi);
			nd.outerLockDelta = nd.outerLockDelta + (0.32 * pi);
		};
		"Rotated global U(1) wavefield phase by +pi/2 across " ++ c.n ++ " nodes.";
	});

~ergoRegSemSpec.value(88, \rowSub, "ROW-SUB", "Row Octave Halving", 3, "#059669", true, -0.22, 0.035,
	"Drops all oscillators in focused register row down 1 octave for 5.0 tau.",
	{ |f|
		var r  = ndSafe.value(f).row;
		var rs = ~ergoLattice.nodes.select({ |n| n.row == r });
		rs.notEmpty and: { rs.every({ |n| (n.mods.projection > 0.0) and: { n.mods[\specTag] == \rowSub } }) };
	},
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if((nd.row == c.row) and: { nd.mods.amp <= 0.0 }) {
				nd.formRatio = (nd.baseRatio * 0.5).max(0.25); nd.mods.projection = 5.0; nd.mods[\specTag] = \rowSub;
			};
		};
		"Halved eigenfrequencies across Row " ++ (c.row + 1) ++ " (5.0 tau).";
	});

~ergoRegSemSpec.value(89, \rowOvr, "ROW-OVR", "Row Octave Doubling", 6, "#10b981", true, 0.18, 0.035,
	"Lifts all oscillators in focused register row up 1 octave for 5.0 tau.",
	{ |f|
		var r  = ndSafe.value(f).row;
		var rs = ~ergoLattice.nodes.select({ |n| n.row == r });
		rs.notEmpty and: { rs.every({ |n| (n.mods.projection > 0.0) and: { n.mods[\specTag] == \rowOvr } }) };
	},
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if((nd.row == c.row) and: { nd.mods.amp <= 0.0 }) {
				nd.formRatio = (nd.baseRatio * 2.0).min(16.0); nd.mods.projection = 5.0; nd.mods[\specTag] = \rowOvr;
			};
		};
		"Doubled eigenfrequencies across Row " ++ (c.row + 1) ++ " (5.0 tau).";
	});

~ergoRegSemSpec.value(90, \triSr2, "TRI-SR2", "Row sqrt(2) Tritone", 1, "#f97316", true, 0.34, 0.055,
	"Shears focused register row by irrational sqrt(2) tritone ratio for 4.5 tau.",
	{ |f|
		var r  = ndSafe.value(f).row;
		var rs = ~ergoLattice.nodes.select({ |n| n.row == r });
		rs.notEmpty and: { rs.every({ |n| (n.mods.projection > 0.0) and: { n.mods[\specTag] == \triSr2 } }) };
	},
	{ |c|
		c.n.do { |j|
			var nd = c.nodes[j];
			if((nd.row == c.row) and: { nd.mods.amp <= 0.0 }) {
				nd.formRatio = (nd.baseRatio * 1.41421356).min(16.0); nd.mods.projection = 4.5; nd.mods[\specTag] = \triSr2;
			};
		};
		"Sheared Row " ++ (c.row + 1) ++ " by irrational sqrt(2) tritone (4.5 tau).";
	});

~ergoRegSemSpec.value(91, \undGlb, "UND-GLB", "Global Undertone Dual", 2, "#6366f1", true, -0.26, 0.045,
	"Reflects all N Phrygian ratios into their subharmonic undertone dual r_i <- 3.2 / r_i (6.0 tau).",
	{ ~ergoLattice[\specMode] == \undGlb },
	{ |c|
		~ergoLattice[\specMode] = \undGlb; ~ergoLattice[\specModeTimer] = 6.0;
		c.n.do { |j|
			var nd = c.nodes[j];
			nd.formRatio = (3.2 / nd.baseRatio.max(0.25)).clip(0.25, 12.8); nd.mods.projection = 6.0; nd.mods[\specTag] = \undGlb;
		};
		"Inverted all " ++ c.n ++ " oscillators into subharmonic Undertone Dual (6.0 tau).";
	});

~ergoRegSemSpec.value(92, \fou18, "FOU-1N", "Fourier Series 1..N", 4, "#fde047", true, 0.14, 0.030,
	"Maps all N active oscillators onto integer Fourier harmonics 1..N of E1 (6.0 tau).",
	{ ~ergoLattice[\specMode] == \fou18 },
	{ |c|
		~ergoLattice[\specMode] = \fou18; ~ergoLattice[\specModeTimer] = 6.0;
		c.n.do { |j|
			var nd = c.nodes[j];
			nd.formRatio = ((j + 1) * 0.5).clip(0.5, 12.0); nd.mods.projection = 6.0; nd.mods[\specTag] = \fou18;
		};
		"Mapped all " ++ c.n ++ " oscillators onto integer Fourier overtones 1.." ++ c.n ++ " of E1.";
	});

~ergoRegSemSpec.value(93, \regSwp, "REG-SWP", "Dyad Ratio Swap", 2, "#a855f7", true, 0.20, 0.045,
	"Exchanges eigenratios across intrinsic geometric dyad partners at fixed positions (5.5 tau).",
	{ ~ergoLattice[\specMode] == \regSwp },
	{ |c|
		var dyd      = c.topo[\dyadMap];
		var baseRats = c.nodes.collect(_.baseRatio);
		~ergoLattice[\specMode] = \regSwp; ~ergoLattice[\specModeTimer] = 5.5;
		c.n.do { |j|
			var nd = c.nodes[j];
			nd.formRatio = baseRats[dyd[j]]; nd.mods.projection = 5.5; nd.mods[\specTag] = \regSwp;
		};
		~ergoSpawnVfx.value(\cipherArcs, (permMap: dyd, col: "#a855f7", maxAge: 0.85));
		"Swapped eigenfrequencies across geometric dyad partners (5.5 tau).";
	});

~ergoRegSemSpec.value(94, \couInv, "COU-INV", "Inverted Spin Ramp", 6, "#0ea5e9", true, -0.12, 0.035,
	"Reverses spatial Couette shear profile from left (92%) to right (18%) across N nodes.", nil,
	{ |c|
		var denom = (c.n - 1).max(1).asFloat;
		var xRank = (0 .. (c.n - 1)).sort({ |a, b| c.nodes[a].x < c.nodes[b].x });
		c.n.do { |rank|
			var j = xRank[rank], v = 0.92 - ((rank / denom) * 0.74);
			c.nodes[j].spinTarget = v;
		};
		if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
		"Imprinted inverted spatial Couette spin shear gradient (92% -> 18%).";
	});

~ergoRegSemSpec.value(95, \cmpSpn, "CMP-SPN", "Spin Complement", 1, "#fb7185", true, 0.18, 0.030,
	"Reflects spin profile Omega_i <- 1.05 - Omega_i across all N active oscillators.", nil,
	{ |c|
		c.n.do { |j|
			c.nodes[j].spinTarget = (1.05 - c.nodes[j].spinTarget).clip(0.05, 1.00);
		};
		if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
		"Inverted spin velocity distribution across all " ++ c.n ++ " oscillators.";
	});

// =====================================================================
// 2. MODE 3 — SAMPLER (SLOTS 96..127): SOLITONS, M_IRR, COBORISMS & REGS
// =====================================================================
~ergoRegSemSpec.value(96, \uniEmt, "UNI-EMT", "Unitary Soliton", 9, "#2dd4bf", false, 0.10, 0.025,
	"Discharges 1 lightning-admittance quantized soliton immediately from focused node.", nil,
	{ |c|
		var dst = if(~ergoFireOptimalFrom.notNil) { ~ergoFireOptimalFrom.value(c.fi, 0.50, "#2dd4bf", 1.0) } { 0 };
		"Discharged unitary soliton " ++ c.fn.name ++ " -> " ++ ndSafe.value(dst).name ++ ".";
	});

~ergoRegSemSpec.value(97, \antSnp, "ANT-SNP", "Antipodal Geodesic", 9, "#38bdf8", false, 0.16, 0.035,
	"Fires a hyper-fast (2.4x c_s) geodesic packet to the most phase-opposed oscillator.", nil,
	{ |c|
		var cands  = (0 .. (c.n - 1)).reject(_ == c.fi);
		var worstJ = cands.minItem({ |j| (c.fn.phase - c.nodes[j].phase).cos }) ? 0;
		if(~ergoEmitSoliton.notNil) { ~ergoEmitSoliton.value(c.fi, worstJ, 0.52, false, false, "#38bdf8", 2.4) };
		"Fired 2.4x c_s antipodal soliton to " ++ c.nodes[worstJ].name ++ ".";
	});

~ergoRegSemSpec.value(98, \arp3x, "ARP-3X", "3-Channel Cascade", 9, "#60a5fa", false, 0.18, 0.035,
	"Launches a staggered up-to-3-soliton cascade (0, 110, 220 ms) along top outgoing channels.", nil,
	{ |c|
		var nbrs = (0 .. (c.n - 1)).reject(_ == c.fi).sort({ |a, b|
			~ergoLattice.edges[c.fi][a] > ~ergoLattice.edges[c.fi][b]
		});
		var kMax = nbrs.size.min(3);
		var srcI = c.fi;
		Routine({
			kMax.do { |k|
				var dstI = nbrs[k];
				if((~ergoEmitSoliton.notNil) and: { srcI < ~ergoLattice.nodes.size } and: { dstI < ~ergoLattice.nodes.size }) {
					~ergoEmitSoliton.value(srcI, dstI, 0.40, false, false, "#60a5fa", 1.05);
				};
				0.11.wait;
			};
		}).play(SystemClock);
		"Launched staggered " ++ kMax ++ "-channel soliton cascade from " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(99, \bmSplt, "BM-SPLT", "Soliton Beam-Splitter", 2, "#c084fc", true, 0.24, 0.050,
	"Bifurcates every in-flight soliton mid-transit into two half-charge daughter packets.", nil,
	{ |c|
		var snap     = ~ergoLattice.solitons.copy, added = 0, splitPts = List.new;
		var maxCap   = (c.n * 4).clip(16, 48);
		if((snap.size == 0) and: { ~ergoFireOptimalFrom.notNil }) {
			var d1  = ~ergoFireOptimalFrom.value(c.fi, 0.34, "#c084fc", 1.0);
			var alt = c.topo[\antipodeMap][d1.clip(0, c.n - 1)];
			if(alt == c.fi) { alt = (c.fi + 1) % c.n };
			~ergoEmitSoliton.value(c.fi, alt, 0.34, false, false, "#c084fc", 1.0);
			splitPts.add([c.fn.x, c.fn.y]);
			added = 2;
		} {
			snap.do { |sol|
				if((~ergoLattice.solitons.size < maxCap) and: { ~ergoEmitSoliton.notNil } and: { sol.from < c.n } and: { sol.to < c.n }) {
					var nA    = c.nodes[sol.from], nB = c.nodes[sol.to];
					var sx    = nA.x + ((nB.x - nA.x) * sol.pos), sy = nA.y + ((nB.y - nA.y) * sol.pos);
					var cands = (0 .. (c.n - 1)).reject({ |j| (j == sol.to) or: { j == sol.from } });
					var alt   = if(cands.notEmpty) {
						cands.maxItem({ |a| ~ergoLattice.edges[sol.to][a] });
					} {
						sol.from;
					};
					sol.energy = sol.energy * 0.58;
					~ergoEmitSoliton.value(sol.to, alt, sol.energy, sol.phantom, false, "#c084fc", 1.05);
					splitPts.add([sx, sy]);
					added = added + 1;
				};
			};
		};
		~ergoSpawnVfx.value(\beamSplit, (pts: splitPts.asArray, col: "#c084fc", maxAge: 0.65));
		"Beam-split soliton wavefield into +" ++ added ++ " daughter packet(s).";
	});

~ergoRegSemSpec.value(100, \pktSus, "PKT-SUS", "Transit Suspension", 8, "#7dd3fc", true, -0.22, 0.030,
	"Suspends all in-flight solitons mid-edge as standing wave beads for 2.2 tau.",
	{ ~ergoLattice[\pktSuspendTimer] > 0.0 },
	{
		~ergoLattice[\pktSuspendTimer] = 2.2;
		"Suspended " ++ ~ergoLattice.solitons.size ++ " in-flight soliton(s) mid-link (2.2 tau).";
	});

~ergoRegSemSpec.value(101, \supAmp, "SUP-AMP", "Superradiant Gain", 7, "#fde047", true, 0.30, 0.045,
	"Amplifies topological charge of all in-flight solitons by 1.65x.", nil,
	{
		~ergoLattice.solitons.do { |sol| sol.energy = (sol.energy * 1.65).min(1.20); sol.color = "#fde047" };
		"Superradiantly amplified " ++ ~ergoLattice.solitons.size ++ " in-flight soliton(s) by 1.65x.";
	});

~ergoRegSemSpec.value(102, \symExg, "SYM-EXG", "Bidirectional Swap", 4, "#34d399", false, 0.12, 0.030,
	"Simultaneous counter-propagating soliton exchange between focus and strongest partner.", nil,
	{ |c|
		var partner = (0 .. (c.n - 1)).reject(_ == c.fi).maxItem({ |j|
			~ergoLattice.edges[c.fi][j] + ~ergoLattice.edges[j][c.fi]
		}) ? ((c.fi + 1) % c.n);
		if(~ergoEmitSoliton.notNil) {
			~ergoEmitSoliton.value(c.fi, partner, 0.46, false, false, "#34d399", 1.0);
			~ergoEmitSoliton.value(partner, c.fi, 0.46, false, false, "#38bdf8", 1.0);
		};
		"Counter-propagating soliton swap: " ++ c.fn.name ++ " <-> " ++ c.nodes[partner].name ++ ".";
	});

~ergoRegSemSpec.value(103, \medAnh, "MED-ANH", "Transit Annihilation", 6, "#94a3b8", true, -0.18, 0.025,
	"Dissolves all in-flight packets directly into diffuse Cavern FDN reverberation.", nil,
	{ |c|
		var cnt = ~ergoLattice.solitons.size, baseE2 = (~ergoState.fundMidi + 12).midicps, pts = List.new;
		~ergoLattice.solitons.do { |sol|
			if((sol.from < c.n) and: { sol.to < c.n }) {
				var nA = c.nodes[sol.from], nB = c.nodes[sol.to];
				pts.add([nA.x + ((nB.x - nA.x) * sol.pos), nA.y + ((nB.y - nA.y) * sol.pos)]);
			};
		};
		~ergoLattice.solitons.keep(4).do { |sol, k|
			if(sol.to < c.n) {
				var nB = c.nodes[sol.to];
				if(~ergoPlaySealSynth.notNil) { ~ergoPlaySealSynth.value(baseE2 * nB.formRatio, 103 + k, 6, 1.75, nB.pan, 0.15) };
			};
		};
		~ergoLattice.solitons.clear;
		~ergoSpawnVfx.value(\medAnnihilate, (pts: pts.asArray, col: "#94a3b8", maxAge: 1.05));
		"Annihilated " ++ cnt ++ " in-flight packet(s) into diffuse Cavern FDN tail.";
	});

~ergoRegSemSpec.value(104, \eSiph, "E-SIPH", "Zero-Sum Siphon", 5, "#f59e0b", false, 0.22, 0.035,
	"Conservative inward transfer (sum E = const): siphons neighbor E_rot into focused hub.", nil,
	{ |c|
		var gained = 0.0, donors = List.new;
		c.n.do { |j|
			var nd = c.nodes[j];
			if((j != c.fi) and: { ~ergoLattice.edges[j][c.fi] > 0.08 } and: { nd.mods.amp <= 0.0 }) {
				var take = (nd.energy - 0.12).max(0.0) * 0.42;
				if(take > 0.01) { donors.add(j) };
				nd.energy = nd.energy - take; gained = gained + take;
			};
		};
		c.fn.energy = (c.fn.energy + gained).min(1.38);
		~ergoSpawnVfx.value(\energyFlow, (fromNodes: donors.asArray, toNodes: [c.fi], inward: true, col: "#f59e0b", maxAge: 0.85));
		"Siphoned +" ++ gained.round(0.01) ++ " E_rot conservatively into " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(105, \eEquip, "E-EQUIP", "Energy Equipartition", 4, "#10b981", true, -0.14, 0.020,
	"Diffuses rotational free energy to exact thermodynamic mean E across unshielded horizons.", nil,
	{ |c|
		var open = c.nodes.select({ |n| n.mods.amp <= 0.0 });
		if(open.size > 0) {
			var meanE = open.sum(_.energy) / open.size;
			open.do { |n| n.energy = meanE };
		};
		~ergoSpawnVfx.value(\vitalityWave, (nodes: (0 .. (c.n - 1)), col: "#10b981", maxAge: 0.75));
		"Equipartitioned rotational free energy across " ++ open.size ++ " open horizons.";
	});

~ergoRegSemSpec.value(106, \crsLoc, "CRS-LOC", "Local Crystallization", 3, "#d97706", false, 0.16, 0.025,
	"Commits 65% of focused node's reversible E_rot into permanent horizon mass +M_irr.", nil,
	{ |c|
		var used = c.fn.energy * 0.65;
		c.fn.energy  = c.fn.energy - used;
		c.fn.irrMass = (c.fn.irrMass + (used * 0.45)).min(1.0);
		~ergoSpawnVfx.value(\massCrystal, (nodes: [c.fi], col: "#f59e0b", maxAge: 0.90));
		"Crystallized " ++ used.round(0.01) ++ " E_rot into M_irr on " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(107, \hwkLoc, "HWK-LOC", "Local Hawking Bleed", 6, "#38bdf8", false, -0.20, 0.030,
	"Evaporates up to 0.35 of focused M_irr back into live E_rot + radiant Hawking packet.", nil,
	{ |c|
		var bled = c.fn.irrMass.min(0.35);
		c.fn.irrMass = (c.fn.irrMass - bled).max(0.0);
		c.fn.energy  = (c.fn.energy + (bled * 0.90)).min(1.20);
		if(~ergoFireOptimalFrom.notNil) { ~ergoFireOptimalFrom.value(c.fi, 0.25 + (bled * 0.6), "#38bdf8", 1.15) };
		~ergoSpawnVfx.value(\hawkingJets, (nodes: [c.fi], col: "#7dd3fc", maxAge: 1.05));
		"Evaporated -" ++ bled.round(0.01) ++ " M_irr via Hawking bleed on " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(108, \fisSat, "FIS-SAT", "Satellite Fission (+1)", 6, "#2dd4bf", false, -0.12, 0.035,
	"Pinches off an orbital satellite oscillator on focused node (6.0 tau harmonic pulses).",
	{ |f| ndSafe.value(f).mods[\satTimer] > 0.0 },
	{ |c|
		c.fn.mods[\satTimer] = 6.0; c.fn[\satPhase] = c.fn.phase;
		"Bifurcated orbital satellite (+1) inheriting phase of " ++ c.fn.name ++ " (6.0 tau).";
	});

~ergoRegSemSpec.value(109, \mrgBin, "MRG-BIN", "Binary Merger (-1)", 7, "#f43f5e", false, 0.34, 0.060,
	"Coalesces focus + strongest neighbor into a binary double-mass horizon (4.5 tau) + ringdown.",
	{ |f| ndSafe.value(f).mods[\merger] > 0.0 },
	{ |c|
		var mate = (0 .. (c.n - 1)).reject(_ == c.fi).maxItem({ |j|
			~ergoLattice.edges[c.fi][j] + ~ergoLattice.edges[j][c.fi]
		}) ? ((c.fi + 1) % c.n);
		var nM = c.nodes[mate];
		c.fn.mods[\merger] = 4.5; c.fn[\mergePartner] = mate;
		nM.mods[\merger]   = 4.5; nM[\mergePartner]   = c.fi;
		nM.phaseLockDelta  = (c.fn.phase - nM.phase).wrap(-pi, pi);
		if(~ergoPlaySealSynth.notNil) { ~ergoPlaySealSynth.value(c.e2 * 0.75, 109, 7, 1.9, (c.fn.pan + nM.pan) * 0.5, 0.24) };
		"Coalesced Binary Horizon: " ++ c.fn.name ++ " + " ++ nM.name ++ " (4.5 tau).";
	});

~ergoRegSemSpec.value(110, \rclA, "RCL-A", "Recall Boundary Reg A", 0, "#5eead4", true, -0.15, 0.040,
	"Tunnels lattice (including Deque size N) to Holographic State Register A (auto-writes if empty).",
	{ ~ergoLattice[\hologramA].notNil },
	{
		if(~ergoLattice[\hologramA].isNil) {
			~ergoLattice[\hologramA] = snapshotState.value;
			~ergoSpawnVfx.value(\hologramTunnel, (slot: \A, isWrite: true, col: "#14b8a6", maxAge: 0.85));
			"Initialized Boundary Register A (N = " ++ ~ergoLattice.nodes.size ++ ").";
		} {
			restoreState.value(~ergoLattice[\hologramA], \A, "#5eead4");
			"Tunneled lattice state to Holographic Boundary Register A (N = " ++ ~ergoLattice.nodes.size ++ ").";
		};
	});

~ergoRegSemSpec.value(111, \rclB, "RCL-B", "Recall Boundary Reg B", 2, "#c084fc", true, 0.15, 0.040,
	"Tunnels lattice (including Deque size N) to Holographic State Register B (auto-writes if empty).",
	{ ~ergoLattice[\hologramB].notNil },
	{
		if(~ergoLattice[\hologramB].isNil) {
			~ergoLattice[\hologramB] = snapshotState.value;
			~ergoSpawnVfx.value(\hologramTunnel, (slot: \B, isWrite: true, col: "#a855f7", maxAge: 0.85));
			"Initialized Boundary Register B (N = " ++ ~ergoLattice.nodes.size ++ ").";
		} {
			restoreState.value(~ergoLattice[\hologramB], \B, "#c084fc");
			"Tunneled lattice state to Holographic Boundary Register B (N = " ++ ~ergoLattice.nodes.size ++ ").";
		};
	});

// --- MODE 3 +SHIFT (SLOTS 112..127) ---
~ergoRegSemSpec.value(112, \synVol, "SYN-VOL", "N-Node Sync Volley", 9, "#fbbf24", true, 0.28, 0.070,
	"All N unshielded oscillators simultaneously fire 1 lightning-admittance soliton.", nil,
	{ |c|
		if(~ergoFireOptimalFrom.notNil) {
			c.n.do { |i| if(c.nodes[i].mods.amp <= 0.0) { ~ergoFireOptimalFrom.value(i, 0.38, "#fbbf24", 1.15) } };
		};
		"Fired simultaneous " ++ c.n ++ "-node lightning-admittance soliton volley.";
	});

~ergoRegSemSpec.value(113, \xRail, "X-RAIL", "Intrinsic Dyad Volley", 9, "#f97316", true, 0.30, 0.075,
	"Simultaneous bidirectional soliton exchange across all active geometric dyad rails.", nil,
	{ |c|
		var dyd = c.topo[\dyadMap], fired = 0;
		if(~ergoEmitSoliton.notNil) {
			c.n.do { |a|
				var b = dyd[a];
				if((a < b) and: { b < c.n }) {
					~ergoEmitSoliton.value(a, b, 0.40, false, false, "#38bdf8", 1.2);
					~ergoEmitSoliton.value(b, a, 0.40, false, false, "#f97316", 1.2);
					fired = fired + 2;
				};
			};
		};
		"Fired " ++ fired ++ "-packet bidirectional cross-volley along geometric dyad rails.";
	});

~ergoRegSemSpec.value(114, \ham8x, "HAM-NX", "N-Hop Relay Chain", 9, "#818cf8", true, 0.20, 0.050,
	"Sequential N-hop Hamiltonian soliton relay around the active topology's non-crossing cycle.",
	{ ~ergoActiveRelays[\ham8x].notNil },
	{ |c|
		var nSteps = c.n;
		var dtHop  = (1.28 / nSteps.max(2)).clip(0.08, 0.22);
		if(~ergoActiveRelays[\ham8x].notNil) { ~ergoActiveRelays[\ham8x].stop };
		~ergoActiveRelays[\ham8x] = Routine({
			var cyc0     = ~ergoCurrentTopoSpec.value[\cycleOrder];
			var startPos = cyc0.indexOf(c.fi) ? 0;
			nSteps.do { |step|
				var cycNow = ~ergoCurrentTopoSpec.value[\cycleOrder];
				var nCyc   = cycNow.size;
				if(nCyc >= 2) {
					var a = cycNow[(startPos + step) % nCyc];
					var b = cycNow[(startPos + step + 1) % nCyc];
					if(~ergoEmitSoliton.notNil) { ~ergoEmitSoliton.value(a, b, 0.44, false, false, "#818cf8", 1.30) };
				};
				dtHop.wait;
			};
			~ergoActiveRelays[\ham8x] = nil;
		}).play(SystemClock);
		"Initiated " ++ nSteps ++ "-hop Hamiltonian cycle relay from " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(115, \pktFus, "PKT-FUS", "In-Flight Coalescence", 7, "#f43f5e", true, 0.32, 0.050,
	"Coalesces multiple in-flight solitons into a concentrated high-charge macro-packet.", nil,
	{ |c|
		var n = ~ergoLattice.solitons.size, srcs = List.new;
		if((n > 1) and: { ~ergoEmitSoliton.notNil }) {
			var totE = ~ergoLattice.solitons.sum(_.energy);
			var anti = c.topo[\antipodeMap][c.fi];
			if(anti == c.fi) { anti = (c.fi + 1) % c.n };
			~ergoLattice.solitons.do { |s| if(s.from < c.n) { srcs.add(s.from) } };
			~ergoLattice.solitons.clear;
			~ergoEmitSoliton.value(anti, c.fi, (totE * 0.75).min(1.25), false, true, "#f43f5e", 0.90);
			~ergoSpawnVfx.value(\pktCoalesce, (target: c.fi, sources: srcs.asArray, col: "#f43f5e", maxAge: 0.80));
		};
		"Coalesced " ++ n ++ " packet(s) into concentrated macro-soliton.";
	});

~ergoRegSemSpec.value(116, \pktWrp, "PKT-WRP", "Ballistic Warp (2.5x)", 9, "#34d399", true, -0.20, 0.040,
	"Releases any transit suspension and accelerates all in-flight solitons by 2.5x.", nil,
	{
		~ergoLattice[\pktSuspendTimer] = 0.0;
		~ergoLattice.solitons.do { |sol| sol.speed = (sol.speed * 2.5).min(12.0); sol[\speedScale] = 2.5; sol.color = "#34d399" };
		"Accelerated all in-flight solitons by 2.5x ballistic warp.";
	});

~ergoRegSemSpec.value(117, \pktGhs, "PKT-GHS", "Adiabatic Ghosting", 6, "#38bdf8", true, -0.22, 0.020,
	"Converts all currently in-flight solitons into non-perturbing adiabatic ghost waves.", nil,
	{
		~ergoLattice.solitons.do { |sol| sol.phantom = true; sol.color = "#38bdf8" };
		"Converted " ++ ~ergoLattice.solitons.size ++ " in-flight packet(s) to adiabatic ghosts.";
	});

~ergoRegSemSpec.value(118, \pktChi, "PKT-CHI", "In-Flight Chiral Flip", 1, "#fb923c", true, 0.28, 0.040,
	"Inverts chiral sideband (chi -> -chi) of every soliton packet currently in transit.", nil,
	{
		~ergoLattice.solitons.do { |sol| sol.chi = sol.chi.neg; sol.color = if(sol.chi > 0) { "#2dd4bf" } { "#fb923c" } };
		"Inverted chirality of all " ++ ~ergoLattice.solitons.size ++ " in-flight soliton(s).";
	});

~ergoRegSemSpec.value(119, \fdnRad, "FDN-RAD", "Cavern Radiative Flush", 6, "#a855f7", true, -0.24, 0.035,
	"Smoothly bleeds 45% of node E_rot across all N horizons into a Cavern FDN bloom.",
	{ ~ergoLattice[\fdnFlushTimer] > 0.0 },
	{ |c|
		var baseE2 = (~ergoState.fundMidi + 12).midicps;
		var pts    = c.nodes.collect({ |nd| [nd.x, nd.y] }).asArray;
		var stride = (c.n / 4.0).ceil.asInteger.max(1);
		~ergoLattice[\fdnFlushTimer] = 2.0;
		c.n.do { |j|
			var nd = c.nodes[j];
			if(nd.mods.amp <= 0.0) { nd.energy = nd.energy * 0.55 };
			if(((j % stride) == 0) and: { ~ergoPlaySealSynth.notNil }) {
				~ergoPlaySealSynth.value(baseE2 * nd.formRatio, 119 + j, 6, 2.4, nd.pan, 0.16);
			};
		};
		~ergoSpawnVfx.value(\medAnnihilate, (pts: pts, col: "#a855f7", maxAge: 1.20));
		"Radiated 45% working E_rot across " ++ c.n ++ " nodes into Cavern FDN bloom.";
	});

~ergoRegSemSpec.value(120, \eDist, "E-DIST", "Zero-Sum Distribute", 4, "#4ade80", false, -0.12, 0.030,
	"Conservative outward transfer (sum E = const): distributes focused E_rot to neighbors.", nil,
	{ |c|
		var nbrs = (0 .. (c.n - 1)).select({ |j| (j != c.fi) and: { ~ergoLattice.edges[c.fi][j] > 0.08 } });
		if(nbrs.size > 0) {
			var pool  = (c.fn.energy - 0.10).max(0.0) * 0.75;
			var share = pool / nbrs.size;
			c.fn.energy = c.fn.energy - pool;
			nbrs.do { |j| c.nodes[j].energy = (c.nodes[j].energy + share).min(1.25) };
			~ergoSpawnVfx.value(\energyFlow, (fromNodes: [c.fi], toNodes: nbrs, inward: false, col: "#4ade80", maxAge: 0.85));
		};
		"Distributed E_rot conservatively from " ++ c.fn.name ++ " across " ++ nbrs.size ++ " neighbor(s).";
	});

~ergoRegSemSpec.value(121, \blzDst, "BLZ-DST", "Boltzmann Profile", 3, "#f59e0b", true, 0.14, 0.025,
	"Imprints thermal canonical distribution E_i ~ exp(-0.55 * r_i) preserving total energy.", nil,
	{ |c|
		var totE = c.nodes.sum(_.energy).max(c.n * 0.20);
		var rawW = c.nodes.collect({ |n| exp(-0.55 * n.formRatio.min(8.0)) });
		var wSum = rawW.sum.max(0.001);
		c.n.do { |j|
			if(c.nodes[j].mods.amp <= 0.0) {
				c.nodes[j].energy = ((rawW[j] / wSum) * totE).clip(0.05, 1.25);
			};
		};
		~ergoSpawnVfx.value(\surgeStar, (nodes: c.topo[\partB], col: "#f59e0b", maxAge: 0.80));
		"Imprinted canonical Boltzmann energy hierarchy across " ++ c.n ++ " horizons.";
	});

~ergoRegSemSpec.value(122, \crsGlb, "CRS-GLB", "Global Crystallization", 3, "#b45309", true, 0.28, 0.050,
	"Consolidates 55% of working E_rot into permanent +M_irr across all N horizons.", nil,
	{ |c|
		c.n.do { |j|
			var nd   = c.nodes[j];
			var used = nd.energy * 0.55;
			nd.energy  = nd.energy - used;
			nd.irrMass = (nd.irrMass + (used * 0.42)).min(1.0);
		};
		~ergoSpawnVfx.value(\massCrystal, (nodes: (0 .. (c.n - 1)), col: "#f59e0b", maxAge: 1.00));
		"Crystallized working E_rot into permanent horizon mass M_irr across " ++ c.n ++ " nodes.";
	});

~ergoRegSemSpec.value(123, \hwkGlb, "HWK-GLB", "Global Hawking Ringdown", 6, "#7dd3fc", true, -0.32, 0.045,
	"Evaporates M_irr -> 0 across all N horizons in a stereo Hawking ringdown choir.", nil,
	{ |c|
		var nSnap = c.n;
		~ergoSpawnVfx.value(\hawkingJets, (nodes: (0 .. (nSnap - 1)), col: "#7dd3fc", maxAge: 1.20));
		Routine({
			var baseE2 = (~ergoState.fundMidi + 12).midicps;
			nSnap.do { |j|
				if(j < ~ergoLattice.nodes.size) {
					var nd = ~ergoLattice.nodes[j], m = nd.irrMass;
					nd.irrMass = 0.0;
					nd.energy  = (nd.energy + (m * 0.38)).min(1.20);
					if(~ergoPlaySealSynth.notNil) {
						~ergoPlaySealSynth.value(baseE2 * nd.formRatio * 1.5, 123 + j, 8, 1.5, nd.pan, 0.14);
					};
				};
				0.06.wait;
			};
		}).play(SystemClock);
		"Initiated global Hawking evaporation ringdown across " ++ nSnap ++ " horizons.";
	});

~ergoRegSemSpec.value(124, \pizSpk, "PIZ-SPK", "Piezoelectric Wrapping", 8, "#38bdf8", false, -0.18, 0.030,
	"4.5 tau crystal field on subgraph: every 2pi rotary phase wrap pings a high-Q harmonic.",
	{ |f| ndSafe.value(f).mods[\piezo] > 0.0 },
	{ |c|
		c.n.do { |j|
			if((j == c.fi) or: { ~ergoLattice.edges[c.fi][j] > 0.12 }) { c.nodes[j].mods[\piezo] = 4.5 };
		};
		"Armed 4.5 tau Piezoelectric 2pi-wrap crystal field around " ++ c.fn.name ++ ".";
	});

~ergoRegSemSpec.value(125, \lapTom, "LAP-TOM", "Eigenstate Tomography", 6, "#0284c7", true, -0.16, 0.025,
	"Logs full N-node Laplacian degree, Bloch winding & horizon state + radar tomography sweep.", nil,
	{ |c|
		var nSnap = c.n;
		"=== [LAP-TOM] VARIABLE-N EIGENSTATE & LAPLACIAN TOMOGRAPHY ===".postln;
		("  N=" ++ nSnap ++ " | Topo=" ++ c.topo[\id] ++ " | Graph=" ++ ~ergoLattice[\graphTopo] ++
		 " | Berry=" ++ ~ergoLattice[\berryFluxActive] ++ " | m=" ++ (~ergoLattice[\windingM] ? 0) ++
		 " | R=" ++ (~ergoLattice.orderR * 100).round(0.1) ++ "%").postln;
		nSnap.do { |j|
			var nd  = c.nodes[j];
			var deg = if(j < ~ergoLattice.edges.size) { ~ergoLattice.edges[j].sum.round(0.01) } { 0.0 };
			("  " ++ nd.name ++ " | deg=" ++ deg ++ " | phi=" ++ nd.phase.round(0.02) ++
			 " | E=" ++ nd.energy.round(0.02) ++ " | M_irr=" ++ nd.irrMass.round(0.02) ++
			 " | chi=" ++ nd.chi).postln;
		};
		~ergoSpawnVfx.value(\sonarSweep, (col: "#0284c7", maxAge: 1.15));
		Routine({
			var baseE2 = (~ergoState.fundMidi + 12).midicps;
			nSnap.do { |j|
				if(j < ~ergoLattice.nodes.size) {
					var nd = ~ergoLattice.nodes[j];
					if(~ergoPlaySealSynth.notNil) { ~ergoPlaySealSynth.value(baseE2 * nd.formRatio * 2.0, j, 6, 0.50, nd.pan, 0.11) };
				};
				0.045.wait;
			};
		}).play(SystemClock);
		"Executed N=" ++ nSnap ++ " Laplacian & Eigenstate Tomography (printed to Post window).";
	});

~ergoRegSemSpec.value(126, \wrtA, "WRT-A", "Write Boundary Reg A", 0, "#14b8a6", true, -0.10, 0.025,
	"Snapshots full live Variable-N state (N, phi, Omega, chi, r, E, w, M_irr, A_ij) into Reg A.",
	{ ~ergoLattice[\hologramA].notNil },
	{ |c|
		~ergoLattice[\hologramA] = snapshotState.value;
		~ergoSpawnVfx.value(\hologramTunnel, (slot: \A, isWrite: true, col: "#14b8a6", maxAge: 0.85));
		"Wrote holographic boundary snapshot (N = " ++ c.n ++ ") into Register A.";
	});

~ergoRegSemSpec.value(127, \wrtB, "WRT-B", "Write Boundary Reg B", 2, "#a855f7", true, 0.10, 0.025,
	"Snapshots full live Variable-N state (N, phi, Omega, chi, r, E, w, M_irr, A_ij) into Reg B.",
	{ ~ergoLattice[\hologramB].notNil },
	{ |c|
		~ergoLattice[\hologramB] = snapshotState.value;
		~ergoSpawnVfx.value(\hologramTunnel, (slot: \B, isWrite: true, col: "#a855f7", maxAge: 0.85));
		"Wrote holographic boundary snapshot (N = " ++ c.n ++ ") into Register B.";
	});

if(~ergoSyncPadBankGUI.notNil) { { ~ergoSyncPadBankGUI.value }.defer };

}.value;