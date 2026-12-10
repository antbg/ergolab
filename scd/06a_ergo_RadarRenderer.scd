// =========================================================================
// 06a_ergo_RadarRenderer.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N QT6 7-LAYER ANIMATED RADAR ENGINE
//
// Hot-reloadable live while audio & MIDI play: edit any visual layer here
// and run `~ergoReloadRadar.value;` to swap `drawFunc` in < 5 ms!
//
// VARIABLE-N & VISUAL UPGRADES:
//   - Elastic Variable-N Projection (N = 2..16): Auto-centers constellations
//     and scales `cellR` + viewport zoom smoothly during Deque Push / Pop.
//   - Abyssal Kerr Shadow: Pure `#010206` pitch-black interior inside `hR`
//     (zero inner yellow circles); consolidated `M_irr` is carried by `hR`
//     expansion, lensing bloom radius, and photon-skirt stroke weight.
//   - Bilaterally Symmetric Bezier Lenses: `Left ( | () | ) Right` bowing
//     with live third-horizon obstacle avoidance across all 4 topologies.
//   - Sticky 8-Knob Bank Cue: Subtle corner ticks indicate which 8 nodes
//     are mapped to the physical FLX4 spin knobs whenever N > 8.
// =========================================================================

(
var hexCol = ~ergoHexColor ? { |hexStr, alpha = 1.0|
	var clean = hexStr.replace("#", "");
	var r = ("0x" ++ clean.copyRange(0, 1)).interpret / 255.0;
	var g = ("0x" ++ clean.copyRange(2, 3)).interpret / 255.0;
	var b = ("0x" ++ clean.copyRange(4, 5)).interpret / 255.0;
	Color(r, g, b, alpha);
};

// Pure-QPen phase-shifted dash generator (continuous 4-element FloatArray
// replacement for QPen's missing `lineDashOffset_`; use with `Pen.capStyle = 0`)
var shiftedDash = { |onLen, offLen, shiftAmt|
	var a   = onLen.max(0.2);
	var b   = offLen.max(0.2);
	var per = a + b;
	var sh  = shiftAmt % per;
	if(sh < 0.0) { sh = sh + per };
	if(sh < b) {
		FloatArray[0.001, sh.max(0.001), a, (b - sh).max(0.001)];
	} {
		var w = sh - b;
		FloatArray[w.max(0.001), b, (a - w).max(0.001), 0.001];
	};
};

// Auto-centering & gently zoom-compensated projection for N = 2..16
~ergoRadarProjectXY = { |w, h, x, y|
	var mix      = if(~ergoState.notNil) { ~ergoState[\radarIsoMix] ? 0.0 } { 0.0 };
	var zoomRaw  = if(~ergoState.notNil) { ~ergoState[\radarZoomScale] ? 1.0 } { 1.0 };
	var userZoom = if(~ergoState.notNil) { (~ergoState[\radarUserZoom] ? 1.0).clip(0.54, 1.85) } { 1.0 };
	var projZoom = zoomRaw.linlin(0.70, 1.28, 0.94, 1.16) * userZoom;
	var iso      = (w * 0.45).min(h * 0.84) * projZoom;
	var sx       = ((w * 0.54 * projZoom) * (1.0 - mix)) + (iso * mix);
	var sy       = ((h * 0.62 * projZoom) * (1.0 - mix)) + (iso * mix);
	Point((w * 0.5) + (x * sx), (h * 0.5) - (y * sy));
};

~ergoRadarDrawFunc = { |uv|
	if(~ergoLattice.notNil and: { ~ergoState.notNil } and: { ~ergoLattice.nodes.notEmpty }) {
		var lat        = ~ergoLattice;
		var st         = ~ergoState;
		var nodes      = lat.nodes;
		var nNodes     = nodes.size;
		var s          = (~ergoUiScale ? 1.25).clip(0.85, 2.0);
		var w          = uv.bounds.width;
		var h          = uv.bounds.height;
		var cx         = w * 0.5;
		var cy         = h * 0.5;
		var userZoom   = (st[\radarUserZoom] ? 1.0).clip(0.54, 1.85);
		var iso        = (w * 0.45).min(h * 0.84) * userZoom;
		var densitySc  = (8.0 / nNodes.max(3).asFloat).pow(0.56).clip(0.60, 1.24);
		var cellR      = ((w * 0.108).min(h * 0.168)) * densitySc * userZoom;
		var now        = Main.elapsedTime;
		var activeTopo = (st[\activeTopology] ? 0).clip(0, 3);
		var topoSpec   = ~ergoCurrentTopoSpec.value;
		var cycOrder   = topoSpec[\cycleOrder];
		var dyadMap    = topoSpec[\dyadMap];
		var edgesMat   = lat.edges;
		var nEdg       = if(edgesMat.notNil) { edgesMat.size.min(nNodes) } { 0 };
		var gaugeMat   = lat[\gaugeAlpha];
		var nGau       = if(gaugeMat.notNil) { gaugeMat.size } { 0 };
		var winOff     = (st[\faderWinOff] ? 0).clip(0, (nNodes - 8).max(0));
		var fwOn       = lat.firewallTimer > 0.0;
		var merOn      = (lat[\meridionalTimer] ? 0.0) > 0.0;
		var glbRepel   = (lat[\globalRepelTimer] ? 0.0) > 0.0;
		var hebbOn     = (lat[\hebbianTimer] ? 0.0) > 0.0;
		var ahebbOn    = (lat[\antiHebbTimer] ? 0.0) > 0.0;
		var berryOn    = lat[\berryFluxActive] ? false;
		var suspOn     = (lat[\pktSuspendTimer] ? 0.0) > 0.0;
		var dilOn      = (lat[\dilationTimer] ? 0.0) > 0.0;
		var newtOn     = (lat[\newtonTimer] ? 0.0) > 0.0;
		var ovcOn      = lat.overclockTimer > 0.0;
		var cryoOn     = lat.adiabaticTimer > 0.0;
		var fdnOn      = (lat[\fdnFlushTimer] ? 0.0) > 0.0;
		var fontXs     = Font("JetBrains Mono", (8.0 * s).round(0.5), true);
		var fontSm     = Font("JetBrains Mono", ((if(nNodes > 11) { 8.5 } { 9.4 }) * s).round(0.5), true);
		var pts        = Array.fill(nNodes, { |i| ~ergoRadarProjectXY.value(w, h, nodes[i].x, nodes[i].y) });
		var edgeCtrl, quadPt, quadAng, drawMiniHologram;

		// Bilaterally symmetric Quadratic Bezier control point with 3rd-node obstacle skirting
		edgeCtrl = { |i, j, asymBias = 0.0|
			var pA  = pts[i], pB = pts[j];
			var mx  = (pA.x + pB.x) * 0.5, my = (pA.y + pB.y) * 0.5;
			var dx  = pB.x - pA.x, dy = pB.y - pA.y;
			var len = hypot(dx, dy).max(1.0);
			var nx  = dy.neg / len, ny = dx / len;
			var bow = 0.0;

			if(asymBias.abs > 0.001) {
				bow = asymBias * len;
			} {
				if(lat.rewired or: { len > (cellR * 3.15) }) {
					var rx    = mx - cx, ry = my - cy;
					var rDist = hypot(rx, ry);
					var symSgn = if(dx.abs > 1.0) { dx.sign } { if(dy >= 0.0) { 1.0 } { -1.0 } };
					var centerOccupied = (0 .. (nNodes - 1)).any({ |k|
						(k != i) and: { k != j } and: { hypot(pts[k].x - mx, pts[k].y - my) < (cellR * 0.85) }
					});
					if(centerOccupied) {
						bow = symSgn * (cellR * 1.15);
					} {
						if(rDist < (cellR * 0.35)) {
							// Exact bilateral `()` mirror symmetry in central bay
							bow = symSgn * (len * 0.14);
						} {
							var outSign = if(((nx * rx) + (ny * ry)) >= 0.0) { 1.0 } { -1.0 };
							bow = outSign * (len * 0.14);
						};
					};
				};
			};
			Point(mx + (nx * bow), my + (ny * bow));
		};

		quadPt = { |pA, ctrl, pB, t|
			var u = 1.0 - t, uu = u * u, ut2 = 2.0 * u * t, tt = t * t;
			Point((uu * pA.x) + (ut2 * ctrl.x) + (tt * pB.x), (uu * pA.y) + (ut2 * ctrl.y) + (tt * pB.y));
		};

		quadAng = { |pA, ctrl, pB, t|
			var u  = 1.0 - t;
			var tx = (2.0 * u * (ctrl.x - pA.x)) + (2.0 * t * (pB.x - ctrl.x));
			var ty = (2.0 * u * (ctrl.y - pA.y)) + (2.0 * t * (pB.y - ctrl.y));
			atan2(ty, tx);
		};

		// Variable-N Holographic Boundary Register Mini-Map
		drawMiniHologram = { |snap, x0, y0, titleStr, colHex|
			var bw     = 82.0 * s, bh = 46.0 * s;
			var snapXS = snap[\xs] ? [];
			var snapYS = snap[\ys] ? [];
			var snapN  = (snap[\nNodes] ? snapXS.size).min(snapXS.size);
			Pen.use {
				Pen.fillColor = Color(0.05, 0.07, 0.11, 0.86);
				Pen.addRoundedRect(Rect(x0, y0, bw, bh), 4 * s, 4 * s);
				Pen.fill;
				Pen.strokeColor = hexCol.value(colHex, 0.72);
				Pen.width = 1.2 * s;
				Pen.addRoundedRect(Rect(x0, y0, bw, bh), 4 * s, 4 * s);
				Pen.stroke;
				Pen.stringAtPoint(titleStr ++ "·N" ++ snapN, Point(x0 + (5 * s), y0 + (2 * s)), fontXs, hexCol.value(colHex, 0.95));
				snapN.do { |i|
					var gx  = (x0 + (bw * 0.5)) + (snapXS[i] * (bw * 0.36));
					var gy  = (y0 + (bh * 0.62)) - (snapYS[i] * (bh * 0.42));
					var eV  = if(snap[\energies].notNil and: { i < snap[\energies].size }) { snap[\energies][i] } { 0.4 };
					var cV  = if(snap[\chis].notNil and: { i < snap[\chis].size }) { snap[\chis][i] } { 1 };
					var rr  = (1.4 + (eV * 1.3)) * s;
					Pen.fillColor = hexCol.value(if(cV < 0) { "#fb923c" } { colHex }, 0.90);
					Pen.addOval(Rect(gx - rr, gy - rr, rr * 2, rr * 2));
					Pen.fill;
				};
			};
		};

		// =================================================================
		// LAYER 1: METRIC BACKDROP, CAUSAL CONES & HOLOGRAPHIC REGISTERS
		// =================================================================
		if(cryoOn or: { fdnOn } or: { dilOn } or: { ovcOn } or: { newtOn }) {
			var ambCol = case
				{ cryoOn } { Color(0.15, 0.68, 0.92, 0.13) }
				{ fdnOn }  { Color(0.62, 0.30, 0.95, 0.15) }
				{ dilOn }  { Color(0.38, 0.25, 0.85, 0.15) }
				{ newtOn } { Color(0.55, 0.95, 0.88, 0.12) }
				{ true }   { Color(0.16, 0.82, 0.58, 0.12) };
			Pen.addRect(Rect(0, 0, w, h));
			Pen.fillRadialGradient(Point(cx, cy), Point(cx, cy), 10.0, w * 0.55, ambCol, Color(0, 0, 0, 0));
		};

		// Drifting Acoustic Light-Cones (speed directly reflects live c_s)
		Pen.use {
			var coneCol = case
				{ dilOn }  { Color(0.45, 0.40, 0.95, 0.22) }
				{ newtOn } { Color(0.65, 0.96, 0.86, 0.24) }
				{ ovcOn }  { Color(0.20, 0.85, 0.60, 0.22) }
				{ true }   { Color(0.18, 0.32, 0.44, 0.11) };
			Pen.lineDash = FloatArray[3.0 * s, 7.0 * s];
			Pen.width = 1.0 * s;
			3.do { |k|
				var u   = ((now * (lat.cSpeed ? 1.2) * 0.18) + (k / 3.0)) % 1.0;
				var rad = (0.12 + (u * 0.82)) * iso;
				Pen.strokeColor = coneCol.copy.alpha_(coneCol.alpha * (1.0 - u));
				Pen.addOval(Rect(cx - rad, cy - rad, rad * 2, rad * 2));
				Pen.stroke;
			};
		};

		if(lat[\hologramA].notNil) { drawMiniHologram.value(lat[\hologramA], 10 * s, 8 * s, "REG A", "#2dd4bf") };
		if(lat[\hologramB].notNil) { drawMiniHologram.value(lat[\hologramB], w - (92 * s), 8 * s, "REG B", "#c084fc") };

		// =================================================================
		// LAYER 2: EQUATORIAL & MERIDIONAL PLASMA SEAM CUTS + QUADRATURE
		// =================================================================
		Pen.use {
			var ringMode = ((activeTopo == 1) and: { nNodes >= 3 }) or: { activeTopo == 3 };
			var ringR    = iso * (if(activeTopo == 1) { 0.22 } { 0.33 });
			if(fwOn) {
				Pen.strokeColor = Color(0.98, 0.38, 0.08, 0.26);
				Pen.width = 8.0 * s;
				if(ringMode) {
					Pen.addOval(Rect(cx - ringR, cy - ringR, ringR * 2, ringR * 2));
				} {
					Pen.moveTo(Point(14 * s, cy)); Pen.lineTo(Point(w - (14 * s), cy));
				};
				Pen.stroke;

				Pen.capStyle = 0;
				Pen.strokeColor = Color(1.0, 0.68, 0.22, 0.92);
				Pen.width = 2.4 * s;
				Pen.lineDash = shiftedDash.value(4.0, 2.5, now * 16.0);
				if(ringMode) {
					Pen.addOval(Rect(cx - ringR, cy - ringR, ringR * 2, ringR * 2));
				} {
					Pen.moveTo(Point(14 * s, cy)); Pen.lineTo(Point(w - (14 * s), cy));
				};
				Pen.stroke;
			} {
				Pen.strokeColor = Color(0.20, 0.25, 0.33, 0.32);
				Pen.width = 1.0 * s;
				Pen.lineDash = FloatArray[4.0 * s, 4.0 * s];
				if(ringMode) {
					Pen.addOval(Rect(cx - ringR, cy - ringR, ringR * 2, ringR * 2));
				} {
					Pen.moveTo(Point(14 * s, cy)); Pen.lineTo(Point(w - (14 * s), cy));
				};
				Pen.stroke;
			};
		};

		if(merOn) {
			Pen.use {
				Pen.strokeColor = Color(0.06, 0.65, 0.92, 0.25);
				Pen.width = 8.0 * s;
				Pen.moveTo(Point(cx, 10 * s)); Pen.lineTo(Point(cx, h - (10 * s)));
				Pen.stroke;

				Pen.capStyle = 0;
				Pen.strokeColor = Color(0.45, 0.88, 1.0, 0.92);
				Pen.width = 2.4 * s;
				Pen.lineDash = shiftedDash.value(3.8, 2.4, now * -15.0);
				Pen.moveTo(Point(cx, 10 * s)); Pen.lineTo(Point(cx, h - (10 * s)));
				Pen.stroke;
			};
		};

		if((lat[\quadratureTimer] ? 0.0) > 0.0) {
			Pen.use {
				var qr = 15.0 * s;
				Pen.strokeColor = Color(0.22, 0.74, 0.97, 0.72);
				Pen.width = 1.5 * s;
				Pen.addOval(Rect(cx - qr, cy - (qr * 0.55), qr * 2, qr * 1.1));
				Pen.addOval(Rect(cx - (qr * 0.55), cy - qr, qr * 1.1, qr * 2));
				Pen.stroke;
			};
		};

		// =================================================================
		// LAYER 3: CURVED BEZIER EDGES, CHEVRONS, BERRY CURL & PLASTICITY
		// =================================================================
		if(nEdg >= 2) {
			(nEdg - 1).do { |i|
				((i + 1) .. (nEdg - 1)).do { |j|
					var wIJ  = edgesMat[i][j];
					var wJI  = edgesMat[j][i];
					var wMax = wIJ.max(wJI);
					if(wMax > 0.06) {
						var nA       = nodes[i], nB = nodes[j];
						var sync     = ((nA.phase - nB.phase).cos * 0.5) + 0.5;
						var asym     = (wIJ - wJI).abs > 0.12;
						var isRepel  = glbRepel or: { (nA.mods[\repel] ? 0.0) > 0.0 } or: { (nB.mods[\repel] ? 0.0) > 0.0 };
						var gIJ      = if((i < nGau) and: { j < gaugeMat[i].size }) { gaugeMat[i][j] } { 0.0 };
						var gJI      = if((j < nGau) and: { i < gaugeMat[j].size }) { gaugeMat[j][i] } { 0.0 };
						var hasBerry = berryOn and: { (gIJ.abs > 0.05) or: { gJI.abs > 0.05 } };
						var isDyad   = ((lat[\dyadTimer] ? 0.0) > 0.0) and: {
							var df = lat[\dyadFocus] ? -1;
							((i == df) or: { j == df }) and: { (i < dyadMap.size) and: { dyadMap[i] == j } };
						};
						var cutEq    = fwOn  and: { ~ergoCrossesEquatorialSeam.value(i, j) };
						var cutMer   = merOn and: { ~ergoCrossesMeridionalSeam.value(i, j) };
						var cutAlpha = if(cutEq or: { cutMer }) { 0.20 } { 1.0 };
						var drawArc  = { |src, dst, wt, bias|
							var pA    = pts[src], pB = pts[dst];
							var ctrl  = edgeCtrl.value(src, dst, bias);
							var gSign = if((src < nGau) and: { dst < gaugeMat[src].size }) { gaugeMat[src][dst].sign } { 1.0 };
							var baseCol = case
								{ isRepel }     { Color(0.96, 0.25, 0.37, (0.28 + ((1.0 - sync) * 0.52)) * cutAlpha) }
								{ isDyad }      { Color(0.22, 0.85, 0.98, 0.88 * cutAlpha) }
								{ hasBerry }    { Color(0.92, 0.70, 0.06, (0.28 + (sync * 0.45)) * cutAlpha) }
								{ hebbOn }      { Color(0.20, 0.86, 0.60, (0.20 + (sync * 0.62)) * cutAlpha) }
								{ ahebbOn }     { Color(0.64, 0.90, 0.21, (0.22 + ((1.0 - sync) * 0.55)) * cutAlpha) }
								{ lat.rewired } { Color(0.85, 0.27, 0.94, (0.18 + (sync * 0.48)) * cutAlpha) }
								{ true }        { Color(0.18, 0.83, 0.75, (0.14 + (sync * 0.45)) * wt.min(1.0) * cutAlpha) };

							Pen.use {
								if(ahebbOn and: { sync > 0.65 }) {
									Pen.lineDash = FloatArray[4.0 * s, 4.0 * s];
								};
								Pen.strokeColor = baseCol;
								Pen.width = (1.05 + (sync * 2.2 * wt) + (if(isDyad) { 1.4 } { 0.0 })) * s * densitySc.clip(0.75, 1.15);
								Pen.moveTo(pA);
								Pen.quadCurveTo(pB, ctrl);
								Pen.stroke;

								// Berry Gauge Secondary Helical Braid
								if(hasBerry) {
									Pen.use {
										Pen.capStyle = 0;
										Pen.strokeColor = Color(0.75, 0.42, 0.98, 0.65 * cutAlpha);
										Pen.width = 1.5 * s;
										Pen.lineDash = shiftedDash.value(3.2, 3.2, now * 11.0 * gSign);
										Pen.moveTo(pA);
										Pen.quadCurveTo(pB, ctrl);
										Pen.stroke;
									};
								};

								// Antiferromagnetic Standing Saw-Wave Overlay
								if(isRepel) {
									Pen.strokeColor = Color(1.0, 0.55, 0.62, 0.65 * cutAlpha);
									Pen.width = 1.2 * s;
									9.do { |stIdx|
										var t   = stIdx / 8.0;
										var bp  = quadPt.value(pA, ctrl, pB, t);
										var ang = quadAng.value(pA, ctrl, pB, t) + (0.5 * pi);
										var amp = ((t * 4pi) + (now * 9.0)).sin * (3.4 * s) * (t * (1.0 - t) * 4.0);
										var wp  = Point(bp.x + (ang.cos * amp), bp.y + (ang.sin * amp));
										if(stIdx == 0) { Pen.moveTo(wp) } { Pen.lineTo(wp) };
									};
									Pen.stroke;
								};

								// Animated Causal Current Chevrons on Directed Links
								if(asym or: { (nodes[src].mods[\srcBeacon] ? 0.0) > 0.0 } or: { (nodes[dst].mods[\sinkDiode] ? 0.0) > 0.0 }) {
									var chvLen = 5.0 * s * densitySc.clip(0.75, 1.1);
									Pen.strokeColor = Color(1.0, 0.92, 0.68, 0.82 * cutAlpha);
									Pen.width = 1.45 * s;
									2.do { |ck|
										var u   = ((now * (lat.cSpeed ? 1.2) * 0.42) + (ck * 0.5)) % 1.0;
										var cp  = quadPt.value(pA, ctrl, pB, u);
										var ang = quadAng.value(pA, ctrl, pB, u);
										var a1  = ang + 2.55, a2 = ang - 2.55;
										Pen.moveTo(Point(cp.x + (a1.cos * chvLen), cp.y + (a1.sin * chvLen)));
										Pen.lineTo(cp);
										Pen.lineTo(Point(cp.x + (a2.cos * chvLen), cp.y + (a2.sin * chvLen)));
										Pen.stroke;
									};
								};
							};
						};

						if(asym) {
							if(wIJ > 0.06) { drawArc.value(i, j, wIJ,  0.11) };
							if(wJI > 0.06) { drawArc.value(j, i, wJI, -0.11) };
						} {
							drawArc.value(i, j, (wIJ + wJI) * 0.5, 0.0);
						};
					};
				};
			};
		};

		// Berry Plaquette Center Flux Sigil
		if(berryOn) {
			var br     = 12.0 * s;
			var dirSgn = if(lat[\dirReversed] ? false) { -1.0 } { 1.0 };
			Pen.use {
				Pen.translate(cx, cy);
				Pen.rotate(now * 1.6 * dirSgn);
				Pen.strokeColor = Color(0.95, 0.78, 0.18, 0.78);
				Pen.width = 1.6 * s;
				Pen.lineDash = FloatArray[3.5 * s, 2.8 * s];
				Pen.addOval(Rect(br.neg, br.neg, br * 2, br * 2));
				Pen.stroke;
			};
			Pen.stringCenteredIn("Φ=±π/2", Rect(cx - (34 * s), cy - (7 * s), 68 * s, 14 * s), fontXs, hexCol.value("#fde047", 0.90));
		};

		// =================================================================
		// LAYER 4: MACROSCOPIC C_N BLOCH WINDING WHEEL & SEMAPHORE WAVEFRONT
		// =================================================================
		if(((lat[\windingCoh] ? 0.0) > 0.56) and: { (lat[\windingM] ? 0) != 0 }) {
			var validCyc = cycOrder.select({ |idx| idx < nNodes });
			if(validCyc.size >= 2) {
				var mVal   = lat[\windingM];
				var pFirst = pts[validCyc[0]];
				Pen.use {
					Pen.capStyle = 0;
					Pen.strokeColor = Color(0.22, 0.88, 0.82, 0.26 * (lat[\windingCoh] ? 0.6));
					Pen.width = 1.6 * s;
					Pen.lineDash = shiftedDash.value(4.5, 3.0, now * 16.0 * mVal.sign);
					Pen.moveTo(pFirst);
					(validCyc.size - 1).do { |k| Pen.lineTo(pts[validCyc[k + 1]]) };
					Pen.lineTo(pFirst);
					Pen.stroke;
					Pen.stringCenteredIn(
						"BLOCH C" ++ nNodes ++ " m=" ++ (if(mVal > 0) { "+" } { "" }) ++ mVal,
						Rect(cx - (64 * s), 6 * s, 128 * s, 15 * s),
						fontXs,
						hexCol.value("#5eead4", 0.90)
					);
				};
			};
		};

		if(lat.lastWave.age < 1.2) {
			var lw  = lat.lastWave;
			var wPt = ~ergoRadarProjectXY.value(w, h, lw.x, lw.y);
			var rad = (lw.age * w * 0.45 * userZoom).max(2.0);
			Pen.strokeColor = hexCol.value(lw.color, ((1.0 - (lw.age / 1.2)) * 0.72).max(0.0));
			Pen.width = 2.4 * s;
			Pen.addOval(Rect(wPt.x - rad, wPt.y - rad, rad * 2, rad * 2));
			Pen.stroke;
		};

		// =================================================================
		// LAYER 5 & 6: ROCHE MERGERS, HORIZON VALVES, ABYSSAL KERR CORES
		// =================================================================
		// A. Binary Merger (-1) Shared Roche-Lobe Envelope & Quadrupole Waves
		nNodes.do { |i|
			var nd   = nodes[i];
			var mate = nd[\mergePartner];
			if(((nd.mods[\merger] ? 0.0) > 0.0) and: { mate.notNil } and: { i < mate } and: { mate < nNodes }) {
				var pA  = pts[i], pB = pts[mate];
				var mid = Point((pA.x + pB.x) * 0.5, (pA.y + pB.y) * 0.5);
				var sep = hypot(pB.x - pA.x, pB.y - pA.y);
				var ang = atan2(pB.y - pA.y, pB.x - pA.x);
				Pen.use {
					Pen.translate(mid.x, mid.y);
					Pen.rotate(ang);
					Pen.fillColor = Color(0.96, 0.25, 0.37, 0.14);
					Pen.addOval(Rect((sep * -0.5) - (cellR * 0.72), cellR * -0.58, sep + (cellR * 1.44), cellR * 1.16));
					Pen.fill;
					Pen.capStyle = 0;
					Pen.strokeColor = Color(0.98, 0.45, 0.52, 0.78);
					Pen.width = 2.0 * s;
					Pen.lineDash = shiftedDash.value(4.2, 2.6, now * 16.0);
					Pen.addOval(Rect((sep * -0.5) - (cellR * 0.72), cellR * -0.58, sep + (cellR * 1.44), cellR * 1.16));
					Pen.stroke;
				};
				2.do { |gw|
					var gu = ((now * 1.35) + (gw * 0.5)) % 1.0;
					var gr = (sep * 0.45) + (gu * cellR * 1.6);
					Pen.strokeColor = Color(0.98, 0.35, 0.48, (1.0 - gu) * 0.55);
					Pen.width = 1.5 * s;
					Pen.addArc(mid, gr, (now * 2.8) + (gw * pi), 1.65);
					Pen.stroke;
				};
			};
		};

		// B. N Relativistic Autopoiet Ergospheres, Valves, Geodesics & Pitch-Black Kerr Horizons
		nNodes.do { |i|
			var nd         = nodes[i];
			var md         = nd.mods;
			var pt         = pts[i];
			var glow       = nd.thermalGlow.clip(0.0, 1.2);
			var wt         = nd.weight.clip(0.05, 1.0);
			var mIrr       = nd.irrMassSmooth.clip(0.0, 1.0);
			var eRx        = cellR * (0.64 + (nd.effSpin * 0.34)) * (0.55 + (wt * 0.45));
			var eRy        = cellR * (0.48 + (nd.effSpin * 0.20)) * (0.55 + (wt * 0.45));
			var hR         = cellR * (0.195 + (mIrr * 0.115));
			var lensOuter  = hR * (1.46 + (mIrr * 0.28));
			var alpha      = if(md.cloak > 0.0) { 0.40 } { 0.92 };
			var rimR       = (0.18 + (glow * 0.72)).clip(0.0, 1.0);
			var rimG       = (0.72 - (glow * 0.20)).clip(0.0, 1.0);
			var rimB       = (0.78 - (glow * 0.38)).clip(0.0, 1.0);
			var inKnobBank = (nNodes > 8) and: { i >= winOff } and: { i < (winOff + 8) };
			var wakeArc, shRx, shRy, phR, phG, phB, doppAng, tags, badgeStr;

			case
			{ md.damping > 0.0 }           { rimR = 0.52; rimG = 0.80; rimB = 0.09 }
			{ md.iceStorm > 0.0 }          { rimR = 0.02; rimG = 0.71; rimB = 0.83 }
			{ (md[\brittle] ? 0.0) > 0.0 } { rimR = 0.73; rimG = 0.90; rimB = 0.99 }
			{ md.sleep > 0.0 }             { rimR = 0.39; rimG = 0.40; rimB = 0.95 }
			{ (md[\repel] ? 0.0) > 0.0 }   { rimR = 0.98; rimG = 0.32; rimB = 0.48 }
			{ nd.chi < 0 }                 { rimR = 0.98; rimG = 0.45; rimB = 0.09 }
			{ md.pinned > 0.0 }            { rimR = 0.58; rimG = 0.64; rimB = 0.72 };

			if(i == lat.focusNode) {
				var padX = 10 * s, padY = 17 * s;
				Pen.strokeColor = Color(0.89, 0.91, 0.94, 0.50);
				Pen.width = 1.4 * s;
				Pen.addRoundedRect(Rect(pt.x - (eRx + padX), pt.y - (eRy + padY), (eRx + padX) * 2, (eRy + padY) * 2), 6 * s, 6 * s);
				Pen.stroke;
			} {
				// Subtle hardware 8-knob bank indicator when Deque N > 8
				if(inKnobBank) {
					var padX = 8 * s, padY = 14 * s;
					Pen.use {
						Pen.lineDash = FloatArray[3.0 * s, 5.0 * s];
						Pen.strokeColor = Color(0.18, 0.83, 0.75, 0.22);
						Pen.width = 1.0 * s;
						Pen.addRoundedRect(Rect(pt.x - (eRx + padX), pt.y - (eRy + padY), (eRx + padX) * 2, (eRy + padY) * 2), 5 * s, 5 * s);
						Pen.stroke;
					};
				};
			};

			// --- Horizon Boundary Valves ---
			// 1. Master Clock Beacon (`SRC-BCN`) Rotating Pulsar Cones
			if((md[\srcBeacon] ? 0.0) > 0.0) {
				2.do { |bIdx|
					var bAng = nd.phase.neg + (bIdx * pi);
					Pen.fillColor = Color(0.99, 0.88, 0.28, 0.18);
					Pen.addWedge(pt, eRx * 1.42, bAng - 0.28, 0.56);
					Pen.fill;
				};
			};

			// 2. Causal Sink Diode (`SNK-DIO`) Inward Vanes
			if((md[\sinkDiode] ? 0.0) > 0.0) {
				Pen.strokeColor = Color(0.51, 0.55, 0.97, 0.78);
				Pen.width = 1.6 * s;
				4.do { |vk|
					var va = (now * -2.2) + ((vk / 4.0) * 2pi);
					Pen.moveTo(Point(pt.x + (va.cos * (eRx + (8 * s))), pt.y + (va.sin * (eRy + (8 * s)))));
					Pen.lineTo(Point(pt.x + ((va + 0.45).cos * (eRx * 0.78)), pt.y + ((va + 0.45).sin * (eRy * 0.78))));
					Pen.stroke;
				};
			};

			// 3. SHL-R (Fresnel Gold Segments) & NEUM-H (Double Gold + Violet Seal)
			if((md.shell > 0.0) or: { md.amp > 0.0 }) {
				var g1 = 4.5 * s, g2 = 8.5 * s;
				Pen.use {
					if(md.amp <= 0.0) {
						Pen.capStyle = 0;
						Pen.lineDash = shiftedDash.value(4.5, 2.2, now * 12.0 * nd.chi);
					};
					Pen.strokeColor = if(md.amp > 0.0) { Color(0.99, 0.88, 0.28, 0.96) } { Color(0.98, 0.75, 0.14, 0.90) };
					Pen.width = 2.5 * s;
					Pen.addOval(Rect(pt.x - (eRx + g1), pt.y - (eRy + g1), (eRx + g1) * 2, (eRy + g1) * 2));
					Pen.stroke;
				};
				if(md.amp > 0.0) {
					Pen.use {
						Pen.capStyle = 0;
						Pen.lineDash = shiftedDash.value(3.4, 2.4, now * -14.0);
						Pen.strokeColor = Color(0.75, 0.52, 0.99, 0.85);
						Pen.width = 1.8 * s;
						Pen.addOval(Rect(pt.x - (eRx + g2), pt.y - (eRy + g2), (eRx + g2) * 2, (eRy + g2) * 2));
						Pen.stroke;
					};
				};
			};

			// 4. Ballistic Packet Shield (`BAL-FLT` Hexagon Bumper)
			if((md[\balShield] ? 0.0) > 0.0) {
				Pen.strokeColor = Color(0.06, 0.78, 0.52, 0.88);
				Pen.width = 2.0 * s;
				7.do { |hk|
					var ha = (now * 0.7) + ((hk / 6.0) * 2pi);
					var hp = Point(pt.x + (ha.cos * (eRx + (6.5 * s))), pt.y + (ha.sin * (eRy + (6.5 * s))));
					if(hk == 0) { Pen.moveTo(hp) } { Pen.lineTo(hp) };
				};
				Pen.stroke;
			};

			// 5. Faraday Field Screen (`FAR-SCR` Grounding Cage Teeth)
			if((md[\faraday] ? 0.0) > 0.0) {
				Pen.strokeColor = Color(0.02, 0.78, 0.88, 0.85);
				Pen.width = 1.4 * s;
				12.do { |fk|
					var fa = (fk / 12.0) * 2pi;
					Pen.moveTo(Point(pt.x + (fa.cos * (eRx + (2 * s))), pt.y + (fa.sin * (eRy + (2 * s)))));
					Pen.lineTo(Point(pt.x + (fa.cos * (eRx + (7 * s))), pt.y + (fa.sin * (eRy + (7 * s)))));
					Pen.stroke;
				};
			};

			// 6. Phase-Conjugate Mirror (`CONJ-RFL`) & Impedance Match (`IMP-MAT`)
			if((md[\conjMir] ? 0.0) > 0.0) {
				Pen.strokeColor = Color(0.85, 0.27, 0.94, 0.90);
				Pen.width = 2.3 * s;
				2.do { |ck|
					Pen.addArc(pt, eRx + (5.5 * s), (now * -1.8) + (ck * pi), 1.15);
					Pen.stroke;
				};
			};
			if((md[\impMatch] ? 0.0) > 0.0) {
				var iu = (now * 1.6) % 1.0;
				var ir = eRx * (1.32 - (iu * 0.42));
				Pen.strokeColor = Color(0.18, 0.88, 0.78, (1.0 - iu) * 0.80);
				Pen.width = 1.6 * s;
				Pen.addOval(Rect(pt.x - ir, pt.y - (ir * 0.78), ir * 2, ir * 1.56));
				Pen.stroke;
			};

			// 7. Gyro Inertia Gimbal, Brittle Glass, Q-Gate & Capacitive Sleep
			if((md[\gyro] ? 0.0) > 0.0) {
				Pen.use {
					Pen.translate(pt.x, pt.y);
					Pen.rotate(0.42);
					Pen.strokeColor = Color(0.38, 0.65, 0.98, 0.70);
					Pen.width = 1.5 * s;
					Pen.addOval(Rect(eRx.neg, (eRy * -0.42), eRx * 2, eRy * 0.84));
					Pen.stroke;
				};
			};
			if((md[\brittle] ? 0.0) > 0.0) {
				Pen.strokeColor = Color(0.76, 0.92, 1.0, 0.92);
				Pen.width = 1.9 * s;
				9.do { |bk|
					var ba     = (bk / 8.0) * 2pi;
					var radMul = if(bk.even) { 1.08 } { 0.92 };
					var bp     = Point(pt.x + (ba.cos * eRx * radMul), pt.y + (ba.sin * eRy * radMul));
					if(bk == 0) { Pen.moveTo(bp) } { Pen.lineTo(bp) };
				};
				Pen.stroke;
			};
			if(md.gate > 0.0) {
				var gPulse = 0.55 + (0.45 * (now * 7.0).sin);
				Pen.strokeColor = Color(0.92, 0.55, 0.08, gPulse);
				Pen.width = 2.5 * s;
				Pen.addArc(pt, eRx + (4 * s), -0.45, 0.90);
				Pen.addArc(pt, eRx + (4 * s), pi - 0.45, 0.90);
				Pen.stroke;
			};
			if(md.sleep > 0.0) {
				var sBr = 0.45 + (0.35 * (now * 2.5).sin);
				Pen.strokeColor = Color(0.45, 0.48, 0.98, sBr);
				Pen.width = 2.3 * s;
				Pen.addArc(pt, eRx + (5 * s), (-0.5 * pi) - 0.7, 1.4);
				Pen.addArc(pt, eRx + (5 * s),  (0.5 * pi) - 0.7, 1.4);
				Pen.stroke;
			};

			if(nd.impulseHalo > 0.0) {
				var ihRx = eRx * (1.0 + (nd.impulseHalo * 0.65));
				var ihRy = eRy * (1.0 + (nd.impulseHalo * 0.65));
				Pen.strokeColor = Color(0.96, 0.25, 0.37, (1.0 - nd.impulseHalo) * 0.85);
				Pen.width = 2.3 * s;
				Pen.addOval(Rect(pt.x - ihRx, pt.y - ihRy, ihRx * 2, ihRy * 2));
				Pen.stroke;
			};

			// --- Ergosphere Static-Limit Body & Spectral Ratio Rose ---
			Pen.fillColor = Color(rimR, rimG, rimB, (0.10 + (glow * 0.16)) * alpha);
			Pen.addOval(Rect(pt.x - eRx, pt.y - eRy, eRx * 2, eRy * 2));
			Pen.fill;

			Pen.use {
				if(md.armorBreak > 0.0) { Pen.lineDash = FloatArray[5.0 * s, 3.0 * s] };
				Pen.strokeColor = Color(rimR, rimG, rimB, alpha);
				Pen.width = 1.85 * s;
				Pen.addOval(Rect(pt.x - eRx, pt.y - eRy, eRx * 2, eRy * 2));
				Pen.stroke;
			};

			if(md.projection > 0.0) {
				var nLob = ((nd.formRatio * 3.0).round.asInteger).clip(3, 9);
				Pen.strokeColor = Color(0.82, 0.58, 0.99, 0.52 * alpha);
				Pen.width = 1.2 * s;
				(nLob + 1).do { |lk|
					var la  = (now * 0.9 * nd.chi) + ((lk / nLob) * 2pi);
					var lrx = (hR + eRx) * 0.56, lry = (hR + eRy) * 0.56;
					var lp  = Point(pt.x + (la.cos * lrx), pt.y - (la.sin * lry));
					if(lk == 0) { Pen.moveTo(lp) } { Pen.lineTo(lp) };
				};
				Pen.stroke;
			};

			shRx = (hR + eRx) * 0.52; shRy = (hR + eRy) * 0.52;
			Pen.use {
				Pen.lineDash = FloatArray[3.0 * s, 4.0 * s];
				Pen.strokeColor = Color(rimR, rimG, rimB, 0.30 * alpha);
				Pen.width = 1.0 * s;
				Pen.addOval(Rect(pt.x - shRx, pt.y - shRy, shRx * 2, shRy * 2));
				Pen.stroke;
			};

			// 6 Solid Curved Elliptical Geodesics
			wakeArc = nd.chi * (0.25 + (nd.effSpin * 0.40));
			6.do { |k|
				var isOuter = k.odd;
				var frac    = if(isOuter) { 0.78 } { 0.38 };
				var rx      = hR + (4.2 * s * densitySc) + (((eRx - hR - (6.0 * s * densitySc)).max(2.2 * s)) * frac);
				var ry      = hR + (3.2 * s * densitySc) + (((eRy - hR - (5.0 * s * densitySc)).max(2.2 * s)) * frac);
				var thHead  = (if(isOuter) { nd.outerGeoPhase } { nd.phase }) + ((k / 6.0) * 2pi);
				var pr      = ((if(isOuter) { 2.0 } { 2.4 }) * s * densitySc.clip(0.75, 1.15));
				var headPt  = Point(pt.x + (thHead.cos * rx), pt.y - (thHead.sin * ry));

				Pen.strokeColor = Color(rimR, rimG, rimB, (if(isOuter) { 0.64 } { 0.86 }) * alpha);
				Pen.width = ((if(isOuter) { 1.6 } { 2.0 }) * s * densitySc.clip(0.75, 1.12));
				7.do { |seg|
					var th = thHead - (wakeArc * (seg / 6.0));
					var gp = Point(pt.x + (th.cos * rx), pt.y - (th.sin * ry));
					if(seg == 0) { Pen.moveTo(gp) } { Pen.lineTo(gp) };
				};
				Pen.stroke;

				Pen.fillColor = if(isOuter) { Color(0.89, 0.91, 0.94, alpha) } { Color(1.0, 0.98, 0.92, alpha) };
				Pen.addOval(Rect(headPt.x - pr, headPt.y - pr, pr * 2, pr * 2));
				Pen.fill;
			};

			// Piezoelectric Crystal Needles (`PIZ-SPK`) outside Photon Skirt
			if((md[\piezo] ? 0.0) > 0.0) {
				Pen.strokeColor = Color(0.35, 0.86, 1.0, 0.82 * alpha);
				Pen.width = 1.3 * s;
				8.do { |pk|
					var pa = (pk / 8.0) * 2pi;
					Pen.moveTo(Point(pt.x + (pa.cos * (hR + (1.5 * s))), pt.y + (pa.sin * (hR + (1.5 * s)))));
					Pen.lineTo(Point(pt.x + (pa.cos * (hR + (6.5 * s))), pt.y + (pa.sin * (hR + (6.5 * s)))));
					Pen.stroke;
				};
			};

			// --- Kerr Event Horizon: Lensing Bloom + Pure Pitch-Black Core + M_irr Photon Skirt ---
			Pen.addOval(Rect(pt.x - lensOuter, pt.y - lensOuter, lensOuter * 2, lensOuter * 2));
			Pen.fillRadialGradient(
				pt, pt, hR * 0.92, lensOuter,
				Color(0.98, 0.50, 0.10, (0.36 + (mIrr * 0.24)) * alpha),
				Color(0.98, 0.50, 0.10, 0.0)
			);

			// Pure #010206 Abyssal Black Interior (Zero Inner Rings!)
			Pen.fillColor = hexCol.value("#010206", 1.0);
			Pen.addOval(Rect(pt.x - hR, pt.y - hR, hR * 2, hR * 2));
			Pen.fill;

			// Photon Ring Skirt (hR growth + stroke weight carry consolidated M_irr)
			phR = (238.0 + ((glow + (mIrr * 0.6)) * 17.0).min(17.0)) / 255.0;
			phG = (92.0  + (((glow * 0.75) + (mIrr * 0.95)) * 84.0).min(98.0)) / 255.0;
			phB = (50.0  + ((glow * 28.0) + (mIrr * 24.0)).min(44.0)) / 255.0;
			Pen.strokeColor = Color(phR, phG, phB, 0.96 * alpha);
			Pen.width = (1.75 + (mIrr * 2.35)) * s * densitySc.clip(0.75, 1.15);
			Pen.addOval(Rect(pt.x - hR, pt.y - hR, hR * 2, hR * 2));
			Pen.stroke;

			// Relativistic Doppler Beaming Crescent hugging the Photon Ring
			doppAng = if(nd.chi > 0) { -0.28 * pi } { 1.28 * pi };
			Pen.strokeColor = Color(1.0, 0.95, 0.86, (0.50 + (nd.effSpin * 0.40)) * alpha);
			Pen.width = (1.45 + (mIrr * 0.65)) * s * densitySc.clip(0.75, 1.15);
			Pen.addArc(pt, hR, doppAng - 0.65, 1.30);
			Pen.stroke;

			// Satellite Fission (+1) Orbiting Kerr Moonlet & Plasma Tether
			if((md[\satTimer] ? 0.0) > 0.0) {
				var sa    = nd[\satPhase] ? 0.0;
				var sOrbX = pt.x + (sa.cos * (eRx + (10 * s)));
				var sOrbY = pt.y - (sa.sin * (eRy + (10 * s)));
				var sr    = 4.2 * s * densitySc.clip(0.75, 1.1);
				Pen.strokeColor = Color(0.18, 0.90, 0.80, 0.68);
				Pen.width = 1.4 * s;
				Pen.moveTo(Point(pt.x + (sa.cos * eRx), pt.y - (sa.sin * eRy)));
				Pen.lineTo(Point(sOrbX, sOrbY));
				Pen.stroke;
				Pen.fillColor = hexCol.value("#010206");
				Pen.addOval(Rect(sOrbX - sr, sOrbY - sr, sr * 2, sr * 2));
				Pen.fill;
				Pen.strokeColor = hexCol.value("#2dd4bf", 0.96);
				Pen.width = 1.7 * s;
				Pen.addOval(Rect(sOrbX - sr, sOrbY - sr, sr * 2, sr * 2));
				Pen.stroke;
			};

			// Node Label (Compact `shortLabel` at high density N > 11 unless focused)
			Pen.stringCenteredIn(
				if((nNodes > 11) and: { i != lat.focusNode }) { nd[\shortLabel] ? nd.name } { nd.name },
				Rect(pt.x - (100 * s), pt.y - eRy - (19 * s), 200 * s, 17 * s),
				fontSm,
				if(i == lat.focusNode) { Color.white } { hexCol.value("#cbd5e1") }
			);

			tags = List.new;
			if(md.amp > 0.0)                 { tags.add("NEUM") } { if(md.shell > 0.0) { tags.add("SHL") } };
			if((md[\balShield] ? 0.0) > 0.0) { tags.add("BAL") };
			if((md[\faraday] ? 0.0) > 0.0)   { tags.add("FAR") };
			if((md[\conjMir] ? 0.0) > 0.0)   { tags.add("CONJ") };
			if((md[\impMatch] ? 0.0) > 0.0)  { tags.add("MAT") };
			if((md[\srcBeacon] ? 0.0) > 0.0) { tags.add("BCN") };
			if((md[\sinkDiode] ? 0.0) > 0.0) { tags.add("SNK") };
			if((md[\gyro] ? 0.0) > 0.0)      { tags.add("GYR") };
			if(nd.chi < 0)                   { tags.add("CHI-") };
			if(md.projection > 0.0)          { tags.add((md[\specTag] ? \PRJ).asString.toUpper) };
			if(md.cloudKill > 0.0)           { tags.add("ECL") } { if(md.damping > 0.0) { tags.add("DMP") } };
			if(md.gate > 0.0)                { tags.add("GATE") };
			if(md.armorBreak > 0.0)          { tags.add("BRCH") };
			if(md.cloak > 0.0)               { tags.add("CLK") };
			if((md[\brittle] ? 0.0) > 0.0)   { tags.add("BRT") } {
				if(md.sleep > 0.0)           { tags.add("HIB") } { if(md.pinned > 0.0) { tags.add("PIN") } };
			};
			if(md.iceStorm > 0.0)            { tags.add("CRYO") };
			if((md[\satTimer] ? 0.0) > 0.0)  { tags.add("SAT+1") };
			if((md[\merger] ? 0.0) > 0.0)    { tags.add("MRG-1") };
			if((md[\piezo] ? 0.0) > 0.0)     { tags.add("PIZ") };
			if((md.impulse > 0.0) or: { md.impulseRecv > 0.0 }) { tags.add("SHK") };

			badgeStr = if(tags.size > 0) {
				"[" ++ tags.keep(4).join(" · ") ++ "]";
			} {
				"Ω " ++ (nd.effSpin * 100).round.asInteger ++ "% | E " ++ (nd.energy * 100).round.asInteger ++ "%";
			};
			Pen.stringCenteredIn(
				badgeStr,
				Rect(pt.x - (115 * s), pt.y + eRy + (3 * s), 230 * s, 17 * s),
				fontSm,
				if(tags.size > 0) { hexCol.value("#fbbf24") } { hexCol.value("#94a3b8") }
			);
		};

		// =================================================================
		// LAYER 7: CURVED-ARC SOLITON COMETS & BOUNDS-SAFE EPHEMERAL VFX
		// =================================================================
		lat.solitons.do { |sol|
			if((sol.from >= 0) and: { sol.to >= 0 } and: { sol.from < nNodes } and: { sol.to < nNodes }) {
				var wAB  = if((sol.from < nEdg) and: { sol.to < edgesMat[sol.from].size }) { edgesMat[sol.from][sol.to] } { 0.0 };
				var wBA  = if((sol.to < nEdg)   and: { sol.from < edgesMat[sol.to].size }) { edgesMat[sol.to][sol.from] } { 0.0 };
				var bias = if((wAB - wBA).abs > 0.12) { 0.11 } { 0.0 };
				var pA   = pts[sol.from], pB = pts[sol.to];
				var ctrl = edgeCtrl.value(sol.from, sol.to, bias);
				var pos  = sol.pos.clip(0.0, 1.0);
				var hp   = quadPt.value(pA, ctrl, pB, pos);
				var spSc = (sol[\speedScale] ? 1.0).clip(0.4, 3.0);
				var rr   = (cellR * (0.18 + (sol.energy.clip(0.2, 1.2) * 0.09))).clip(5.0 * s, 17.0 * s);
				var al   = if(sol.phantom) { 0.45 } { 0.95 };
				var cr   = 2.5 * s * densitySc.clip(0.75, 1.1);

				if(suspOn.not) {
					var tailSpan = (0.09 * spSc).min(pos);
					5.do { |tk|
						var t0 = pos - ((tk / 5.0) * tailSpan);
						var t1 = pos - (((tk + 1) / 5.0) * tailSpan);
						var q0 = quadPt.value(pA, ctrl, pB, t0);
						var q1 = quadPt.value(pA, ctrl, pB, t1);
						Pen.strokeColor = hexCol.value(sol.color, al * (1.0 - (tk / 5.0)) * 0.65);
						Pen.width = ((5 - tk) * 0.90) * s * densitySc.clip(0.75, 1.1);
						Pen.moveTo(q0); Pen.lineTo(q1);
						Pen.stroke;
					};
				};

				Pen.use {
					if(sol.phantom) { Pen.lineDash = FloatArray[3.0 * s, 3.0 * s] };
					Pen.strokeColor = hexCol.value(sol.color, al);
					Pen.width = (if(sol.isImpulse) { 2.7 } { 2.1 }) * s;
					Pen.addOval(Rect(hp.x - rr, hp.y - rr, rr * 2, rr * 2));
					Pen.stroke;
				};

				if(suspOn) {
					var brk = rr + (4.5 * s);
					Pen.strokeColor = Color(0.45, 0.90, 1.0, 0.90);
					Pen.width = 1.6 * s;
					Pen.addArc(hp, brk, -0.55, 1.10);
					Pen.addArc(hp, brk, pi - 0.55, 1.10);
					Pen.stroke;
				};

				Pen.fillColor = Color(1.0, 1.0, 1.0, al);
				Pen.addOval(Rect(hp.x - cr, hp.y - cr, cr * 2, cr * 2));
				Pen.fill;
			};
		};

		// Ephemeral Particle, Implosion, Shatter, Tunnel & Tomography VFX Pool
		if(~ergoVfxPool.notNil) {
			~ergoVfxPool.do { |ev|
				var u   = (ev[\age] / ev[\maxAge].max(0.05)).clip(0.0, 1.0);
				var rem = 1.0 - u;
				var col = ev[\col] ? "#2dd4bf";

				switch(ev[\kind],
					\shatter, {
						var ni = ev[\node] ? 0;
						if((ni >= 0) and: { ni < nNodes }) {
							var np = pts[ni];
							var sd = ev[\seed] ? 0.0;
							10.do { |k|
								var ang = sd + ((k / 10.0) * 2pi);
								var rad = (cellR * 0.45) + (u * cellR * 1.65);
								var sx  = np.x + (ang.cos * rad), sy = np.y + (ang.sin * rad);
								var rot = (u * 5.0) + k;
								var sz  = (5.5 * rem) * s;
								var v0  = Point(sx + (rot.cos * sz), sy + (rot.sin * sz));
								Pen.fillColor = hexCol.value(col, rem * 0.92);
								Pen.moveTo(v0);
								Pen.lineTo(Point(sx + ((rot + 2.1).cos * sz), sy + ((rot + 2.1).sin * sz)));
								Pen.lineTo(Point(sx + ((rot + 4.2).cos * sz), sy + ((rot + 4.2).sin * sz)));
								Pen.lineTo(v0);
								Pen.fill;
							};
						};
					},
					\shieldBounce, {
						var ni = ev[\node] ? 0;
						if((ni >= 0) and: { ni < nNodes }) {
							var np  = pts[ni];
							var ang = (ev[\angle] ? 0.0).neg;
							var rr  = (cellR * 0.72) + (u * cellR * 0.55);
							Pen.strokeColor = hexCol.value(col, rem * 0.95);
							Pen.width = 2.8 * s;
							Pen.addArc(np, rr, ang - 0.75, 1.50);
							Pen.stroke;
							if(ev[\conj] ? false) {
								Pen.addArc(np, rr * 0.82, ang + pi - 0.65, 1.30);
								Pen.stroke;
							};
						};
					},
					\seamSpark, {
						var sp = ~ergoRadarProjectXY.value(w, h, ev[\x] ? 0.0, ev[\y] ? 0.0);
						var sr = (4.0 + (u * 22.0)) * s;
						Pen.strokeColor = hexCol.value(col, rem * 0.90);
						Pen.width = 2.0 * s;
						Pen.addOval(Rect(sp.x - sr, sp.y - sr, sr * 2, sr * 2));
						Pen.moveTo(Point(sp.x - (sr * 1.2), sp.y)); Pen.lineTo(Point(sp.x + (sr * 1.2), sp.y));
						Pen.moveTo(Point(sp.x, sp.y - (sr * 1.2))); Pen.lineTo(Point(sp.x, sp.y + (sr * 1.2)));
						Pen.stroke;
					},
					\loschmidtEcho, {
						var rad = ((1.0 - u) * iso * 0.98).max(6.0);
						Pen.use {
							Pen.strokeColor = hexCol.value(col, (1.0 - ((u - 0.5).abs * 1.6)).clip(0.0, 0.88));
							Pen.width = 2.8 * s;
							Pen.lineDash = FloatArray[8.0 * s, 4.0 * s];
							Pen.addOval(Rect(cx - rad, cy - rad, rad * 2, rad * 2));
							Pen.stroke;
						};
					},
					\blochWheel, {
						var vCyc = cycOrder.select({ |idx| idx < nNodes });
						if(vCyc.size >= 2) {
							Pen.strokeColor = hexCol.value(col, rem * 0.72);
							Pen.width = 2.2 * s;
							vCyc.size.do { |k|
								var a  = vCyc[k], b = vCyc[(k + 1) % vCyc.size];
								var pA = pts[a],  pB = pts[b];
								var mp = Point(pA.x + ((pB.x - pA.x) * u), pA.y + ((pB.y - pA.y) * u));
								Pen.addOval(Rect(mp.x - (3.5 * s), mp.y - (3.5 * s), 7.0 * s, 7.0 * s));
								Pen.stroke;
							};
						};
					},
					\cipherArcs, {
						var pm   = ev[\permMap] ? [];
						var nMap = pm.size.min(nNodes);
						Pen.use {
							Pen.strokeColor = hexCol.value(col, rem * 0.72);
							Pen.width = 1.7 * s;
							Pen.lineDash = FloatArray[4.0 * s, 3.0 * s];
							nMap.do { |j|
								var src = pm[j];
								if(src.notNil and: { src >= 0 } and: { src < nNodes } and: { src != j }) {
									var pA   = pts[src], pB = pts[j];
									var ctrl = edgeCtrl.value(src, j, 0.18);
									var bp   = quadPt.value(pA, ctrl, pB, u);
									Pen.moveTo(pA); Pen.quadCurveTo(pB, ctrl); Pen.stroke;
									Pen.fillColor = hexCol.value(col, rem);
									Pen.addOval(Rect(bp.x - (3 * s), bp.y - (3 * s), 6 * s, 6 * s));
									Pen.fill;
								};
							};
						};
					},
					\beamSplit, {
						(ev[\pts] ? []).do { |xy|
							var sp = ~ergoRadarProjectXY.value(w, h, xy[0], xy[1]);
							var sr = (6.0 + (u * 26.0)) * s;
							Pen.strokeColor = hexCol.value(col, rem * 0.92);
							Pen.width = 2.2 * s;
							Pen.addOval(Rect(sp.x - sr, sp.y - sr, sr * 2, sr * 2));
							Pen.stroke;
						};
					},
					\pktCoalesce, {
						var ti = ev[\target] ? 0;
						if((ti >= 0) and: { ti < nNodes }) {
							var tp = pts[ti];
							(ev[\sources] ? []).do { |si|
								if((si >= 0) and: { si < nNodes }) {
									var sp = pts[si];
									var bx = sp.x + ((tp.x - sp.x) * u);
									var by = sp.y + ((tp.y - sp.y) * u);
									Pen.strokeColor = hexCol.value(col, rem * 0.65);
									Pen.width = 1.8 * s;
									Pen.moveTo(Point(bx, by)); Pen.lineTo(tp); Pen.stroke;
								};
							};
						};
					},
					\medAnnihilate, {
						(ev[\pts] ? []).do { |xy|
							var sp = ~ergoRadarProjectXY.value(w, h, xy[0], xy[1]);
							var nr = (8.0 + (u * 42.0)) * s;
							Pen.addOval(Rect(sp.x - nr, sp.y - nr, nr * 2, nr * 2));
							Pen.fillRadialGradient(sp, sp, 1.0, nr, hexCol.value(col, rem * 0.45), hexCol.value(col, 0.0));
						};
					},
					\hawkingJets, {
						(ev[\nodes] ? []).do { |ni|
							if((ni >= 0) and: { ni < nNodes }) {
								var np = pts[ni];
								6.do { |jk|
									var ja = ((jk / 6.0) * 2pi) + (u * 1.4);
									var r0 = cellR * (0.22 + (u * 0.95));
									var r1 = r0 + (9.0 * s * rem);
									Pen.strokeColor = hexCol.value(col, rem * 0.90);
									Pen.width = 1.8 * s;
									Pen.moveTo(Point(np.x + (ja.cos * r0), np.y + (ja.sin * r0)));
									Pen.lineTo(Point(np.x + (ja.cos * r1), np.y + (ja.sin * r1)));
									Pen.stroke;
								};
							};
						};
					},
					\massCrystal, {
						(ev[\nodes] ? []).do { |ni|
							if((ni >= 0) and: { ni < nNodes }) {
								var np = pts[ni];
								var cr = cellR * (0.85 - (u * 0.60));
								Pen.strokeColor = hexCol.value(col, rem * 0.90);
								Pen.width = 2.1 * s;
								7.do { |hk|
									var ha = (u * 1.8) + ((hk / 6.0) * 2pi);
									var hp = Point(np.x + (ha.cos * cr), np.y + (ha.sin * cr));
									if(hk == 0) { Pen.moveTo(hp) } { Pen.lineTo(hp) };
								};
								Pen.stroke;
							};
						};
					},
					\energyFlow, {
						var fromArr = ev[\fromNodes] ? [];
						var toArr   = ev[\toNodes] ? [];
						fromArr.do { |fi|
							toArr.do { |ti|
								if((fi != ti) and: { fi >= 0 } and: { ti >= 0 } and: { fi < nNodes } and: { ti < nNodes }) {
									var pA = pts[fi], pB = pts[ti];
									var bx = pA.x + ((pB.x - pA.x) * u);
									var by = pA.y + ((pB.y - pA.y) * u);
									Pen.fillColor = hexCol.value(col, rem * 0.92);
									Pen.addOval(Rect(bx - (3.5 * s), by - (3.5 * s), 7 * s, 7 * s));
									Pen.fill;
								};
							};
						};
					},
					\quenchImplode, {
						(ev[\nodes] ? []).do { |ni|
							if((ni >= 0) and: { ni < nNodes }) {
								var np = pts[ni];
								var qr = (cellR * (0.95 - (u * 0.75))).max(3.0);
								Pen.strokeColor = hexCol.value(col, rem * 0.88);
								Pen.width = 2.4 * s;
								Pen.addOval(Rect(np.x - qr, np.y - qr, qr * 2, qr * 2));
								Pen.stroke;
							};
						};
					},
					\surgeStar, {
						(ev[\nodes] ? []).do { |ni|
							if((ni >= 0) and: { ni < nNodes }) {
								var np = pts[ni];
								var sr = cellR * (0.35 + (u * 0.75));
								Pen.strokeColor = hexCol.value(col, rem * 0.80);
								Pen.width = 1.6 * s;
								4.do { |rk|
									var ra = (rk / 4.0) * pi;
									Pen.moveTo(Point(np.x - (ra.cos * sr), np.y - (ra.sin * sr)));
									Pen.lineTo(Point(np.x + (ra.cos * sr), np.y + (ra.sin * sr)));
									Pen.stroke;
								};
							};
						};
					},
					\vitalityWave, {
						(ev[\nodes] ? []).do { |ni|
							if((ni >= 0) and: { ni < nNodes }) {
								var np = pts[ni];
								var vr = cellR * (0.45 + (u * 0.65));
								Pen.strokeColor = hexCol.value(col, rem * 0.82);
								Pen.width = 2.2 * s;
								Pen.addOval(Rect(np.x - vr, np.y - vr, vr * 2, vr * 2));
								Pen.stroke;
							};
						};
					},
					\meteorImpact, {
						var ni = ev[\node] ? 0;
						if((ni >= 0) and: { ni < nNodes }) {
							var np = pts[ni];
							var mr = cellR * (0.25 + (u * 0.90));
							Pen.strokeColor = hexCol.value(col, rem * 0.95);
							Pen.width = 2.6 * s;
							Pen.moveTo(Point(np.x - ((1.0 - u) * 38 * s), np.y - ((1.0 - u) * 52 * s)));
							Pen.lineTo(np);
							Pen.addOval(Rect(np.x - mr, np.y - mr, mr * 2, mr * 2));
							Pen.stroke;
						};
					},
					\sonarSweep, {
						var swAng = (u * 2pi) - (0.5 * pi);
						var swR   = iso * 0.98;
						Pen.fillColor = hexCol.value(col, rem * 0.18);
						Pen.addWedge(Point(cx, cy), swR, swAng - 0.45, 0.45);
						Pen.fill;
						Pen.strokeColor = hexCol.value(col, rem * 0.85);
						Pen.width = 1.8 * s;
						Pen.moveTo(Point(cx, cy));
						Pen.lineTo(Point(cx + (swAng.cos * swR), cy + (swAng.sin * swR)));
						Pen.stroke;
					},
					\hologramTunnel, {
						var cornerPt = if(ev[\slot] == \B) { Point(w - (51 * s), 31 * s) } { Point(51 * s, 31 * s) };
						var prevArr  = ev[\prevXY] ? [];
						nNodes.do { |ni|
							var np = pts[ni];
							var gp = if(ev[\isWrite] ? true) {
								Point(np.x + ((cornerPt.x - np.x) * u), np.y + ((cornerPt.y - np.y) * u));
							} {
								var gxy = if(ni < prevArr.size) { prevArr[ni] } { [0.0, 0.0] };
								var p0  = ~ergoRadarProjectXY.value(w, h, gxy[0], gxy[1]);
								Point(p0.x + ((np.x - p0.x) * u), p0.y + ((np.y - p0.y) * u));
							};
							var gr = (cellR * 0.42 * rem).max(3.0 * s);
							Pen.strokeColor = hexCol.value(col, rem * 0.85);
							Pen.width = 1.8 * s;
							Pen.addOval(Rect(gp.x - gr, gp.y - gr, gr * 2, gr * 2));
							Pen.stroke;
						};
					},
					{
						var ni = ev[\node];
						if(ni.notNil and: { ni >= 0 } and: { ni < nNodes }) {
							var np = pts[ni];
							var pr = cellR * (0.30 + (u * 0.65));
							Pen.strokeColor = hexCol.value(col, rem * 0.75);
							Pen.width = 1.8 * s;
							Pen.addOval(Rect(np.x - pr, np.y - pr, pr * 2, pr * 2));
							Pen.stroke;
						};
					}
				);
			};
		};
	};
};

if(~ergoBindRadarDrawFunc.notNil) { ~ergoBindRadarDrawFunc.value };
)