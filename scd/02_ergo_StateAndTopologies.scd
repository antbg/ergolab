// =========================================================================
// 02_ergo_StateAndTopologies.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N DEQUE STATE & PARAMETRIC TOPOLOGIES
//
// Elastic Autopoiet Deque (N = 2..16, default N = 8):
//   - Front of Deque (index 0, Deck 1 PLAY/CUE)   : Low / Inner boundary
//   - Back of Deque  (index N-1, Deck 2 PLAY/CUE) : High / Outer boundary
//   - Daughter nodes nucleate via Lineage Bifurcation (inheriting parent
//     phase, chirality & position before C1-gliding into centered layout).
//   - All 4 Topologies (Bilayer, Hub & Spoke, Abrikosov Hex Crystal, Golden
//     Spiral) auto-center at (0,0), auto-zoom with N, and recompute intrinsic
//     cycleOrder, dyadMap, antipodeMap, mirrorMap, and paritySign.
// =========================================================================

(
var phrygianDegs, hexAxialCoords;
var buildTopologySpec, computeBerryForSpec, buildGraphForSpec, animateLayoutTransition;

~ergoMinNodes = 2;
~ergoMaxNodes = 16;

~ergoHexColor = { |hexStr, alpha = 1.0|
	var clean = hexStr.replace("#", "");
	var r = ("0x" ++ clean.copyRange(0, 1)).interpret / 255.0;
	var g = ("0x" ++ clean.copyRange(2, 3)).interpret / 255.0;
	var b = ("0x" ++ clean.copyRange(4, 5)).interpret / 255.0;
	Color(r, g, b, alpha);
};

// -------------------------------------------------------------------------
// 1. EXTENDED PHRYGIAN PITCH LADDER (4-OCTAVE JUST INTONATION) & NODE MAKER
// -------------------------------------------------------------------------
// 8-step double-octave cycle: steps 0..7 match canonical E2..D3 & E3..C4
phrygianDegs = [
	(note: "E", octOff: 0, ratio: 1.0,         str: "1/1",   spin: 0.55),
	(note: "F", octOff: 0, ratio: 16.0 / 15.0, str: "16/15", spin: 0.42),
	(note: "B", octOff: 0, ratio: 1.5,         str: "3/2",   spin: 0.62),
	(note: "D", octOff: 1, ratio: 7.0 / 4.0,   str: "7/4",   spin: 0.49),
	(note: "E", octOff: 1, ratio: 2.0,         str: "2/1",   spin: 0.46),
	(note: "F", octOff: 1, ratio: 32.0 / 15.0, str: "32/15", spin: 0.58),
	(note: "B", octOff: 1, ratio: 3.0,         str: "3/1",   spin: 0.52),
	(note: "C", octOff: 2, ratio: 16.0 / 5.0,  str: "16/5",  spin: 0.64)
];

~ergoPitchSpecForStep = { |step|
	var st       = step.round.asInteger.clip(-4, 11);
	var degIdx   = st.mod(8);
	var blockOct = (st / 8.0).floor.asInteger;
	var deg      = phrygianDegs[degIdx];
	var octNum   = (2 + (blockOct * 2) + deg[\octOff]).clip(0, 7);
	var ratio    = (deg[\ratio] * (4.0 ** blockOct)).clip(0.25, 16.0);
	var noteStr  = deg[\note] ++ octNum.asString;
	(
		step:     st,
		noteStr:  noteStr,
		ratio:    ratio,
		ratioStr: if(blockOct == 0) { deg[\str] } { ratio.round(0.01).asString },
		defSpin:  deg[\spin]
	);
};

// Keeps the active Deque's Phrygian pitch window centered around the canonical
// E2..C4 equator (within [-4..11] = E1..D5) so asymmetric push/pop conveyors
// (e.g. +Back coupled with -Front) can never drift into clipped high pitches.
~ergoNormalizeDequePitches = {
	if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil } and: { ~ergoLattice.nodes.size > 0 }) {
		var nodes      = ~ergoLattice.nodes;
		var n          = nodes.size;
		var splitIdx   = (n / 2.0).ceil.asInteger;
		var canonStart = 4 - splitIdx;
		var maxTilt    = if((n <= 3) or: { n >= 16 }) { 0 } { 1 };
		var minStart   = (canonStart - maxTilt).max(-4);
		var maxStart   = (canonStart + maxTilt).min(12 - n);
		var order      = Array.series(n, 0, 1).sort({ |a, b|
			var sa = nodes[a][\pitchStep] ? a;
			var sb = nodes[b][\pitchStep] ? b;
			if(sa == sb) { a < b } { sa < sb };
		});
		var rawStart   = nodes[order[0]][\pitchStep] ? canonStart;
		var startStep  = rawStart.clip(minStart, maxStart);

		order.do { |nodeIdx, rank|
			var nd      = nodes[nodeIdx];
			var tgtStep = startStep + rank;
			if(nd[\pitchStep] != tgtStep) {
				var ps      = ~ergoPitchSpecForStep.value(tgtStep);
				var hasProj = (nd.mods.notNil) and: { (nd.mods[\projection] ? 0.0) > 0.0 };
				var projMul = if(hasProj) {
					(nd.formRatio / (nd.baseRatio.max(0.0625))).clip(0.25, 4.0);
				} { 1.0 };
				nd[\pitchStep] = ps[\step];
				nd.baseRatio   = ps[\ratio];
				nd.formRatio   = (ps[\ratio] * projMul).clip(0.25, 16.0);
			};
		};
	};
};

~ergoRelabelNodes = {
	if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) {
		var n = ~ergoLattice.nodes.size;
		var splitIdx = (n / 2.0).ceil.asInteger;
		~ergoLattice.nodes.do { |nd, idx|
			var ps = ~ergoPitchSpecForStep.value(nd[\pitchStep] ? idx);
			nd.id           = idx;
			nd.row          = if(n == 1) { 1 } { if(idx < splitIdx) { 1 } { 0 } };
			nd[\shortLabel] = "N" ++ (idx + 1) ++ " " ++ ps[\noteStr];
			nd.name         = "N" ++ (idx + 1) ++ ": " ++ ps[\noteStr] ++ " (" ++ ps[\ratioStr] ++ ")";
		};
	};
};

~ergoMakeNode = { |idx, pitchStep, initX = 0.0, initY = 0.0, parentNode = nil|
	var ps   = ~ergoPitchSpecForStep.value(pitchStep);
	var phi0 = if(parentNode.notNil) { parentNode.phase } { (idx * 0.78539816) % 2pi };
	var chi0 = if(parentNode.notNil) { parentNode.chi }   { 1 };
	var e0   = if(parentNode.notNil) { (parentNode.energy * 0.65).clip(0.22, 0.72) } { (0.18 + ((idx % 8) * 0.08)) };
	(
		id:             idx,
		pitchStep:      ps[\step],
		shortLabel:     "N" ++ (idx + 1) ++ " " ++ ps[\noteStr],
		name:           "N" ++ (idx + 1) ++ ": " ++ ps[\noteStr] ++ " (" ++ ps[\ratioStr] ++ ")",
		x:              initX,
		y:              initY,
		pan:            (initX * 1.25).clip(-0.84, 0.84),
		row:            if(ps[\ratio] >= 1.95) { 0 } { 1 },
		baseRatio:      ps[\ratio],
		formRatio:      ps[\ratio],
		spinTarget:     ps[\defSpin],
		recoil:         0.0,
		effSpin:        ps[\defSpin],
		chi:            chi0,
		phase:          phi0,
		prevPhase:      phi0,
		outerGeoPhase:  (phi0 * 0.64) % 2pi,
		phaseLockDelta: 0.0,
		outerLockDelta: 0.0,
		satPhase:       0.0,
		mergePartner:   nil,
		synth:          nil,
		energy:         e0,
		thermalGlow:    e0.max(0.25),
		weight:         1.0,
		irrMass:        0.0,
		irrMassSmooth:  0.0,
		impulseHalo:    if(parentNode.notNil) { 0.02 } { 0.0 },
		slipProg:       0.0,
		slipDrop:       0.0,
		inEnergyBuf:    0.0,
		inPhaseBuf:     0.0,
		iceTargetNode:  idx,
		mods: (
			shell: 0.0, amp: 0.0, projection: 0.0, damping: 0.0, cloudKill: 0.0,
			gate: 0.0, armorBreak: 0.0, cloak: 0.0, pinned: 0.0, sleep: 0.0,
			iceStorm: 0.0, impulse: 0.0, impulseRecv: 0.0, rowLock: 0.0,
			repel: 0.0, balShield: 0.0, conjMir: 0.0, faraday: 0.0, impMatch: 0.0,
			gyro: 0.0, sinkDiode: 0.0, srcBeacon: 0.0, brittle: 0.0,
			satTimer: 0.0, piezo: 0.0, merger: 0.0, specTag: nil
		)
	);
};

// Centered Hexagonal Shell Coordinates (Shell 0 + Shell 1 + Shell 2 sorted by radius)
hexAxialCoords = [
	[0, 0],
	[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1],
	[1, 1], [-1, 2], [-2, 1], [-1, -1], [1, -2], [2, -1],
	[2, 0], [0, 2], [-2, 2], [-2, 0], [0, -2], [2, -2]
];

// -------------------------------------------------------------------------
// 2. PARAMETRIC VARIABLE-N TOPOLOGY & INTRINSIC DESCRIPTOR GENERATOR
// -------------------------------------------------------------------------
buildTopologySpec = { |topoIdx, nCount|
	var n        = nCount.clip(~ergoMinNodes, ~ergoMaxNodes).asInteger;
	var tIdx     = topoIdx.clip(0, 3).asInteger;
	var physXY   = Array.newClear(n);
	var gpuXY    = Array.newClear(n);
	var pans     = Array.newClear(n);
	var edges    = Array.fill(n, { FloatArray.fill(n, { 0.0 }) });
	var zoomSc   = (8.0 / n.max(3)).sqrt.clip(0.70, 1.28);
	var pyScale  = if(tIdx == 0) { 1.12 } { 1.00 };
	var isoMix   = if(tIdx == 0) { 0.0 }  { 1.0 };
	var splitIdx = (n / 2.0).ceil.asInteger;
	var partB    = (0 .. (splitIdx - 1));
	var partA    = if(splitIdx < n) { (splitIdx .. (n - 1)) } { [0] };
	var cycOrder, byX, leftHalf, leftSet, rightSet, bestDist, bPair;
	var mirrorMap, dyadMap, usedDyad, antipodeMap, paritySign, idSym, lblStr, descStr;

	switch(tIdx,
		// --- TOPO 0: ADAPTIVE CENTERED 2xM BILAYER ---
		0, {
			var nLow  = splitIdx;
			var nUp   = n - nLow;
			var cols  = nLow.max(nUp).max(1);
			var stepX = if(cols <= 1) { 0.0 } { (1.48 / (cols - 1)).min(0.44) };
			var rowY  = if(n <= 2) { 0.30 } { 0.34 };
			var bondR = (stepX.max(0.36) * 1.72).max(0.78);

			idSym   = \bilayer;
			lblStr  = "Topo: Bilayer (" ++ nUp ++ "+" ++ nLow ++ ")";
			descStr = "Centered Rectangular Bilayer (" ++ n ++ " autopoiets): Phrygian register split & Biot-Savart equator.";
			idSym = \bilayer;
			if(n == 2) {
				lblStr   = "Topo: Bilayer Dimer (2)";
				descStr  = "Horizontal Binary Dimer: Left/Right stereo Kerr pair (o  o) across central saddle.";
				physXY   = [[-0.34, 0.0], [0.34, 0.0]];
				gpuXY    = [[-0.48, 0.0], [0.48, 0.0]];
				pans     = [-0.44, 0.44];
				edges[0][1] = 0.68; edges[1][0] = 0.68;
				cycOrder = [0, 1];
			} {

				nLow.do { |c|
					var px = (c - ((nLow - 1) * 0.5)) * stepX;
					physXY[c] = [px, rowY.neg];
					gpuXY[c]  = [(px * 1.409).round(0.0001), (rowY.neg * 1.449).round(0.0001)];
					pans[c]   = (px * 1.12).clip(-0.84, 0.84);
				};
				nUp.do { |c|
					var idx = nLow + c;
					var px  = (c - ((nUp - 1) * 0.5)) * stepX;
					physXY[idx] = [px, rowY];
					gpuXY[idx]  = [(px * 1.409).round(0.0001), (rowY * 1.449).round(0.0001)];
					pans[idx]   = (px * 1.12).clip(-0.84, 0.84);
				};

				n.do { |i|
					n.do { |j|
						if(i != j) {
							var d = hypot(physXY[i][0] - physXY[j][0], physXY[i][1] - physXY[j][1]);
							edges[i][j] = if(d <= bondR) { ((bondR + 0.08 - d).max(0.14)) * 1.35 } { 0.0 };
						};
					};
				};
				cycOrder = (0 .. (nLow - 1)) ++ (if(nUp > 0) { ((n - 1) .. nLow) } { [] });
			};
		},
		// --- TOPO 1: CENTERED HUB & SPOKE (W_{N-1} PANOPTICON) ---
		1, {
			idSym   = \hubSpoke;
			lblStr  = "Topo: Hub & Spoke (W" ++ (n - 1) ++ ")";
			descStr = "Centered Kerr Panopticon: N1 hub at (0,0) + " ++ (n - 1) ++ " equidistant orbital spokes.";

			if(n == 2) {
				physXY = [[-0.32, 0.0], [0.32, 0.0]];
				gpuXY  = [[-0.44, 0.0], [0.44, 0.0]];
				pans   = [-0.42, 0.42];
				edges[0][1] = 0.68; edges[1][0] = 0.68;
				cycOrder = [0, 1];
			} {
				var nRim  = n - 1;
				var rPhys = (0.43 + ((n - 8).max(0) * 0.015)).clip(0.40, 0.55);
				var rGpu  = rPhys * 1.33;
				physXY[0] = [0.0, 0.0]; gpuXY[0] = [0.0, 0.0]; pans[0] = 0.0;

				nRim.do { |k|
					var idx = k + 1;
					var ang = (-0.5 * pi) + ((k * 2pi) / nRim);
					var cx  = ang.cos, sy = ang.sin;
					physXY[idx] = [cx * rPhys, sy * rPhys];
					gpuXY[idx]  = [(cx * rGpu).round(0.0001), (sy * rGpu).round(0.0001)];
					pans[idx]   = (cx * 0.80).clip(-0.84, 0.84);
				};
				nRim.do { |k|
					var a = k + 1, b = ((k + 1) % nRim) + 1;
					edges[0][a] = 0.60; edges[a][0] = 0.60;
					if(nRim >= 3) { edges[a][b] = 0.52; edges[b][a] = 0.52 };
				};
				cycOrder = (1 .. (n - 1)) ++ [0];
			};
		},

		// --- TOPO 2: CENTERED ABRIKOSOV HEXAGONAL SHELL CRYSTAL ---
		2, {
			var rawU = FloatArray.newClear(n), rawV = FloatArray.newClear(n);
			var meanU = 0.0, meanV = 0.0, maxR = 0.01, scalePhys;
			var targetR = (0.34 + (n.sqrt * 0.072)).clip(0.30, 0.62);

			idSym   = \abrikosov;
			lblStr  = "Topo: Abrikosov (" ++ n ++ ")";
			descStr = "Centered Hexagonal Abrikosov Crystal (" ++ n ++ " vortices): equilateral bonds & honeycomb cells.";

			n.do { |k|
				var qr = hexAxialCoords[k];
				var u  = qr[0] + (0.5 * qr[1]);
				var v  = qr[1] * (3.0.sqrt * 0.5);
				rawU[k] = u; rawV[k] = v;
				meanU = meanU + u; meanV = meanV + v;
			};
			meanU = meanU / n; meanV = meanV / n;
			n.do { |k|
				rawU[k] = rawU[k] - meanU;
				rawV[k] = rawV[k] - meanV;
				maxR = maxR.max(hypot(rawU[k], rawV[k]));
			};
			scalePhys = targetR / maxR.max(0.25);

			n.do { |i|
				var px = rawU[i] * scalePhys, py = rawV[i] * scalePhys;
				physXY[i] = [px, py];
				gpuXY[i]  = [(px * 1.38).round(0.0001), (py * 1.38).round(0.0001)];
				pans[i]   = (px * 1.42).clip(-0.84, 0.84);
			};
			n.do { |i|
				n.do { |j|
					if(i != j) {
						var dHex = hypot(rawU[i] - rawU[j], rawV[i] - rawV[j]);
						if(dHex <= 1.12) { edges[i][j] = 0.58 };
					};
				};
			};
			cycOrder = (0 .. (n - 1)).sort({ |a, b| atan2(physXY[a][1], physXY[a][0]) > atan2(physXY[b][1], physXY[b][0]) });
		},

		// --- TOPO 3: AUTO-ZOOMING PHYLLOTACTIC GOLDEN SPIRAL ---
		3, {
			var goldenAng  = 2pi * (2.0 - ((1.0 + 5.0.sqrt) * 0.5));
			var rawU       = FloatArray.newClear(n), rawV = FloatArray.newClear(n);
			var meanU      = 0.0, meanV = 0.0, maxR = 0.01, scalePhys;
			var targetSpan = (0.28 + (n.sqrt * 0.082)).clip(0.30, 0.62);
			var kNbrs      = (n - 1).min(3);

			idSym   = \phyllotaxis;
			lblStr  = "Topo: Golden Spiral (" ++ n ++ ")";
			descStr = "Centered Vogel Golden Spiral (" ++ n ++ " vortices): auto-zoomed Fibonacci parastichy mesh.";

			n.do { |k|
				var r = (k + 0.65).sqrt, ang = k * goldenAng;
				rawU[k] = r * ang.cos; rawV[k] = r * ang.sin;
				meanU = meanU + rawU[k]; meanV = meanV + rawV[k];
			};
			meanU = meanU / n; meanV = meanV / n;
			n.do { |k|
				rawU[k] = rawU[k] - meanU;
				rawV[k] = rawV[k] - meanV;
				maxR = maxR.max(hypot(rawU[k], rawV[k]));
			};
			scalePhys = targetSpan / maxR.max(0.25);

			n.do { |i|
				var px = rawU[i] * scalePhys, py = rawV[i] * scalePhys;
				physXY[i] = [px, py];
				gpuXY[i]  = [(px * 1.38).round(0.0001), (py * 1.38).round(0.0001)];
				pans[i]   = (px * 1.42).clip(-0.84, 0.84);
			};
			n.do { |i|
				var dists = (0 .. (n - 1)).reject(_ == i).sort({ |a, b|
					hypot(physXY[i][0] - physXY[a][0], physXY[i][1] - physXY[a][1]) <
					hypot(physXY[i][0] - physXY[b][0], physXY[i][1] - physXY[b][1])
				});
				kNbrs.do { |rank|
					var nbr = dists[rank];
					var d   = hypot(physXY[i][0] - physXY[nbr][0], physXY[i][1] - physXY[nbr][1]);
					var w   = ((0.76 - d).max(0.22)) * 1.12;
					edges[i][nbr] = edges[i][nbr].max(w);
					edges[nbr][i] = edges[nbr][i].max(w);
				};
			};
			cycOrder = (0 .. (n - 1)).sort({ |a, b| atan2(physXY[a][1], physXY[a][0]) > atan2(physXY[b][1], physXY[b][0]) });
		}
	);

	// Universal Intrinsic Geometric Descriptors for Any N in [2..16]
	byX      = (0 .. (n - 1)).sort({ |a, b| physXY[a][0] < physXY[b][0] });
	leftHalf = (n / 2.0).floor.asInteger.max(1);
	leftSet  = byX.copyRange(0, leftHalf - 1);
	rightSet = byX.copyRange(leftHalf, n - 1);

	bestDist = 1e9; bPair = [leftSet.last, rightSet.first];
	leftSet.do { |a|
		rightSet.do { |b|
			var d = hypot(physXY[a][0] - physXY[b][0], physXY[a][1] - physXY[b][1]);
			if(d < bestDist) { bestDist = d; bPair = [a, b] };
		};
	};

	mirrorMap   = Array.newClear(n);
	antipodeMap = Array.newClear(n);
	paritySign  = Array.newClear(n);
	n.do { |k|
		var a = cycOrder[k];
		var b = cycOrder[(k + (n / 2).floor.asInteger) % n];
		antipodeMap[a]   = b;
		paritySign[a]    = if(k.even) { 1 } { -1 };
		mirrorMap[byX[k]] = byX[n - 1 - k];
	};

	// Greedy Symmetric Geometric Dyad Matching
	dyadMap  = Array.newClear(n);
	usedDyad = IdentitySet.new;
	n.do { |i|
		if(usedDyad.includes(i).not) {
			var cands = (0 .. (n - 1)).reject({ |j| (j == i) or: { usedDyad.includes(j) } });
			if(cands.notEmpty) {
				var mate = cands.minItem({ |j|
					var dx = (physXY[i][0] - physXY[j][0]).abs;
					var dy = (physXY[i][1] - physXY[j][1]).abs;
					if(tIdx == 0) { (dx * 2.4) + dy } { hypot(dx, dy) };
				});
				dyadMap[i] = mate; dyadMap[mate] = i;
				usedDyad.add(i); usedDyad.add(mate);
			} {
				dyadMap[i] = antipodeMap[i];
			};
		};
	};

	(
		id:          idSym,
		nNodes:      n,
		label:       lblStr,
		desc:        descStr,
		physXY:      physXY,
		gpuXY:       gpuXY,
		pans:        pans,
		pyScale:     pyScale,
		isoMix:      isoMix,
		zoomScale:   zoomSc,
		edges:       edges,
		cycleOrder:  cycOrder,
		partA:       partA,
		partB:       partB,
		leftSet:     leftSet,
		rightSet:    rightSet,
		bridgePairs: [bPair],
		mirrorMap:   mirrorMap,
		dyadMap:     dyadMap,
		antipodeMap: antipodeMap,
		paritySign:  paritySign
	);
};
~ergoBuildTopologySpec = buildTopologySpec;

// Cache current 4 topologies for active N (updated whenever N changes)
~ergoRefreshTopologiesForN = { |nCount|
	var n = (nCount ? (~ergoLattice.notNil.if({ ~ergoLattice.nodes.size }, { 8 }))).clip(~ergoMinNodes, ~ergoMaxNodes);
	~ergoTopologies = Array.fill(4, { |tIdx| buildTopologySpec.value(tIdx, n) });
	~ergoTopologies;
};

~ergoCurrentTopoSpec = {
	var tIdx = (~ergoState[\activeTopology] ? 0).clip(0, 3);
	var nNow = if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) { ~ergoLattice.nodes.size } { 8 };
	if(~ergoTopologies.isNil or: { (~ergoTopologies[tIdx][\nNodes] ? 0) != nNow }) {
		~ergoRefreshTopologiesForN.value(nNow);
	};
	~ergoTopologies[tIdx];
};

~ergoCrossesEquatorialSeam = { |i, j|
	var nNow = ~ergoLattice.nodes.size;
	if((i >= nNow) or: { j >= nNow }) {
		false;
	} {
		var tIdx = (~ergoState[\activeTopology] ? 0).clip(0, 3);
		if((tIdx == 1) and: { nNow >= 3 }) {
			(i == 0) != (j == 0);
		} {
			(~ergoLattice.nodes[i].row) != (~ergoLattice.nodes[j].row);
		};
	};
};

~ergoCrossesMeridionalSeam = { |i, j|
	var left = ~ergoCurrentTopoSpec.value[\leftSet];
	left.includes(i) != left.includes(j);
};

// -------------------------------------------------------------------------
// 3. VARIABLE-N GRAPH & BERRY GAUGE MATRIX CONSTRUCTORS
// -------------------------------------------------------------------------
computeBerryForSpec = { |spec, dirSign = 1.0|
	var n   = spec[\nNodes];
	var ga  = Array.fill(n, { FloatArray.fill(n, { 0.0 }) });
	var cyc = spec[\cycleOrder];
	var dyd = spec[\dyadMap];
	n.do { |k|
		var a = cyc[k], b = cyc[(k + 1) % n];
		ga[a][b] = 0.5 * pi * dirSign;
		ga[b][a] = -0.5 * pi * dirSign;
	};
	n.do { |a|
		var b = dyd[a];
		if(a < b) {
			ga[a][b] = 0.5 * pi * dirSign;
			ga[b][a] = -0.5 * pi * dirSign;
		};
	};
	ga;
};

~ergoComputeBerryMatrix = { |tIdx = nil|
	var spec = if(tIdx.notNil) {
		buildTopologySpec.value(tIdx, ~ergoLattice.nodes.size);
	} {
		~ergoCurrentTopoSpec.value;
	};
	var sgn = if(~ergoLattice[\dirReversed] ? false) { -1.0 } { 1.0 };
	computeBerryForSpec.value(spec, sgn);
};

buildGraphForSpec = { |spec, modeSym|
	var n   = spec[\nNodes];
	var mat = Array.fill(n, { FloatArray.fill(n, { 0.0 }) });
	var cyc = spec[\cycleOrder];
	switch(modeSym,
		\native, { mat = spec[\edges].collect(_.copy) },
		\c8Ring, {
			n.do { |k|
				var a = cyc[k], b = cyc[(k + 1) % n];
				mat[a][b] = 0.68; mat[b][a] = 0.68;
			};
		},
		\dirCyc, {
			var rev = ~ergoLattice[\dirReversed] ? false;
			n.do { |k|
				var a = cyc[k], b = cyc[(k + 1) % n];
				if(rev) { mat[b][a] = 0.82 } { mat[a][b] = 0.82 };
			};
		},
		\k44Bip, {
			spec[\partA].do { |u|
				spec[\partB].do { |v| if(u != v) { mat[u][v] = 0.48; mat[v][u] = 0.48 } };
			};
		},
		\chimK4, {
			spec[\leftSet].do  { |a| spec[\leftSet].do  { |b| if(a != b) { mat[a][b] = 0.72 } } };
			spec[\rightSet].do { |a| spec[\rightSet].do { |b| if(a != b) { mat[a][b] = 0.72 } } };
			spec[\bridgePairs].do { |pair|
				mat[pair[0]][pair[1]] = 0.14; mat[pair[1]][pair[0]] = 0.14;
			};
		},
		\k17Star, {
			var hub = (~ergoLattice[\starHub] ? (~ergoLattice.focusNode ? 0)).clip(0, n - 1);
			n.do { |j| if(j != hub) { mat[hub][j] = 0.72; mat[j][hub] = 0.72 } };
		},
		\antXbr, {
			var anti = spec[\antipodeMap];
			n.do { |a| var b = anti[a]; if(a != b) { mat[a][b] = 0.88; mat[b][a] = 0.88 } };
		},
		\k8Mean, {
			var wMean = (2.4 / (n - 1).max(1)).clip(0.18, 0.68);
			n.do { |a| n.do { |b| if(a != b) { mat[a][b] = wMean } } };
		},
		\wormhole, {
			var kLinks = (n - 1).min(3);
			if(~ergoLattice.notNil and: { ~ergoLattice[\wormholeEdges].notNil } and: { ~ergoLattice[\wormholeEdges].size == n }) {
				mat = ~ergoLattice[\wormholeEdges].collect(_.copy);
			} {
				n.do { |i|
					var cands = (0 .. (n - 1)).reject(_ == i).scramble;
					kLinks.do { |k| mat[i][cands[k]] = rrand(0.45, 0.95) };
				};
				if(~ergoLattice.notNil) { ~ergoLattice[\wormholeEdges] = mat.collect(_.copy) };
			};
		},
		{ mat = spec[\edges].collect(_.copy) }
	);

	if(~ergoLattice.notNil and: { (~ergoLattice[\dyadTimer] ? 0.0) > 0.0 }) {
		var df   = (~ergoLattice[\dyadFocus] ? 0).clip(0, n - 1);
		var mate = spec[\dyadMap][df];
		if(mate != df) { mat[df][mate] = 0.95; mat[mate][df] = 0.95 };
	};
	mat;
};

~ergoApplyGraphMode = { |modeSym, regenerateWormhole = false|
	var spec = ~ergoCurrentTopoSpec.value;
	var n    = spec[\nNodes];
	if((modeSym == \wormhole) and: { regenerateWormhole or: { ~ergoLattice[\wormholeEdges].isNil } or: { ~ergoLattice[\wormholeEdges].size != n } }) {
		var wMat = Array.fill(n, { FloatArray.fill(n, { 0.0 }) });
		var kLinks = (n - 1).min(3);
		n.do { |i|
			var cands = (0 .. (n - 1)).reject(_ == i).scramble;
			kLinks.do { |k| wMat[i][cands[k]] = rrand(0.45, 0.95) };
		};
		~ergoLattice[\wormholeEdges] = wMat;
	};
	~ergoLattice[\graphTopo] = modeSym;
	~ergoLattice.nativeEdges = spec[\edges].collect(_.copy);
	~ergoLattice.edges       = buildGraphForSpec.value(spec, modeSym);
	~ergoLattice.rewired     = (modeSym != \native);
};

// -------------------------------------------------------------------------
// 4. CANONICAL ~ergoState, ~ergoLattice DEQUE & FOCUS-WINDOWED FADER SPECS
// -------------------------------------------------------------------------
~ergoRefreshTopologiesForN.value(8);
~ergoShiftMask = 0;

~ergoFaderSpecs = [
	(key: \spin_0, title: "N1 E2",  hw: "D1 TRIM",    col: "#34d399", lo: 0.05, hi: 1.00, def: 0.55, bipolar: false, stepped: false, nodeIdx: 0),
	(key: \spin_1, title: "N2 F2",  hw: "D1 HI",      col: "#84cc16", lo: 0.05, hi: 1.00, def: 0.42, bipolar: false, stepped: false, nodeIdx: 1),
	(key: \spin_2, title: "N3 B2",  hw: "D1 MID",     col: "#eab308", lo: 0.05, hi: 1.00, def: 0.62, bipolar: false, stepped: false, nodeIdx: 2),
	(key: \spin_3, title: "N4 D3",  hw: "D1 LOW",     col: "#f59e0b", lo: 0.05, hi: 1.00, def: 0.49, bipolar: false, stepped: false, nodeIdx: 3),
	(key: \spin_4, title: "N5 E3",  hw: "D2 TRIM",    col: "#2dd4bf", lo: 0.05, hi: 1.00, def: 0.46, bipolar: false, stepped: false, nodeIdx: 4),
	(key: \spin_5, title: "N6 F3",  hw: "D2 HI",      col: "#38bdf8", lo: 0.05, hi: 1.00, def: 0.58, bipolar: false, stepped: false, nodeIdx: 5),
	(key: \spin_6, title: "N7 B3",  hw: "D2 MID",     col: "#60a5fa", lo: 0.05, hi: 1.00, def: 0.52, bipolar: false, stepped: false, nodeIdx: 6),
	(key: \spin_7, title: "N8 C4",  hw: "D2 LOW",     col: "#818cf8", lo: 0.05, hi: 1.00, def: 0.64, bipolar: false, stepped: false, nodeIdx: 7),
	(key: \accretion,   title: "INFLOW",    hw: "TEMPO 1",    col: "#4ade80", lo: 0.10, hi: 1.20, def: 0.54, bipolar: false, stepped: false),
	(key: \coupling,    title: "STIFFNESS", hw: "CFX1",       col: "#22d3ee", lo: 0.08, hi: 1.00, def: 0.56, bipolar: false, stepped: false),
	(key: \torsion,     title: "TORSION",   hw: "R-JOG/CFX2", col: "#fb923c", lo: -1.0, hi: 1.00, def: 0.00, bipolar: true,  stepped: false),
	(key: \upperGain,   title: "UPPER REG", hw: "CH1 FDR",    col: "#34d399", lo: 0.00, hi: 1.30, def: 0.88, bipolar: false, stepped: false),
	(key: \lowerGain,   title: "LOWER REG", hw: "CH2 FDR",    col: "#10b981", lo: 0.00, hi: 1.30, def: 0.94, bipolar: false, stepped: false),
	(key: \solitonGain, title: "SOLITON",   hw: "TEMPO 2",    col: "#38bdf8", lo: 0.00, hi: 1.25, def: 0.52, bipolar: false, stepped: false),
	(key: \cavernGain,  title: "CAVERN",    col: "#c084fc",   hw: "XFADER",  lo: 0.00, hi: 1.00, def: 0.34, bipolar: false, stepped: false),
	(key: \focusSelect, title: "FOCUS",     hw: "BROWSE",     col: "#2dd4bf", lo: 0.00, hi: 7.00, def: 0.00, bipolar: false, stepped: true)
];

~ergoVfxPool = List.new;
~ergoSpawnVfx = { |kind, props|
	var ev = props ? ();
	ev[\kind]   = kind;
	ev[\age]    = 0.0;
	ev[\maxAge] = ev[\maxAge] ? 1.15;
	if(~ergoVfxPool.size >= 56) { ~ergoVfxPool.removeAt(0) };
	~ergoVfxPool.add(ev);
};

~ergoState = (
	fundMidi:       28,
	accretion:      0.54,
	coupling:       0.56,
	torsion:        0.00,
	upperGain:      0.88,
	lowerGain:      0.94,
	solitonGain:    0.52,
	cavernGain:     0.34,
	focusSelect:    0,
	activeRegime:   0,
	activeTopology: 0,
	shaderHue:      0.0,
	radarIsoMix:    0.0,
	radarZoomScale: 1.0,
	gpuZoomNorm:    0.5,
	gpuUserZoom:    1.0,
	radarZoomNorm:  0.5,
	radarUserZoom:  1.0,
	padBank:        0,
	padBankLatch:   false,
	d1Mode:         0,
	d2Mode:         0,
	d1HwOct:        0,
	d2HwOct:        0,
	d1GuiLock:      false,
	d2GuiLock:      false,
	spins:          Array.fill(8, { |i| ~ergoPitchSpecForStep.value(i)[\defSpin] })
);

~ergoLattice = (
	focusNode:        0,
	orderR:           0.62,
	windingM:         0,
	windingCoh:       0.0,
	meanPhase:        0.0,
	tripSec:          4.4,
	cSpeed:           1.21,
	overclockTimer:   0.0,
	adiabaticTimer:   0.0,
	firewallTimer:    0.0,
	globalRepelTimer: 0.0,
	hebbianTimer:     0.0,
	antiHebbTimer:    0.0,
	dyadFocus:        nil,
	dyadTimer:        0.0,
	meridionalTimer:  0.0,
	dilationTimer:    0.0,
	newtonTimer:      0.0,
	quadratureTimer:  0.0,
	pktSuspendTimer:  0.0,
	fdnFlushTimer:    0.0,
	cipherTimer:      0.0,
	specMode:         \none,
	specModeTimer:    0.0,
	graphTopo:        \native,
	dirReversed:      false,
	starHub:          0,
	wormholeEdges:    nil,
	berryFluxActive:  false,
	gaugeAlpha:       Array.fill(8, { FloatArray.fill(8, { 0.0 }) }),
	hologramA:        nil,
	hologramB:        nil,
	rewired:          false,
	subRms:           0.0,
	midRms:           0.0,
	cavernRms:        0.0,
	hudTitle:         "ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N AUTOPOIET DEQUE",
	hudDetail:        "Deck 1 PLAY/CUE = Front (+/- Low/Inner) • Deck 2 PLAY/CUE = Back (+/- High/Outer).",
	hudColor:         "#2dd4bf",
	midiLabel:        "MIDI: Scanning...",
	lastWave:         (x: 0.0, y: 0.0, age: 2.0, color: "#2dd4bf", isGlobal: false, palBias: 0.0, shearBoost: 0.028),
	solitons:         List.new,
	nativeEdges:      ~ergoTopologies[0][\edges].collect(_.copy),
	edges:            ~ergoTopologies[0][\edges].collect(_.copy),
	nodes:            List.newFrom(Array.fill(8, { |i|
		var xy = ~ergoTopologies[0][\physXY][i];
		var nd = ~ergoMakeNode.value(i, i, xy[0], xy[1], nil);
		nd.pan = ~ergoTopologies[0][\pans][i];
		nd;
	}))
);
~ergoRelabelNodes.value;

~ergoSyncFaderSpecs = {
	if(~ergoLattice.notNil and: { ~ergoState.notNil }) {
		var nodes  = ~ergoLattice.nodes;
		var n      = nodes.size;
		var fIdx   = (~ergoLattice.focusNode ? 0).clip(0, (n - 1).max(0));
		var maxOff = (n - 8).max(0);
		var curOff = (~ergoState[\faderWinOff] ? 0).clip(0, maxOff);
		var winOff = if(fIdx < curOff) {
			fIdx;
		} {
			if(fIdx > (curOff + 7)) { (fIdx - 7).clip(0, maxOff) } { curOff };
		};

		~ergoState[\faderWinOff] = winOff;
		~ergoState.spins = nodes.collect({ |nd| nd.spinTarget }).asArray;
		~ergoFaderSpecs[15][\hi] = (n - 1).max(1).asFloat;

		8.do { |slot|
			var sp = ~ergoFaderSpecs[slot];
			var ni = winOff + slot;
			if(ni < n) {
				var ps = ~ergoPitchSpecForStep.value(nodes[ni][\pitchStep] ? ni);
				sp[\nodeIdx] = ni;
				sp[\title]   = nodes[ni][\shortLabel];
				sp[\def]     = ps[\defSpin];
			} {
				sp[\nodeIdx] = nil;
				sp[\title]   = "— OFF —";
			};
		};
	};
};
~ergoSyncFaderSpecs.value;

// -------------------------------------------------------------------------
// 5. CONTROLLERS, C1 TRANSITION GLIDE & ELASTIC DEQUE PUSH / POP MUTATORS
// -------------------------------------------------------------------------
~ergoLog = { |title, colHex, detail|
	~ergoLattice.hudTitle  = title;
	~ergoLattice.hudColor  = colHex;
	~ergoLattice.hudDetail = detail;
	("[ERGO] " ++ title ++ " — " ++ detail).postln;
};

~ergoSetFocusNode = { |idx|
	var n       = ~ergoLattice.nodes.size.max(1);
	var wrapped = (idx.round.asInteger).mod(n);
	~ergoLattice.focusNode = wrapped;
	~ergoState.focusSelect = wrapped;
	~ergoSyncFaderSpecs.value;
	if(~ergoSyncPadLeds.notNil) { ~ergoSyncPadLeds.value(false) };
};

~ergoNudgeFocusSpin = { |delta|
	if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil } and: { ~ergoLattice.nodes.size > 0 }) {
		var nodes   = ~ergoLattice.nodes;
		var n       = nodes.size;
		var fIdx    = (~ergoLattice.focusNode ? 0).clip(0, n - 1);
		var nd      = nodes[fIdx];
		var newSpin = ((nd.spinTarget ? 0.5) + delta).clip(0.05, 1.00);
		nd.spinTarget = newSpin;
		~ergoSyncFaderSpecs.value;
		if(~ergoPushAudioBundle.notNil) { ~ergoPushAudioBundle.value };
		newSpin;
	};
};

~ergoSetShaderHue = { |normTurns|
	if(~ergoState.notNil) {
		var h = (normTurns ? 0.0) % 1.0;
		if(h < 0.0) { h = h + 1.0 };
		if((h < 0.0015) or: { h > 0.9985 }) { h = 0.0 };
		~ergoState[\shaderHue] = h;
		if(~ergoSyncShadeGUI.notNil) { { ~ergoSyncShadeGUI.value }.defer };
		h;
	};
};

~ergoNudgeShaderHue = { |deltaTurns|
	var cur = if(~ergoState.notNil) { ~ergoState[\shaderHue] ? 0.0 } { 0.0 };
	~ergoSetShaderHue.value(cur + deltaTurns);
};

~ergoSetGpuZoomNorm = { |normVal, snapDetent = false|
	if(~ergoState.notNil) {
		var nClp = (normVal ? 0.5).clip(0.0, 1.0);
		if(snapDetent and: { (nClp - 0.5).abs < 0.026 }) { nClp = 0.5 };
		~ergoState[\gpuZoomNorm] = nClp;
		~ergoState[\gpuUserZoom] = 1.82.pow((nClp - 0.5) * 2.0);
		if(~ergoSyncZoomGUI.notNil) { { ~ergoSyncZoomGUI.value }.defer };
		~ergoState[\gpuUserZoom];
	};
};

~ergoSetRadarZoomNorm = { |normVal, snapDetent = false|
	if(~ergoState.notNil) {
		var nClp = (normVal ? 0.5).clip(0.0, 1.0);
		if(snapDetent and: { (nClp - 0.5).abs < 0.026 }) { nClp = 0.5 };
		~ergoState[\radarZoomNorm] = nClp;
		~ergoState[\radarUserZoom] = 1.82.pow((nClp - 0.5) * 2.0);
		if(~ergoSyncZoomGUI.notNil) { { ~ergoSyncZoomGUI.value }.defer };
		~ergoState[\radarUserZoom];
	};
};

~ergoSetGpuRegime = { |rIdx|
	var wrapped = (rIdx.round.asInteger).mod(4);
	var names   = [
		"1: Ergospheric Lattice",
		"2: Cymatic Phased Array",
		"3A: Wormhole (Quasi-Static c=inf)",
		"3B: Wormhole (Causally Retarded)"
	];
	~ergoState.activeRegime = wrapped;
	if(~ergoSetScintRegime.notNil) { ~ergoSetScintRegime.value(wrapped) };
	if(~ergoSyncRegimeGUI.notNil)  { { ~ergoSyncRegimeGUI.value }.defer };
	~ergoLog.value("GPU Regime -> " ++ names[wrapped], "#14b8a6", "Switched continuous wavefield shader regime.");
};

~ergoSetStudioParam = { |key, rawVal|
	var spec = ~ergoFaderSpecs.detect({ |sp| sp.key == key });
	if(spec.notNil) {
		var val = rawVal.clip(spec.lo, spec.hi);
		if(spec.stepped) { val = val.round };
		if(key.asString.beginsWith("spin_")) {
			if(spec.nodeIdx.notNil and: { spec.nodeIdx < ~ergoLattice.nodes.size }) {
				var ni = spec.nodeIdx;
				~ergoLattice.nodes[ni].spinTarget = val;
				~ergoState.spins[ni] = val;
				~ergoSetFocusNode.value(ni);
			};
		} {
			~ergoState[key] = val;
			if(key == \focusSelect) { ~ergoSetFocusNode.value(val) };
		};
		if(~ergoPushAudioBundle.notNil) { ~ergoPushAudioBundle.value };
	};
};

animateLayoutTransition = { |targetTopoIdx, durSec = 0.34|
	var idx      = targetTopoIdx.round.asInteger.mod(4);
	var n        = ~ergoLattice.nodes.size;
	var spec     = (~ergoRefreshTopologiesForN.value(n))[idx];
	var gMode    = ~ergoLattice[\graphTopo] ? \native;
	var startX   = Array.fill(n, { |i| ~ergoLattice.nodes[i].x });
	var startY   = Array.fill(n, { |i| ~ergoLattice.nodes[i].y });
	var startPan = Array.fill(n, { |i| ~ergoLattice.nodes[i].pan });
	var startMix = ~ergoState[\radarIsoMix] ? 0.0;
	var startZm  = ~ergoState[\radarZoomScale] ? 1.0;
	var endMix   = spec[\isoMix];
	var endZm    = spec[\zoomScale];
	var endEdg   = buildGraphForSpec.value(spec, gMode);
	var endGau   = if(~ergoLattice[\berryFluxActive]) {
		computeBerryForSpec.value(spec, if(~ergoLattice[\dirReversed]) { -1.0 } { 1.0 });
	} {
		Array.fill(n, { FloatArray.fill(n, { 0.0 }) });
	};
	var startEdg = Array.fill(n, { |i|
		FloatArray.fill(n, { |j|
			if((i < ~ergoLattice.edges.size) and: { j < ~ergoLattice.edges[i].size }) {
				~ergoLattice.edges[i][j];
			} { 0.0 };
		});
	});

	if(~ergoTopoMorphRoutine.notNil) { ~ergoTopoMorphRoutine.stop; ~ergoTopoMorphRoutine = nil };

	~ergoState[\activeTopology] = idx;
	~ergoLattice.nativeEdges    = spec[\edges].collect(_.copy);
	~ergoLattice.edges          = startEdg.collect(_.copy);
	~ergoLattice[\gaugeAlpha]   = endGau;
	~ergoLattice.rewired        = (gMode != \native);

	if(~ergoSetScintTopology.notNil) { ~ergoSetScintTopology.value(idx) };
	if(~ergoSyncTopoGUI.notNil)      { { ~ergoSyncTopoGUI.value }.defer };

	~ergoTopoMorphRoutine = Routine({
		var steps = 20;
		steps.do { |k|
			var u    = (k + 1) / steps;
			var ease = 0.5 - (0.5 * (pi * u).cos);
			~ergoState[\radarIsoMix]    = startMix + ((endMix - startMix) * ease);
			~ergoState[\radarZoomScale] = startZm  + ((endZm  - startZm)  * ease);
			if(~ergoLattice.nodes.size == n) {
				n.do { |i|
					var nd = ~ergoLattice.nodes[i];
					nd.x   = startX[i]   + ((spec[\physXY][i][0] - startX[i])   * ease);
					nd.y   = startY[i]   + ((spec[\physXY][i][1] - startY[i])   * ease);
					nd.pan = startPan[i] + ((spec[\pans][i]      - startPan[i]) * ease);
					n.do { |j|
						~ergoLattice.edges[i][j] = startEdg[i][j] + ((endEdg[i][j] - startEdg[i][j]) * ease);
					};
				};
			};
			(durSec / steps).wait;
		};
		~ergoTopoMorphRoutine = nil;
	}).play(SystemClock);

	spec;
};

~ergoApplyTopologyAdjacency = {
	var spec = ~ergoCurrentTopoSpec.value;
	var n    = spec[\nNodes];
	~ergoLattice[\dirReversed]  = false;
	~ergoState[\radarIsoMix]    = spec[\isoMix];
	~ergoState[\radarZoomScale] = spec[\zoomScale];
	~ergoApplyGraphMode.value(\native, false);
	n.do { |i|
		var nd = ~ergoLattice.nodes[i];
		nd.x   = spec[\physXY][i][0];
		nd.y   = spec[\physXY][i][1];
		nd.pan = spec[\pans][i];
	};
};

~ergoSetTopology = { |targetIdx|
	var spec = animateLayoutTransition.value(targetIdx, 0.38);
	~ergoLog.value(spec[\label] ++ " [" ++ (~ergoLattice[\graphTopo] ? \native).asString ++ "]", "#38bdf8", spec[\desc]);
};

// Push +1 Autopoiet onto Front (\front, Deck 1 PLAY) or Back (\back, Deck 2 PLAY)
~ergoPushDeque = { |side = \back|
	var nodes = ~ergoLattice.nodes;
	var nOld  = nodes.size;
	if(nOld >= ~ergoMaxNodes) {
		~ergoLog.value("Deque Ceiling Reached (N = " ++ nOld ++ ")", "#f59e0b", "Maximum " ++ ~ergoMaxNodes ++ " coupled autopoiets active.");
	} {
		var isFront = (side == \front);
		var parent  = if(isFront) { nodes.first } { nodes.last };
		var minStep = nodes.collect({ |nd, k| nd[\pitchStep] ? k }).minItem;
		var maxStep = nodes.collect({ |nd, k| nd[\pitchStep] ? k }).maxItem;
		var newStep = if(isFront) { minStep - 1 } { maxStep + 1 };
		var newNode = ~ergoMakeNode.value(if(isFront) { 0 } { nOld }, newStep, parent.x, parent.y, parent);
		var baseE2  = (~ergoState.fundMidi + 12).midicps;

		if(isFront) {
			nodes.addFirst(newNode);
			~ergoLattice.solitons.do { |sol| sol.from = sol.from + 1; sol.to = sol.to + 1 };
			~ergoLattice.focusNode  = (~ergoLattice.focusNode + 1).clip(0, nodes.size - 1);
			~ergoLattice[\starHub]  = ((~ergoLattice[\starHub] ? 0) + 1).clip(0, nodes.size - 1);
			if(~ergoLattice[\dyadFocus].notNil) { ~ergoLattice[\dyadFocus] = ~ergoLattice[\dyadFocus] + 1 };
			nodes.do { |nd, k|
				if((k > 0) and: { nd[\mergePartner].notNil }) { nd[\mergePartner] = nd[\mergePartner] + 1 };
				nd.iceTargetNode = (nd.iceTargetNode + 1).clip(0, nodes.size - 1);
			};
		} {
			nodes.add(newNode);
		};

		~ergoNormalizeDequePitches.value;
		~ergoRelabelNodes.value;
		if(~ergoSpawnNodeSynth.notNil)    { ~ergoSpawnNodeSynth.value(newNode) };
		if(~ergoSyncAllNodeSynths.notNil) { ~ergoSyncAllNodeSynths.value };
		if((~ergoLattice[\graphTopo] ? \native) == \wormhole) { ~ergoLattice[\wormholeEdges] = nil };
		animateLayoutTransition.value(~ergoState[\activeTopology] ? 0, 0.32);
		~ergoSyncFaderSpecs.value;

		if(~ergoPlaySealSynth.notNil) {
			~ergoPlaySealSynth.value(baseE2 * newNode.formRatio, nodes.size, 4, 0.85, newNode.pan, 0.18);
		};
		~ergoSpawnVfx.value(\vitalityWave, (nodes: [newNode.id], col: if(isFront) { "#34d399" } { "#38bdf8" }, maxAge: 0.75));
		if(~ergoSyncDequeGUI.notNil) { { ~ergoSyncDequeGUI.value }.defer };
		~ergoLog.value(
			"Deque " ++ (if(isFront) { "Push Front" } { "Push Back" }) ++ " -> N = " ++ nodes.size,
			if(isFront) { "#34d399" } { "#38bdf8" },
			"Bifurcated " ++ newNode.name ++ " from " ++ parent[\shortLabel] ++ " (centered & re-coupled)."
		);
	};
};

// Pop -1 Autopoiet from Front (\front, Deck 1 CUE) or Back (\back, Deck 2 CUE)
~ergoPopDeque = { |side = \back|
	var nodes = ~ergoLattice.nodes;
	var nOld  = nodes.size;
	if(nOld <= ~ergoMinNodes) {
		~ergoLog.value("Deque Floor Reached (N = " ++ nOld ++ ")", "#f59e0b", "Minimum " ++ ~ergoMinNodes ++ " coupled autopoiets required.");
	} {
		var isFront = (side == \front);
		var remIdx  = if(isFront) { 0 } { nOld - 1 };
		var removed = if(isFront) { nodes.removeAt(0) } { nodes.pop };
		var nNew    = nodes.size;
		var baseE2  = (~ergoState.fundMidi + 12).midicps;

		~ergoSpawnVfx.value(\medAnnihilate, (pts: [[removed.x, removed.y]], col: "#fb7185", maxAge: 0.75));
		if(~ergoReleaseNodeSynth.notNil) { ~ergoReleaseNodeSynth.value(removed) };

		(~ergoLattice.solitons.size - 1).forBy(0, -1, { |si|
			var sol = ~ergoLattice.solitons[si];
			if((sol.from == remIdx) or: { sol.to == remIdx }) {
				~ergoLattice.solitons.removeAt(si);
			} {
				if(isFront) { sol.from = sol.from - 1; sol.to = sol.to - 1 };
			};
		});

		if(isFront) {
			~ergoLattice.focusNode = (~ergoLattice.focusNode - 1).clip(0, nNew - 1);
			~ergoLattice[\starHub] = ((~ergoLattice[\starHub] ? 0) - 1).clip(0, nNew - 1);
			if(~ergoLattice[\dyadFocus].notNil) {
				~ergoLattice[\dyadFocus] = if(~ergoLattice[\dyadFocus] == 0) { nil } { ~ergoLattice[\dyadFocus] - 1 };
			};
		} {
			~ergoLattice.focusNode = ~ergoLattice.focusNode.clip(0, nNew - 1);
			~ergoLattice[\starHub] = (~ergoLattice[\starHub] ? 0).clip(0, nNew - 1);
			if(~ergoLattice[\dyadFocus] == remIdx) { ~ergoLattice[\dyadFocus] = nil };
		};
		~ergoState.focusSelect = ~ergoLattice.focusNode;

		nodes.do { |nd|
			if(nd[\mergePartner].notNil) {
				if(nd[\mergePartner] == remIdx) {
					nd[\mergePartner] = nil; nd.mods[\merger] = 0.0;
				} {
					if(isFront) { nd[\mergePartner] = nd[\mergePartner] - 1 };
				};
			};
			nd.iceTargetNode = (if(isFront) { nd.iceTargetNode - 1 } { nd.iceTargetNode }).clip(0, nNew - 1);
		};

		~ergoNormalizeDequePitches.value;
		~ergoRelabelNodes.value;
		if(~ergoSyncAllNodeSynths.notNil) { ~ergoSyncAllNodeSynths.value };
		if((~ergoLattice[\graphTopo] ? \native) == \wormhole) { ~ergoLattice[\wormholeEdges] = nil };
		animateLayoutTransition.value(~ergoState[\activeTopology] ? 0, 0.32);
		~ergoSyncFaderSpecs.value;

		if(~ergoPlaySealSynth.notNil) {
			~ergoPlaySealSynth.value(baseE2 * removed.formRatio, nNew, 6, 0.75, removed.pan, 0.15);
		};
		if(~ergoSyncDequeGUI.notNil) { { ~ergoSyncDequeGUI.value }.defer };
		~ergoLog.value(
			"Deque " ++ (if(isFront) { "Pop Front" } { "Pop Back" }) ++ " -> N = " ++ nNew,
			"#fb7185",
			"Evaporated " ++ removed[\shortLabel] ++ " & re-centered remaining " ++ nNew ++ " autopoiets."
		);
	};
};

// Reset Deque to Canonical N = 8 (Steps 0..7, SHIFT + CUE or GUI Reset)
~ergoResetDequeTo8 = {
	var oldNodes = ~ergoLattice.nodes.copy;
	oldNodes.do { |nd| if(~ergoReleaseNodeSynth.notNil) { ~ergoReleaseNodeSynth.value(nd) } };
	~ergoLattice.solitons.clear;
	~ergoRefreshTopologiesForN.value(8);
	~ergoLattice.nodes = List.newFrom(Array.fill(8, { |i|
		var xy = ~ergoTopologies[~ergoState[\activeTopology] ? 0][\physXY][i];
		~ergoMakeNode.value(i, i, xy[0], xy[1], nil);
	}));
	~ergoRelabelNodes.value;
	~ergoLattice.focusNode = ~ergoLattice.focusNode.clip(0, 7);
	~ergoState.focusSelect = ~ergoLattice.focusNode;
	if(~ergoSyncAllNodeSynths.notNil) { ~ergoSyncAllNodeSynths.value };
	animateLayoutTransition.value(~ergoState[\activeTopology] ? 0, 0.34);
	~ergoSyncFaderSpecs.value;
	if(~ergoSyncDequeGUI.notNil) { { ~ergoSyncDequeGUI.value }.defer };
	~ergoLog.value("Deque Reset -> Canonical N = 8", "#2dd4bf", "Restored 8 canonical Phrygian autopoiets (E2..C4).");
};
)