// =========================================================================
// 06b_ergo_StudioWindow.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N QT6 STUDIO SHELL & 128-PAD CONSOLE
//
// Variable-N Deque & Dual-Deck Features (N = 2..16):
//   - Physical FLX4-mirrored Deck & Deque Transport Strip:
//       Left   (Deck 1): D1 Mode + [-Front (CUE)] [+Front (PLAY)]
//       Center (Deque) : [DEQUE N=8 (Reset)] + [< Bank >] + [BANK I / +SHIFT]
//       Right  (Deck 2): [-Back (CUE)] [+Back (PLAY)] + D2 Mode
//   - Bounds-safe Variable-N Radar picking & direct per-node spin dragging
//   - 16-Channel Vector Fader Deck with automatic dimming for inactive spin
//     slots when N < 8 and bank window scrolling when N > 8
//   - Keyboard: [ / ] Focus, , / . Front -/+, - / = Back -/+, 0 Reset N=8,
//     T Topology, G GPU Regime, 1..4 Deck Modes, Shift Momentary Bank II
// =========================================================================

(
var hexCol = ~ergoHexColor ? { |hexStr, alpha = 1.0|
	var clean = hexStr.replace("#", "");
	var r = ("0x" ++ clean.copyRange(0, 1)).interpret / 255.0;
	var g = ("0x" ++ clean.copyRange(2, 3)).interpret / 255.0;
	var b = ("0x" ++ clean.copyRange(4, 5)).interpret / 255.0;
	Color(r, g, b, alpha);
};
var buildStudioGUI;

~ergoUiScale = ~ergoUiScale ? 1.25;

~ergoCloseStudioGUI = { |silent = false|
	~ergoSuppressCloseNotice = silent;
	if(~ergoWin.notNil and: { ~ergoWin.isClosed.not }) {
		~ergoWin.close;
	};
	~ergoWin = nil;
};

buildStudioGUI = {
	var s              = (~ergoUiScale ? 1.25).clip(0.85, 2.0);
	var scrB           = Window.screenBounds;
	var winW           = (1260 * s).round.min(scrB.width - 28);
	var winH           = (860 * s).round.min(scrB.height - 48);
	var winX           = ((scrB.width - winW) * 0.5).max(10);
	var winY           = ((scrB.height - winH) * 0.5).max(20);
	var scalePresets   = [1.0, 1.25, 1.5];
	var fontMonoXs     = Font("JetBrains Mono", (8.0 * s).round(0.5));
	var fontMonoSm     = Font("JetBrains Mono", (9.2 * s).round(0.5), true);
	var fontMonoMed    = Font("JetBrains Mono", (10.3 * s).round(0.5), true);
	var fontSansSm     = Font("Inter", (10.3 * s).round(0.5));
	var radarDragIdx   = nil, radarStartY = 0.0, radarStartSpin = 0.5;
	var activeFader    = nil;
	var padLitCache    = Array.fill(16, { nil });
	var padSpecCache   = Array.fill(16, { -1 });
	var lastDequeSignature = -1;
	var guiTick        = 0;
	var win, topBar, lblTelem, topoMenu, scaleMenu, regimeBtns, btnVk, btnStopAll;
	var radarView, logStrip, deckBar, d1Menu, d2Menu, btnPopF, btnPushF, btnPopB, btnPushB;
	var btnDequeN, btnWinPrev, btnWinNext, btnBank, padGrid, padButtons, faderView;
	var shiftKnobWindow, syncDequeControls, syncPadButtons;

	~ergoCloseStudioGUI.value(true);

	win = Window("Ergospheric Wavefield Laboratory — Variable-N 128-Semaphore Qt6 Studio", Rect(winX, winY, winW, winH))
		.background_(hexCol.value("#0a0c10"));

	win.onClose = {
		if((~ergoSuppressCloseNotice ? false).not) {
			"[ERGO-GUI] Studio window closed — audio DSP & FLX4 MIDI remain active in background. Run ~ergoOpenGUI.value to reopen, or ~ergoCleanup.value to stop all.".postln;
		};
		~ergoSuppressCloseNotice = false;
	};

	// Helper: Scroll 8-knob fader bank across Deque when N > 8
	shiftKnobWindow = { |delta|
		if(~ergoLattice.notNil and: { ~ergoState.notNil }) {
			var nNow   = ~ergoLattice.nodes.size;
			var maxOff = (nNow - 8).max(0);
			var curOff = (~ergoState[\faderWinOff] ? 0).clip(0, maxOff);
			var newOff = (curOff + delta).clip(0, maxOff);
			~ergoState[\faderWinOff] = newOff;
			if(~ergoLattice.focusNode < newOff) {
				~ergoSetFocusNode.value(newOff);
			} {
				if(~ergoLattice.focusNode > (newOff + 7)) {
					~ergoSetFocusNode.value((newOff + 7).min(nNow - 1));
				} {
					if(~ergoSyncFaderSpecs.notNil) { ~ergoSyncFaderSpecs.value };
				};
			};
			syncDequeControls.value(true);
			faderView.refresh;
		};
	};

	// ---------------------------------------------------------------------
	// 1. TOP TELEMETRY, TOPOLOGY & GPU REGIME HEADER BAR
	// ---------------------------------------------------------------------
	topBar = View(win).background_(hexCol.value("#10141d")).fixedHeight_((40 * s).round.asInteger);

	lblTelem = StaticText(topBar)
		.font_(fontMonoMed)
		.stringColor_(hexCol.value("#5eead4"))
		.string_("N: 8  |  COH R: 62.0%  |  m: 0  |  1τ: 4.4s  |  c_s: 1.21  |  SOL: 0");

	topoMenu = PopUpMenu(topBar)
		.items_(["Topo: Bilayer", "Topo: Hub & Spoke", "Topo: Abrikosov", "Topo: Golden Spiral"])
		.font_(fontMonoSm)
		.background_(hexCol.value("#162032"))
		.stringColor_(hexCol.value("#38bdf8"))
		.value_(~ergoState[\activeTopology] ? 0)
		.action_({ |m| if(~ergoSetTopology.notNil) { ~ergoSetTopology.value(m.value) } });

	regimeBtns = ["1:Lattice", "2:Cymatic", "3A:Static", "3B:Retard"].collect { |lbl, rIdx|
		Button(topBar)
			.states_([
				[lbl, hexCol.value("#cbd5e1"), hexCol.value("#1e293b")],
				[lbl, Color.white, hexCol.value("#0d9488")]
			])
			.font_(fontMonoSm)
			.value_(if(rIdx == (~ergoState.activeRegime ? 0)) { 1 } { 0 })
			.action_({ ~ergoSetGpuRegime.value(rIdx) });
	};

	scaleMenu = PopUpMenu(topBar)
		.items_(["UI 100%", "UI 125%", "UI 150%"])
		.font_(fontMonoSm)
		.background_(hexCol.value("#1e293b"))
		.stringColor_(hexCol.value("#cbd5e1"))
		.value_(scalePresets.indexOfEqual(s.round(0.25)) ? 1)
		.action_({ |menu|
			var newScale = scalePresets[menu.value] ? 1.25;
			if((newScale - s).abs > 0.01) {
				~ergoUiScale = newScale;
				{ buildStudioGUI.value }.defer(0.02);
			};
		});

	btnVk = Button(topBar)
		.states_([
			["Quit Vk", hexCol.value("#fecdd3"), hexCol.value("#881337")],
			["Boot Vk", hexCol.value("#99f6e4"), hexCol.value("#115e59")]
		])
		.font_(fontMonoSm)
		.value_(if(~ergoScinServer.notNil) { 0 } { 1 })
		.action_({ |b|
			if(~ergoScinServer.notNil) {
				if(~ergoScintCleanup.notNil) { ~ergoScintCleanup.value };
				b.value = 1;
			} {
				if(~ergoBootVulkan.notNil) {
					~ergoBootVulkan.value;
					b.value = 0;
				} {
					b.value = 1;
				};
			};
		});

	btnStopAll = Button(topBar)
		.states_([["Stop All", hexCol.value("#fee2e2"), hexCol.value("#450a0a")]])
		.font_(fontMonoSm)
		.action_({ if(~ergoCleanup.notNil) { ~ergoCleanup.value } });

	topBar.layout = HLayout(
		[lblTelem, stretch: 1],
		topoMenu,
		regimeBtns[0], regimeBtns[1], regimeBtns[2], regimeBtns[3],
		scaleMenu, btnVk, btnStopAll
	).margins_([(8 * s).round, (5 * s).round, (8 * s).round, (5 * s).round]).spacing_((5 * s).round);

	// ---------------------------------------------------------------------
	// 2. HOT-SWAP VARIABLE-N 7-LAYER QT6 RADAR VIEWPORT
	// ---------------------------------------------------------------------
	radarView = UserView(win).background_(hexCol.value("#090c12"));
	~ergoBindRadarDrawFunc = {
		if(radarView.notNil and: { ~ergoRadarDrawFunc.notNil }) {
			radarView.drawFunc = ~ergoRadarDrawFunc;
			radarView.refresh;
		};
	};
	~ergoBindRadarDrawFunc.value;

	radarView.mouseDownAction = { |uv, x, y, mod, buttNum, clickCount|
		var w = uv.bounds.width, h = uv.bounds.height;
		var nodes = ~ergoLattice.nodes;
		var nNodes = nodes.size;
		var bestIdx = -1, bestDist = 1e9;

		nNodes.do { |i|
			var nd = nodes[i];
			var pt = ~ergoRadarProjectXY.value(w, h, nd.x, nd.y);
			var d  = hypot(x - pt.x, y - pt.y);
			if(d < bestDist) { bestDist = d; bestIdx = i };
		};
		if((bestIdx >= 0) and: { bestDist < (90 * s) }) {
			~ergoSetFocusNode.value(bestIdx);
			if(clickCount >= 2) {
				var fn = nodes[bestIdx];
				if(fn.slipProg <= 0.0) { fn.energy = 1.02 };
			} {
				radarDragIdx   = bestIdx;
				radarStartY    = y;
				radarStartSpin = nodes[bestIdx].spinTarget;
			};
		};
	};

	radarView.mouseMoveAction = { |uv, x, y|
		if(radarDragIdx.notNil) {
			var nodes  = ~ergoLattice.nodes;
			var nNodes = nodes.size;
			if(radarDragIdx < nNodes) {
				var newSpin = (radarStartSpin + ((radarStartY - y) * (0.005 / s))).clip(0.05, 1.00);
				nodes[radarDragIdx].spinTarget = newSpin;
				~ergoSetFocusNode.value(radarDragIdx);
			};
		};
	};

	radarView.mouseUpAction = { radarDragIdx = nil };

	// ---------------------------------------------------------------------
	// 3. TELEMETRY EVENT LOG STRIP
	// ---------------------------------------------------------------------
	logStrip = UserView(win).background_(hexCol.value("#10141d")).fixedHeight_((45 * s).round.asInteger);
	logStrip.drawFunc = { |uv|
		var w      = uv.bounds.width;
		var nodes  = ~ergoLattice.nodes;
		var nNodes = nodes.size;
		var fIdx   = (~ergoLattice.focusNode ? 0).clip(0, (nNodes - 1).max(0));
		var fName  = if(nNodes > 0) { nodes[fIdx].name } { "None" };

		Pen.fillColor = hexCol.value(~ergoLattice.hudColor);
		Pen.addRoundedRect(Rect(8 * s, 6 * s, 5 * s, 32 * s), 2 * s, 2 * s);
		Pen.fill;

		Pen.stringAtPoint(~ergoLattice.hudTitle, Point(22 * s, 5 * s), fontMonoMed, Color.white);
		Pen.stringAtPoint(~ergoLattice.hudDetail, Point(22 * s, 23 * s), fontSansSm, hexCol.value("#94a3b8"));
		Pen.stringRightJustIn(
			"FOCUS: " ++ fName ++ "  •  GRAPH: " ++ (~ergoLattice[\graphTopo] ? \native).asString.toUpper ++ "  •  " ++ ~ergoLattice.midiLabel,
			Rect(w - (590 * s), 5 * s, 578 * s, 18 * s),
			fontMonoSm,
			hexCol.value("#5eead4")
		);
	};

	// ---------------------------------------------------------------------
	// 4. DUAL-DECK MODE & VARIABLE-N DEQUE TRANSPORT BAR (FLX4 MIRROR)
	// ---------------------------------------------------------------------
	deckBar = View(win).background_(hexCol.value("#0d1118")).fixedHeight_((34 * s).round.asInteger);

	d1Menu = PopUpMenu(deckBar)
		.items_(["D1: M0 HOT CUE (Core)", "D1: M1 PAD FX (Graph)", "D1: M2 BEAT JMP (Phase)", "D1: M3 SAMPLER (Soliton)"])
		.font_(fontMonoSm)
		.background_(hexCol.value("#122326"))
		.stringColor_(hexCol.value("#5eead4"))
		.value_(~ergoState[\d1Mode] ? 0)
		.action_({ |m| if(~ergoSetDeckMode.notNil) { ~ergoSetDeckMode.value(0, m.value, false, nil) } });

	btnPopF = Button(deckBar)
		.font_(fontMonoSm)
		.toolTip_("Deck 1 CUE (Key ,): Pop -1 Autopoiet from Deque FRONT (Low/Inner boundary)")
		.action_({ if(~ergoPopDeque.notNil) { ~ergoPopDeque.value(\front) } });

	btnPushF = Button(deckBar)
		.font_(fontMonoSm)
		.toolTip_("Deck 1 PLAY (Key .): Push +1 Autopoiet onto Deque FRONT (Low/Inner boundary)")
		.action_({ if(~ergoPushDeque.notNil) { ~ergoPushDeque.value(\front) } });

	btnDequeN = Button(deckBar)
		.font_(fontMonoSm)
		.toolTip_("Click (or SHIFT+CUE / Key 0) to Reset Deque to Canonical N = 8 (E2..C4)")
		.action_({ if(~ergoResetDequeTo8.notNil) { ~ergoResetDequeTo8.value } });

	btnWinPrev = Button(deckBar)
		.font_(fontMonoSm)
		.toolTip_("Shift 8-Spin-Knob Bank Toward Deque Front (SHIFT + D1 PLAY)")
		.action_({ shiftKnobWindow.value(-1) });

	btnWinNext = Button(deckBar)
		.font_(fontMonoSm)
		.toolTip_("Shift 8-Spin-Knob Bank Toward Deque Back (SHIFT + D2 PLAY)")
		.action_({ shiftKnobWindow.value(1) });

	btnBank = Button(deckBar)
		.states_([
			["BANK I: PRIMARY [1-16]", hexCol.value("#e2e8f0"), hexCol.value("#1e293b")],
			["BANK II: +SHIFT [17-32]", hexCol.value("#0a0c10"), hexCol.value("#fbbf24")]
		])
		.font_(fontMonoSm)
		.value_(~ergoState.padBank ? 0)
		.action_({ |b|
			~ergoState.padBankLatch = (b.value == 1);
			if(~ergoUpdateShiftBank.notNil) { ~ergoUpdateShiftBank.value } {
				~ergoState.padBank = b.value;
				syncPadButtons.value(true);
			};
		});

	btnPopB = Button(deckBar)
		.font_(fontMonoSm)
		.toolTip_("Deck 2 CUE (Key -): Pop -1 Autopoiet from Deque BACK (High/Outer boundary)")
		.action_({ if(~ergoPopDeque.notNil) { ~ergoPopDeque.value(\back) } });

	btnPushB = Button(deckBar)
		.font_(fontMonoSm)
		.toolTip_("Deck 2 PLAY (Key =): Push +1 Autopoiet onto Deque BACK (High/Outer boundary)")
		.action_({ if(~ergoPushDeque.notNil) { ~ergoPushDeque.value(\back) } });

	d2Menu = PopUpMenu(deckBar)
		.items_(["D2: M0 HOT CUE (Core)", "D2: M1 PAD FX (Graph)", "D2: M2 BEAT JMP (Phase)", "D2: M3 SAMPLER (Soliton)"])
		.font_(fontMonoSm)
		.background_(hexCol.value("#191b2e"))
		.stringColor_(hexCol.value("#a5b4fc"))
		.value_(~ergoState[\d2Mode] ? 0)
		.action_({ |m| if(~ergoSetDeckMode.notNil) { ~ergoSetDeckMode.value(1, m.value, false, nil) } });

	syncDequeControls = { |force = false|
		var nNow    = if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) { ~ergoLattice.nodes.size } { 8 };
		var minN    = ~ergoMinNodes ? 2;
		var maxN    = ~ergoMaxNodes ? 16;
		var maxOff  = (nNow - 8).max(0);
		var winOff  = (~ergoState[\faderWinOff] ? 0).clip(0, maxOff);
		var sig     = (nNow * 64) + winOff;
		var canPop  = nNow > minN;
		var canPush = nNow < maxN;
		var hiWin   = (winOff + 8).min(nNow);
		var bankStr = if(nNow > 8) {
			"DEQUE N=" ++ nNow ++ " · Knobs N" ++ (winOff + 1) ++ "-N" ++ hiWin ++ " [Reset 8]";
		} {
			"DEQUE N=" ++ nNow ++ " [Reset 8]";
		};

		if(force or: { sig != lastDequeSignature }) {
			lastDequeSignature = sig;

			btnPopF.states_([[
				"CUE -Front",
				if(canPop) { hexCol.value("#fda4af") } { hexCol.value("#475569") },
				if(canPop) { hexCol.value("#3b121d") } { hexCol.value("#111620") }
			]]);
			btnPushF.states_([[
				"PLAY +Front",
				if(canPush) { hexCol.value("#6ee7b7") } { hexCol.value("#475569") },
				if(canPush) { hexCol.value("#0d2e26") } { hexCol.value("#111620") }
			]]);
			btnPopB.states_([[
				"CUE -Back",
				if(canPop) { hexCol.value("#fda4af") } { hexCol.value("#475569") },
				if(canPop) { hexCol.value("#3b121d") } { hexCol.value("#111620") }
			]]);
			btnPushB.states_([[
				"PLAY +Back",
				if(canPush) { hexCol.value("#7dd3fc") } { hexCol.value("#475569") },
				if(canPush) { hexCol.value("#0f293d") } { hexCol.value("#111620") }
			]]);
			btnDequeN.states_([[
				bankStr,
				if(nNow == 8) { hexCol.value("#5eead4") } { hexCol.value("#fde047") },
				hexCol.value("#162032")
			]]);
			btnWinPrev.states_([[
				"< Knob",
				if(winOff > 0) { hexCol.value("#e2e8f0") } { hexCol.value("#475569") },
				if(winOff > 0) { hexCol.value("#1e293b") } { hexCol.value("#111620") }
			]]);
			btnWinNext.states_([[
				"Knob >",
				if(winOff < maxOff) { hexCol.value("#e2e8f0") } { hexCol.value("#475569") },
				if(winOff < maxOff) { hexCol.value("#1e293b") } { hexCol.value("#111620") }
			]]);
		};
	};
	syncDequeControls.value(true);

	deckBar.layout = HLayout(
		d1Menu, btnPopF, btnPushF,
		[nil, stretch: 1],
		btnWinPrev, btnDequeN, btnWinNext, btnBank,
		[nil, stretch: 1],
		btnPopB, btnPushB, d2Menu
	).margins_([(6 * s).round, (3 * s).round, (6 * s).round, (3 * s).round]).spacing_((5 * s).round);

	// ---------------------------------------------------------------------
	// 5. ACTIVE-LIT 2x8 SEMAPHORE PAD MATRIX (ROW 1 = D1, ROW 2 = D2)
	// ---------------------------------------------------------------------
	padGrid = View(win).background_(hexCol.value("#0e121a")).fixedHeight_((76 * s).round.asInteger);
	padButtons = Array.fill(16, { |slotIdx|
		Button(padGrid)
			.font_(fontMonoSm)
			.action_({ |btn, mod|
				var sh    = if((~ergoState.padBank == 1) or: { mod.notNil and: { mod.isShift } }) { 16 } { 0 };
				var baseM = if(slotIdx < 8) { ~ergoState[\d1Mode] ? 0 } { ~ergoState[\d2Mode] ? 0 };
				if(~ergoTriggerSemaphore.notNil) {
					~ergoTriggerSemaphore.value((baseM * 32) + sh + slotIdx);
				};
			});
	});

	syncPadButtons = { |force = false|
		var sh     = (~ergoState.padBank ? 0) * 16;
		var m1     = ~ergoState[\d1Mode] ? 0;
		var m2     = ~ergoState[\d2Mode] ? 0;
		var nowT   = Main.elapsedTime;
		var mNames = ~ergoModeNames ? ["M0", "M1", "M2", "M3"];

		if(btnBank.notNil) { btnBank.value = ~ergoState.padBank ? 0 };
		if(d1Menu.notNil)  { d1Menu.value  = m1 };
		if(d2Menu.notNil)  { d2Menu.value  = m2 };

		16.do { |slotIdx|
			var semIdx = (if(slotIdx < 8) { m1 * 32 } { m2 * 32 }) + sh + slotIdx;
			var sp     = if(~ergoSemSpecs128.notNil) { ~ergoSemSpecs128[semIdx] } { nil };
			if(sp.notNil) {
				var isLit = if(~ergoEvalSemActive.notNil) { ~ergoEvalSemActive.value(semIdx, nowT) } { false };
				if(force or: { padSpecCache[slotIdx] != semIdx } or: { padLitCache[slotIdx] != isLit }) {
					var bgAlpha = if(isLit) { 0.82 } { 0.26 };
					var fgCol   = if(isLit) { hexCol.value("#06080d") } { Color.white };
					var prefix  = if(isLit) { "● " } { "" };
					padSpecCache[slotIdx] = semIdx;
					padLitCache[slotIdx]  = isLit;
					padButtons[slotIdx]
						.states_([[prefix ++ sp.acro ++ " · " ++ sp.name, fgCol, hexCol.value(sp.col, bgAlpha)]])
						.toolTip_("[" ++ mNames[sp.mode] ++ "] " ++ sp.tip);
				};
			};
		};
	};
	syncPadButtons.value(true);

	padGrid.layout = VLayout(
		HLayout(* padButtons[0..7]).margins_(0).spacing_((5 * s).round),
		HLayout(* padButtons[8..15]).margins_(0).spacing_((5 * s).round)
	).margins_([(6 * s).round, (5 * s).round, (6 * s).round, (5 * s).round]).spacing_((5 * s).round);

	// ---------------------------------------------------------------------
	// 6. VARIABLE-N 16-CHANNEL VECTOR STUDIO FADER DECK
	// ---------------------------------------------------------------------
	faderView = UserView(win).background_(hexCol.value("#0e121a")).fixedHeight_((144 * s).round.asInteger);
	faderView.drawFunc = { |uv|
		var w      = uv.bounds.width, h = uv.bounds.height;
		var colW   = w / 16.0;
		var topPad = 24.0 * s, trackH = h - (56.0 * s);
		var nodes  = ~ergoLattice.nodes;
		var nNodes = nodes.size;

		16.do { |idx|
			var sp         = ~ergoFaderSpecs[idx];
			var isSpinSlot = idx < 8;
			var ni         = sp[\nodeIdx];
			var isActive   = if(isSpinSlot) { ni.notNil and: { ni >= 0 } and: { ni < nNodes } } { true };
			var x0         = (idx * colW) + (3.0 * s);
			var cw         = colW - (6.0 * s);
			var cxF        = x0 + (cw * 0.5);
			var val        = case
				{ isSpinSlot and: { isActive } }  { nodes[ni].spinTarget }
				{ isSpinSlot }                    { sp.lo }
				{ sp.key == \focusSelect }        { (~ergoLattice.focusNode ? 0).clip(0, (nNodes - 1).max(0)).asFloat }
				{ true }                          { ~ergoState[sp.key] ? sp.def };
			var denom      = (sp.hi - sp.lo).max(0.0001);
			var norm       = ((val - sp.lo) / denom).clip(0.0, 1.0);
			var yPos       = topPad + ((1.0 - norm) * trackH);
			var isFocus    = isActive and: {
				((isSpinSlot) and: { ni == ~ergoLattice.focusNode }) or: { sp.key == \focusSelect }
			};
			var alphaMul   = if(isActive) { 1.0 } { 0.30 };
			var barCol     = if(isSpinSlot and: { isActive } and: { nodes[ni].chi < 0 }) { "#fb923c" } { sp.col };
			var valStr     = case
				{ isActive.not }           { "OFF" }
				{ sp.key == \coupling }    { "c=" ++ val.round(0.01) }
				{ sp.key == \torsion }     { (if(val >= 0) { "+" } { "" }) ++ (val * 12.0).round(0.1) ++ "st" }
				{ sp.key == \focusSelect } { "N" ++ (val.round.asInteger + 1) ++ "/" ++ nNodes }
				{ true }                   { (val * 100).round.asInteger.asString ++ "%" };

			Pen.fillColor = hexCol.value("#121620", alphaMul);
			Pen.addRoundedRect(Rect(x0, 3 * s, cw, h - (6 * s)), 5 * s, 5 * s);
			Pen.fill;

			Pen.strokeColor = if(isFocus) { hexCol.value(barCol, 0.95) } { hexCol.value("#1e293b", alphaMul) };
			Pen.width = (if(isFocus) { 2.0 } { 1.0 }) * s;
			Pen.addRoundedRect(Rect(x0, 3 * s, cw, h - (6 * s)), 5 * s, 5 * s);
			Pen.stroke;

			Pen.stringCenteredIn(sp.title, Rect(x0, 5 * s, cw, 16 * s), fontMonoSm, hexCol.value("#e2e8f0", alphaMul));

			Pen.fillColor = hexCol.value("#07090d", alphaMul);
			Pen.addRoundedRect(Rect(cxF - (7 * s), topPad, 14 * s, trackH), 3 * s, 3 * s);
			Pen.fill;

			if(isActive) {
				Pen.fillColor = hexCol.value(barCol, 0.85);
				if(sp.bipolar) {
					var zeroY = topPad + (0.5 * trackH);
					var fTop  = yPos.min(zeroY);
					var fH    = (yPos - zeroY).abs.max(2.0 * s);
					Pen.addRoundedRect(Rect(cxF - (5 * s), fTop, 10 * s, fH), 2 * s, 2 * s);
				} {
					var fH = ((topPad + trackH) - yPos).max(2.0 * s);
					Pen.addRoundedRect(Rect(cxF - (5 * s), yPos, 10 * s, fH), 2 * s, 2 * s);
				};
				Pen.fill;
			};

			Pen.fillColor = hexCol.value("#f1f5f9", alphaMul);
			Pen.addRoundedRect(Rect(cxF - (13 * s), yPos - (4 * s), 26 * s, 8 * s), 2 * s, 2 * s);
			Pen.fill;

			Pen.stringCenteredIn(valStr, Rect(x0, h - (31 * s), cw, 15 * s), fontMonoSm, hexCol.value(barCol, alphaMul));
			Pen.stringCenteredIn(sp.hw, Rect(x0, h - (16 * s), cw, 13 * s), fontMonoXs, hexCol.value("#64748b", alphaMul));
		};
	};

	faderView.mouseDownAction = { |uv, x, y, mod, buttNum, clickCount|
		var idx        = ((x / uv.bounds.width) * 16.0).floor.clip(0, 15).asInteger;
		var sp         = ~ergoFaderSpecs[idx];
		var nNodes     = ~ergoLattice.nodes.size;
		var isSpinSlot = idx < 8;
		var isActive   = if(isSpinSlot) { sp.nodeIdx.notNil and: { sp.nodeIdx < nNodes } } { true };

		if(isActive) {
			if(clickCount >= 2) {
				~ergoSetStudioParam.value(sp.key, sp.def);
			} {
				var topPad = 24.0 * s, trackH = uv.bounds.height - (56.0 * s);
				var norm   = (1.0 - ((y - topPad) / trackH)).clip(0.0, 1.0);
				activeFader = idx;
				~ergoSetStudioParam.value(sp.key, sp.lo + (norm * (sp.hi - sp.lo)));
			};
		};
	};

	faderView.mouseMoveAction = { |uv, x, y|
		if(activeFader.notNil) {
			var sp         = ~ergoFaderSpecs[activeFader];
			var nNodes     = ~ergoLattice.nodes.size;
			var isSpinSlot = activeFader < 8;
			var isActive   = if(isSpinSlot) { sp.nodeIdx.notNil and: { sp.nodeIdx < nNodes } } { true };
			if(isActive) {
				var topPad = 24.0 * s, trackH = uv.bounds.height - (56.0 * s);
				var norm   = (1.0 - ((y - topPad) / trackH)).clip(0.0, 1.0);
				~ergoSetStudioParam.value(sp.key, sp.lo + (norm * (sp.hi - sp.lo)));
			};
		};
	};

	faderView.mouseUpAction = { activeFader = nil };

	faderView.mouseWheelAction = { |uv, x, y, mod, xDelta, yDelta|
		var idx        = ((x / uv.bounds.width) * 16.0).floor.clip(0, 15).asInteger;
		var sp         = ~ergoFaderSpecs[idx];
		var nNodes     = ~ergoLattice.nodes.size;
		var isSpinSlot = idx < 8;
		var isActive   = if(isSpinSlot) { sp.nodeIdx.notNil and: { sp.nodeIdx < nNodes } } { true };
		var dir        = if(yDelta > 0) { 1 } { -1 };

		if(isActive) {
			if(sp.stepped) {
				~ergoSetFocusNode.value(~ergoLattice.focusNode + dir);
			} {
				var cur = if(isSpinSlot) { ~ergoLattice.nodes[sp.nodeIdx].spinTarget } { ~ergoState[sp.key] ? sp.def };
				~ergoSetStudioParam.value(sp.key, cur + (dir * (sp.hi - sp.lo) * 0.025));
			};
		};
	};

	// ---------------------------------------------------------------------
	// 7. KEYBOARD SHORTCUTS (FOCUS, DEQUE PUSH/POP/RESET, TOPO, REGIME, MODES)
	// ---------------------------------------------------------------------
	win.view.keyDownAction = { |v, char, mod, unicode, keycode|
		if(mod.isShift) {
			~ergoShiftMask = ~ergoShiftMask.bitOr(4);
			if(~ergoUpdateShiftBank.notNil) { ~ergoUpdateShiftBank.value };
		};
		if((char == $[) or: { keycode == 123 }) { ~ergoSetFocusNode.value(~ergoLattice.focusNode - 1) };
		if((char == $]) or: { keycode == 124 }) { ~ergoSetFocusNode.value(~ergoLattice.focusNode + 1) };
		if((char == $,) or: { char == $< })     { if(~ergoPopDeque.notNil)  { ~ergoPopDeque.value(\front) } };
		if((char == $.) or: { char == $> })     { if(~ergoPushDeque.notNil) { ~ergoPushDeque.value(\front) } };
		if((char == $-) or: { char == $_ })     { if(~ergoPopDeque.notNil)  { ~ergoPopDeque.value(\back) } };
		if((char == $=) or: { char == $+ })     { if(~ergoPushDeque.notNil) { ~ergoPushDeque.value(\back) } };
		if(char == $0)                          { if(~ergoResetDequeTo8.notNil) { ~ergoResetDequeTo8.value } };
		if((char == $t) or: { char == $T })     { ~ergoSetTopology.value((~ergoState[\activeTopology] ? 0) + 1) };
		if((char == $g) or: { char == $G })     { ~ergoSetGpuRegime.value((~ergoState.activeRegime ? 0) + 1) };
		if((char >= $1) and: { char <= $4 } and: { ~ergoSetDeckMode.notNil }) {
			var mIdx = char.ascii - $1.ascii;
			~ergoSetDeckMode.value(0, mIdx, false, nil);
			~ergoSetDeckMode.value(1, mIdx, false, nil);
		};
	};

	win.view.keyUpAction = { |v, char, mod|
		if(mod.isShift.not and: { (~ergoShiftMask.bitAnd(4)) > 0 }) {
			~ergoShiftMask = ~ergoShiftMask.bitAnd(4.bitNot);
			if(~ergoUpdateShiftBank.notNil) { ~ergoUpdateShiftBank.value };
		};
	};

	win.layout = VLayout(
		topBar,
		[radarView, stretch: 1],
		logStrip,
		deckBar,
		padGrid,
		faderView
	).margins_([(8 * s).round, (8 * s).round, (8 * s).round, (8 * s).round]).spacing_((5 * s).round);

	// ---------------------------------------------------------------------
	// 8. GLOBAL UI SYNCHRONIZATION HOOKS
	// ---------------------------------------------------------------------
	~ergoWin = win;
	~ergoSyncDequeGUI = {
		if(win.notNil and: { win.isClosed.not }) {
			syncDequeControls.value(true);
			faderView.refresh;
		};
	};
	~ergoSyncPadBankGUI = {
		if(win.notNil and: { win.isClosed.not }) { syncPadButtons.value(true) };
	};
	~ergoSyncTopoGUI = {
		if(topoMenu.notNil and: { win.notNil } and: { win.isClosed.not }) {
			topoMenu.value = ~ergoState[\activeTopology] ? 0;
		};
	};
	~ergoSyncRegimeGUI = {
		if(win.notNil and: { win.isClosed.not }) {
			regimeBtns.do { |b, k| b.value = if(k == (~ergoState.activeRegime ? 0)) { 1 } { 0 } };
		};
	};
	~ergoSyncVulkanBtn = {
		if(btnVk.notNil and: { win.notNil } and: { win.isClosed.not }) {
			btnVk.value = if(~ergoScinServer.notNil) { 0 } { 1 };
		};
	};

	~ergoRefreshGui = {
		if(win.notNil and: { win.isClosed.not }) {
			var nNow  = ~ergoLattice.nodes.size;
			var mWind = ~ergoLattice[\windingM] ? 0;
			lblTelem.string =
				"N: " ++ nNow ++ "  |  " ++
				"COH R: " ++ (~ergoLattice.orderR * 100).round(0.1) ++ "%  |  " ++
				"m: " ++ (if(mWind > 0) { "+" } { "" }) ++ mWind ++ "  |  " ++
				"1τ: " ++ ~ergoLattice.tripSec.round(0.1) ++ "s  |  " ++
				"c_s: " ++ ~ergoLattice.cSpeed.round(0.01) ++ "  |  " ++
				"SOL: " ++ ~ergoLattice.solitons.size ++ "  |  " ++
				"SUB " ++ (~ergoLattice.subRms * 100).round.asInteger ++ "%  " ++
				"MID " ++ (~ergoLattice.midRms * 100).round.asInteger ++ "%  " ++
				"FDN " ++ (~ergoLattice.cavernRms * 100).round.asInteger ++ "%";

			radarView.refresh;
			logStrip.refresh;
			faderView.refresh;

			guiTick = guiTick + 1;
			if((guiTick & 3) == 0) {
				syncPadButtons.value(false);
				syncDequeControls.value(false);
			};
		};
	};

	win.front;
};

buildStudioGUI.value;
)