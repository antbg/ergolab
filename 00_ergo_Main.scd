// =========================================================================
// 00_ergo_Main.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N MASTER LOADER & HOT-RELOAD HARNESS
// Author: A. B. Georgiev, Independent Researcher
//
// PLACE ALL MODULE FILES IN THE SAME DIRECTORY & EVALUATE THIS FILE:
//   00_ergo_Main.scd               (Master Boot, Deque & Live-Reload API)
//   01_ergo_AudioDSP.scd           (Variable-N scsynth DSP, ASR Gates & FDN)
//   02_ergo_StateAndTopologies.scd (Elastic Deque N=2..16 & 4 Topologies)
//   03_ergo_PhysicsEngine.scd      (60 Hz SystemClock Kuramoto, Gauge & VFX)
//   04a_ergo_Semaphores_M0_M1.scd  (Modes 0 & 1: Core, Laplacians, Valves)
//   04b_ergo_Semaphores_M2_M3.scd  (Modes 2 & 3: C_N Bloch, Spectral, Regs)
//   05_ergo_HardwareMIDI.scd       (FLX4 Deque PLAY/CUE, Sticky Knobs & LEDs)
//   06a_ergo_RadarRenderer.scd     (Qt6 7-Layer Auto-Zooming Radar Engine)
//   06b_ergo_StudioWindow.scd      (125% Qt6 Studio Console & Deque Strip)
//   07_ergo_VulkanScint.scd        (Native #version 450 GLSL-UBO Vulkan GPU)
//   08_ergo_AutonomyEngine.scd     (Closed-Ecology Autopoietic Agency Engine)
//
// LIVE-RELOAD & REPL COMMANDS (SAFE TO CALL ANYTIME WHILE PLAYING):
//   ~ergoOpenGUI.value;            // Reopen or rebuild Qt6 Studio Window
//   ~ergoReloadRadar.value;        // Hot-swap 06a Radar drawFunc in < 5 ms
//   ~ergoReloadAutonomy.value;     // Hot-swap 08 Autonomy Engine live
//   ~ergoToggleAutonomy.value;     // Toggle Auto: OFF <-> LIVE (or Key [A])
//   ~ergoReloadSemaphores.value;   // Hot-reload 04a/04b 128-semaphore table
//   ~ergoReloadMIDI.value;         // Re-scan & rebind DDJ-FLX4 MIDI + LEDs
//   ~ergoBootVulkan.value;         // Boot / attach GLSL-UBO Vulkan viewport
//   ~ergoQuitVulkan.value;         // Quit Vulkan while keeping audio & GUI
//   ~ergoSetDequeSize.value(12);   // Jump/step Deque to any N in [2..16]
//   ~ergoCleanup.value;            // Full graceful shutdown of all modules
//
// OPTIONAL PRE-BOOT FLAGS (SET BEFORE EVALUATING THIS FILE IF DESIRED):
//   ~ergoAutoStartAutonomy = true; // Boot directly with Auto: LIVE enabled
//   ~ergoAutoBootVulkan    = true; // Auto-launch 07_ergo_VulkanScint on boot
//   ~ergoScintWidth        = 1920; // Vulkan viewport width  (default 1920)
//   ~ergoScintHeight       = 1080; // Vulkan viewport height (default 1080)
//   ~ergoUiScale           = 1.25; // Qt6 Studio UI scale (1.0, 1.25, 1.5)
// =========================================================================

(
var resolveRootDir;

// Resolve module directory synchronously before async `waitForBoot` runs
resolveRootDir = {
	var path = thisProcess.nowExecutingPath;
	if(path.isNil) {
		path = try { Document.current.path } { nil };
	};
	if(path.notNil) {
		PathName(path).pathOnly;
	} {
		~ergoRootDir ? Platform.userAppSupportDir;
	};
};
~ergoRootDir = resolveRootDir.value;

// Safe module loader with structured error reporting
~ergoLoadModule = { |fileName, required = true|
	var fullPath = ~ergoRootDir +/+ fileName;
	var ok = false;
	if(File.exists(fullPath)) {
		try {
			fullPath.load;
			ok = true;
			("[ERGO-BOOT] Loaded module: " ++ fileName).postln;
		} { |err|
			("[ERGO-BOOT] ERROR while loading " ++ fileName ++ ": " ++ err.errorString).warn;
		};
	} {
		if(required) {
			("[ERGO-BOOT] Missing module in " ++ ~ergoRootDir ++ ": " ++ fileName).warn;
		};
	};
	ok;
};

// Configure scsynth real-time memory & node headroom for up to N = 16 autopoiets
// plus 48 concurrent Resonz solitons, seals, and the 2x2 Hadamard Cavern FDN
s.options.numOutputBusChannels = 2;
s.options.memSize              = 65536 * 2;
s.options.numWireBufs          = 512;
s.options.maxNodes             = 2048;

s.waitForBoot({
	var loadSemaphoreModules;

	// Supports either split (`04a` + `04b`) or seamlessly bundled (`04_ergo_Semaphores_128.scd`)
	loadSemaphoreModules = {
		if(File.exists(~ergoRootDir +/+ "04a_ergo_Semaphores_M0_M1.scd")) {
			~ergoLoadModule.value("04a_ergo_Semaphores_M0_M1.scd", true);
			~ergoLoadModule.value("04b_ergo_Semaphores_M2_M3.scd", false);
		} {
			if(File.exists(~ergoRootDir +/+ "04_ergo_Semaphores_128.scd")) {
				~ergoLoadModule.value("04_ergo_Semaphores_128.scd", true);
			} {
				"[ERGO-BOOT] Neither 04a/04b nor 04_ergo_Semaphores_128.scd found.".warn;
			};
		};
	};

	// ---------------------------------------------------------------------
	// 0. CLEAN UP ANY PREVIOUS SESSION BEFORE RE-INITIALIZING
	// ---------------------------------------------------------------------
	if(~ergoCleanup.notNil) {
		try { ~ergoCleanup.value } { |err|
			("[ERGO-BOOT] Previous session cleanup note: " ++ err.errorString).postln;
		};
		0.05.wait;
		s.sync;
	};

	// ---------------------------------------------------------------------
	// 1. MASTER SHUTDOWN & HOT-RELOAD COMMAND HARNESS
	//    (Defined prior to module boot so UI buttons & 08 wrappers find hooks)
	// ---------------------------------------------------------------------
	~ergoOpenGUI = {
		{
			if(~ergoDetachAutonomy.notNil) { ~ergoDetachAutonomy.value };
			~ergoBaseStepPhysics   = nil;
			~ergoBaseRadarDrawFunc = nil;
			~ergoBaseOpenGUI       = nil;
			~ergoLoadModule.value("06a_ergo_RadarRenderer.scd", true);
			~ergoLoadModule.value("06b_ergo_StudioWindow.scd", true);
			~ergoLoadModule.value("08_ergo_AutonomyEngine.scd", false);
		}.defer;
	};

	~ergoReloadRadar = {
		{
			var hadAutonomy = ~ergoDetachAutonomy.notNil;
			if(hadAutonomy) { ~ergoDetachAutonomy.value; ~ergoBaseRadarDrawFunc = nil };
			~ergoLoadModule.value("06a_ergo_RadarRenderer.scd", true);
			if(hadAutonomy) { ~ergoLoadModule.value("08_ergo_AutonomyEngine.scd", false) };
			if(~ergoBindRadarDrawFunc.notNil) { ~ergoBindRadarDrawFunc.value };
		}.defer;
	};

	~ergoReloadAutonomy = {
		{
			~ergoLoadModule.value("08_ergo_AutonomyEngine.scd", true);
		}.defer;
	};

	~ergoReloadSemaphores = {
		{
			loadSemaphoreModules.value;
			if(~ergoSyncPadBankGUI.notNil) { ~ergoSyncPadBankGUI.value };
			if(~ergoSyncPadLeds.notNil)    { ~ergoSyncPadLeds.value(true) };
		}.defer;
	};

	~ergoReloadMIDI = {
		~ergoLoadModule.value("05_ergo_HardwareMIDI.scd", true);
	};

	~ergoBootVulkan = {
		case
		{ File.exists(~ergoRootDir +/+ "07_ergo_VulkanScint.scd") } {
			~ergoLoadModule.value("07_ergo_VulkanScint.scd", true);
		}
		{ File.exists(~ergoRootDir +/+ "07_ergo_Scint.scd") } {
			~ergoLoadModule.value("07_ergo_Scint.scd", true);
		}
		{ true } {
			"[ERGO-VK] 07_ergo_VulkanScint.scd not found in module folder.".warn;
		};
	};

	~ergoQuitVulkan = {
		if(~ergoScintCleanup.notNil) { ~ergoScintCleanup.value };
	};

	// Programmatic REPL helper to step Deque to any target N in [2..16]
	~ergoSetDequeSize = { |targetN = 8, side = \back|
		if(~ergoLattice.notNil and: { ~ergoLattice.nodes.notNil }) {
			var tgt   = targetN.round.asInteger.clip(~ergoMinNodes ? 2, ~ergoMaxNodes ? 16);
			var guard = 0;
			while { (~ergoLattice.nodes.size < tgt) and: { guard < 32 } } {
				if(~ergoPushDeque.notNil) { ~ergoPushDeque.value(side) };
				guard = guard + 1;
			};
			while { (~ergoLattice.nodes.size > tgt) and: { guard < 32 } } {
				if(~ergoPopDeque.notNil) { ~ergoPopDeque.value(side) };
				guard = guard + 1;
			};
			~ergoLattice.nodes.size;
		};
	};

	~ergoCleanup = {
		try {
			if(~ergoDetachAutonomy.notNil) { ~ergoDetachAutonomy.value };
			~ergoDetachAutonomy    = nil;
			~ergoBaseStepPhysics   = nil;
			~ergoBaseRadarDrawFunc = nil;
			~ergoBaseOpenGUI       = nil;
		} {};
		try { if(~ergoStopPhysics.notNil) { ~ergoStopPhysics.value } } {};
		try {
			if(~ergoTopoMorphRoutine.notNil) {
				~ergoTopoMorphRoutine.stop;
				~ergoTopoMorphRoutine = nil;
			};
		} {};
		try { if(~ergoFreeMIDI.notNil)       { ~ergoFreeMIDI.value } } {};
		try { if(~ergoScintCleanup.notNil)   { ~ergoScintCleanup.value } } {};
		try { if(~ergoCloseStudioGUI.notNil) { ~ergoCloseStudioGUI.value(true) } } {};
		try { if(~ergoFreeAudioDSP.notNil)   { ~ergoFreeAudioDSP.value } } {};
		"[ERGO] Full Variable-N laboratory shutdown complete.".postln;
	};

	// ---------------------------------------------------------------------
	// 2. SEQUENTIAL MODULE BOOT SEQUENCE (02 -> 01 -> 04 -> 03 -> 05 -> 06 -> 08)
	// ---------------------------------------------------------------------
	// A. Variable-N Deque State (N = 2..16), 4 Topologies & Graph Algebra
	~ergoLoadModule.value("02_ergo_StateAndTopologies.scd", true);

	// B. Pure scsynth Audio Engine (Compiles SynthDefs, syncs & spawns voices)
	~ergoLoadModule.value("01_ergo_AudioDSP.scd", true);
	s.sync;

	// C. Complete 128-Operator Variable-N Topological Semaphore Basis
	loadSemaphoreModules.value;

	// D. Unified 60 Hz SystemClock Physics, Berry Gauge & VFX Integrator
	~ergoLoadModule.value("03_ergo_PhysicsEngine.scd", true);

	// E. Pioneer DDJ-FLX4 Deque PLAY/CUE, Sticky 8-Knob Bank & LED Engine
	~ergoLoadModule.value("05_ergo_HardwareMIDI.scd", true);

	// F. Hot-Reloadable Qt6 7-Layer Auto-Zooming Radar & Studio Console
	~ergoLoadModule.value("06a_ergo_RadarRenderer.scd", true);
	~ergoLoadModule.value("06b_ergo_StudioWindow.scd", true);

	// G. Closed-Ecology Autopoietic Agency Engine (Adds [Auto: OFF/LIVE] & Key [A])
	if(~ergoLoadModule.value("08_ergo_AutonomyEngine.scd", false)) {
		if((~ergoAutoStartAutonomy ? false) and: { ~ergoSetAutonomy.notNil }) {
			~ergoSetAutonomy.value(true);
		};
	};

	// H. Optional Auto-Boot for GLSL-UBO Vulkan ScinServer
	if(~ergoAutoBootVulkan ? false) {
		~ergoBootVulkan.value;
	};

	("[ERGO-BOOT] Variable-N Laboratory Live (N = " ++
		(if(~ergoLattice.notNil) { ~ergoLattice.nodes.size } { 8 }) ++
		", Range " ++ (~ergoMinNodes ? 2) ++ ".." ++ (~ergoMaxNodes ? 16) ++
		"). Press [A] for Autonomy; click 'Boot Vk' for Vulkan GLSL.").postln;
});
)