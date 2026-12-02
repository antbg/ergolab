// =========================================================================
// 07_ergo_VulkanScint.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N NATIVE GLSL VULKAN ENGINE (UBO)
//
// Powered by the upgraded Scintillator fork (`ScinthDef.fromGLSL` + mapped
// `std140` Uniform Buffers, zero per-frame command-buffer rebuilds):
//   - Compiles ONE ~3.4 KB `#version 450` fragment shader (`\ergoWavefieldGLSL`)
//     covering all 4 Regimes (Lattice, Cymatic, Wormhole Static, Wormhole
//     Retarded) and variable N = 2..16 coupled autopoiets.
//   - Streams live (x_i, y_i) GPU positions and auto-zoom scale at 60 Hz so
//     topology morphs and deque push/pop transitions glide smoothly in Vulkan.
//   - Tracks per-node birth & evaporation envelopes (`gpuVis` 0 <-> 1) so
//     newly bifurcated horizons bloom open and popped horizons evaporate
//     smoothly into vacuum without pops or index-shift jumps.
// =========================================================================

(
var scinClass = \ScinServer.asClass;
var optsClass = \ScinServerOptions.asClass;
var defClass  = \ScinthDef.asClass;

if(scinClass.isNil or: { optsClass.isNil } or: { defClass.isNil }) {
	"[ERGO-VK] Scintillator Quark not found in sclang class library. Audio DSP & Qt6 Radar remain active.".warn;
} {
	if(defClass.respondsTo(\fromGLSL).not) {
		"[ERGO-VK] ScinthDef.fromGLSL not found! Ensure Edit -> Preferences -> Interpreter points to your upgraded Scintillator fork and recompile class library (Ctrl+Shift+L).".warn;
	} {
		var maxSlots = 16;
		var scinOpts, defaultParams, glslSource;
		var wrapTwoPi, wrapPi, nxKeys, nyKeys, npKeys, nsKeys, neKeys, nvKeys, npolKeys, nratKeys;

		// Clean up any previous Scintillator session before re-booting
		if(~ergoScintCleanup.notNil) { ~ergoScintCleanup.value };

		wrapTwoPi = { |a|
			var r = a % 2pi;
			if(r < 0.0) { r + 2pi } { r };
		};

		wrapPi = { |a|
			var r = (a + pi) % 2pi;
			if(r < 0.0) { r = r + 2pi };
			r - pi;
		};

		// Pre-intern parameter symbols matching aligned `u_paramVec4` slots:
		//   vec4[0]      : regime, nSlots, camScale, pyScale
		//   vec4[1]      : wk, wg, braid, bPhi
		//   vec4[2]      : palR, palB, normGain, seamCut
		//   vec4[3..18]  : (nx_i, ny_i, np_i, ns_i)     for i = 0..15
		//   vec4[19..34] : (ne_i, nv_i, npol_i, nrat_i) for i = 0..15
		nxKeys   = Array.fill(maxSlots, { |i| ("nx"   ++ i).asSymbol });
		nyKeys   = Array.fill(maxSlots, { |i| ("ny"   ++ i).asSymbol });
		npKeys   = Array.fill(maxSlots, { |i| ("np"   ++ i).asSymbol });
		nsKeys   = Array.fill(maxSlots, { |i| ("ns"   ++ i).asSymbol });
		neKeys   = Array.fill(maxSlots, { |i| ("ne"   ++ i).asSymbol });
		nvKeys   = Array.fill(maxSlots, { |i| ("nv"   ++ i).asSymbol });
		npolKeys = Array.fill(maxSlots, { |i| ("npol" ++ i).asSymbol });
		nratKeys = Array.fill(maxSlots, { |i| ("nrat" ++ i).asSymbol });

		defaultParams = [
			\regime,   0.0,   \nSlots,   8.0,   \camScale, 0.84,  \pyScale, 1.12,
			\wk,       5.067, \wg,       0.18,  \braid,    0.0,   \bPhi,    0.0,
			\palR,     0.16,  \palB,     1.10,  \normGain, 1.0,   \seamCut, 0.0
		];
		maxSlots.do { |i|
			var col = i % 4;
			var gx  = [-0.93, -0.31, 0.31, 0.93][col];
			var gy  = if(i < 4) { -0.4928 } { 0.4928 };
			defaultParams = defaultParams ++ [
				nxKeys[i], gx, nyKeys[i], gy, npKeys[i], (i * 0.78539816) % 2pi, nsKeys[i], -22.0
			];
		};
		maxSlots.do { |i|
			var vis = if(i < 8) { 1.0 } { 0.0 };
			var pol = if(i < 4) { -1.0 } { 1.0 };
			defaultParams = defaultParams ++ [
				neKeys[i], 0.68 * vis, nvKeys[i], vis, npolKeys[i], pol, nratKeys[i], 1.0
			];
		};

		// -----------------------------------------------------------------
		// 1. NATIVE #version 450 VARIABLE-N CONTINUOUS WAVEFIELD SHADER
		// -----------------------------------------------------------------
		glslSource = "
void main() {
    int reg    = int(u_regime + 0.5);
    int nSlots = clamp(int(u_nSlots + 0.5), 1, 16);

    // Aspect-preserving symplectic coordinate braid (+Y up: Upper Row top, Lower Row bottom)
    float rawX = v_normPos.x * u_camScale;
    float rawY = -v_normPos.y * u_camScale;
    float px   = rawX + sin(rawY * u_wk + u_bPhi) * u_braid;
    float pyS  = (rawY + cos(rawX * u_wk - u_bPhi) * u_braid) * u_pyScale;

    float totSh = 1.0;
    vec3  cLin  = vec3(0.0);

    if (reg == 0) {
        // REGIME 0 (1): COUPLED ERGOSPHERIC LATTICE
        float lumSum = 0.0;
        float hotSum = 0.0;
        for (int i = 0; i < nSlots; ++i) {
            vec4  kin    = u_paramVec4[3 + i];
            vec4  dyn    = u_paramVec4[19 + i];
            float dxi    = px - kin.x;
            float dyi    = pyS - kin.y;
            float rSq    = dxi * dxi + dyi * dyi;
            float r4     = rSq * rSq;
            float invPot = 1.0 / (r4 + 0.000028);
            float ang    = rSq * kin.w + kin.z;
            float uRot   = dxi * cos(ang) + dyi * sin(ang);
            float lum    = ((uRot * uRot + 0.0014) * invPot) * dyn.x;
            lumSum += lum;
            hotSum += lum * dyn.x;
            totSh  *= (1.0 - dyn.y * (0.000028 * invPot));
        }
        float wxy  = cos(px * u_wk) * cos(pyS * u_wk);
        float web  = (wxy * wxy) * u_wg;
        float cool = lumSum * 0.013 * u_normGain + web;
        float hot  = hotSum * 0.019 * u_normGain;

        cLin = totSh * vec3(
            cool * u_palR + hot * 1.55,
            cool * 0.86   + hot * 0.64,
            cool * u_palB + hot * 0.20
        );

    } else if (reg == 1) {
        // REGIME 1 (2): CYMATIC PHASED ARRAY (Chladni Nodal Mandalas)
        float k48     = u_wk * 4.8;
        float sumPsi  = 0.0;
        float difPsi  = 0.0;
        float hotRims = 0.0;
        for (int i = 0; i < nSlots; ++i) {
            vec4  kin     = u_paramVec4[3 + i];
            vec4  dyn     = u_paramVec4[19 + i];
            float dxi     = px - kin.x;
            float dyi     = pyS - kin.y;
            float rSq     = dxi * dxi + dyi * dyi;
            float r4      = rSq * rSq;
            float invPot  = 1.0 / (r4 + 0.000028);
            float waveArg = (rSq * k48 - (rSq * 0.20) * kin.w) - kin.z;
            float psi     = (cos(waveArg) * dyn.x) / (rSq + 0.044);
            sumPsi  += psi;
            difPsi  += psi * dyn.z;
            hotRims += (invPot * dyn.x) * dyn.x;
            totSh   *= (1.0 - dyn.y * (0.000028 * invPot));
        }
        float pScale    = 0.14 * sqrt(u_normGain);
        float psiTot    = sumPsi * pScale;
        float psiDelta  = difPsi * pScale;
        float cymatic   = (psiTot * psiTot) * (0.48 + u_wg);
        float crossMode = (psiDelta * psiDelta) * 0.25;
        float hr        = hotRims * 0.000038 * u_normGain;

        cLin = totSh * vec3(
            (cymatic * 1.6) * u_palR + crossMode * 0.28 + hr * 1.55,
            cymatic * 0.86           + crossMode * 0.62 + hr * 0.66,
            cymatic * u_palB         + crossMode * 1.25 + hr * 0.18
        );

    } else if (reg == 2) {
        // REGIME 2 (3A): WORMHOLE HYPERGRAPH — QUASI-STATIC (c_s -> infinity)
        float sumF   = 0.0;
        float difF   = 0.0;
        float hotCor = 0.0;
        for (int i = 0; i < nSlots; ++i) {
            vec4  kin    = u_paramVec4[3 + i];
            vec4  dyn    = u_paramVec4[19 + i];
            float dxi    = px - kin.x;
            float dyi    = pyS - kin.y;
            float rSq    = dxi * dxi + dyi * dyi;
            float r4     = rSq * rSq;
            float invPot = 1.0 / (r4 + 0.000028);
            float ang    = (rSq * 1.35) * kin.w + kin.z;
            float dip    = ((dxi * cos(ang) + dyi * sin(ang)) * dyn.x) / (rSq + 0.036);
            sumF   += dip;
            difF   += dip * dyn.z;
            hotCor += (invPot * dyn.x) * dyn.x;
            totSh  *= (1.0 - dyn.y * (0.000028 * invPot));
        }
        float fScale     = 0.58 * sqrt(u_normGain);
        float sF         = sumF * fScale;
        float dF         = difF * fScale;
        float bridgeFlux = (sF * sF) * (0.46 + u_wg);
        float shearFlux  = (dF * dF) * (0.54 + 0.80 * u_wg);
        float hc         = hotCor * 0.000040 * u_normGain;

        cLin = totSh * vec3(
            bridgeFlux * 0.24            + (shearFlux * 3.8) * u_palR + hc * 1.55,
            bridgeFlux * 0.80            + shearFlux * 0.28           + hc * 0.58,
            (bridgeFlux * 1.28) * u_palB + shearFlux * 1.22           + hc * 0.24
        );

    } else {
        // REGIME 3 (3B): WORMHOLE HYPERGRAPH — CAUSALLY RETARDED (phi_i - omega_i * r / c_s)
        float sumF   = 0.0;
        float difF   = 0.0;
        float hotCor = 0.0;
        for (int i = 0; i < nSlots; ++i) {
            vec4  kin     = u_paramVec4[3 + i];
            vec4  dyn     = u_paramVec4[19 + i];
            float dxi     = px - kin.x;
            float dyi     = pyS - kin.y;
            float rSqRaw  = dxi * dxi + dyi * dyi;
            float rSqSafe = rSqRaw + 0.0004;
            float r       = sqrt(rSqSafe);
            float r4      = rSqRaw * rSqRaw;
            float invPot  = 1.0 / (r4 + 0.000028);
            float ang     = r * kin.w + kin.z;
            float dip     = ((dxi * cos(ang) + dyi * sin(ang)) * dyn.x) / (rSqSafe + 0.042);
            sumF   += dip;
            difF   += dip * dyn.z;
            hotCor += (invPot * dyn.x) * dyn.x;
            totSh  *= (1.0 - dyn.y * (0.000028 * invPot));
        }
        float rScale     = sqrt(u_normGain);
        float sF         = sumF * rScale;
        float dF         = difF * rScale;
        float bridgeFlux = (sF * sF) * (0.144 + 0.314 * u_wg);
        float shearFlux  = (dF * dF) * (0.169 + 0.251 * u_wg);
        float hc         = hotCor * 0.000038 * u_normGain;

        cLin = totSh * vec3(
            bridgeFlux * 0.24            + (shearFlux * 3.8) * u_palR + hc * 1.55,
            bridgeFlux * 0.80            + shearFlux * 0.28           + hc * 0.58,
            (bridgeFlux * 1.28) * u_palB + shearFlux * 1.22           + hc * 0.24
        );
    }

    cLin = max(vec3(0.0), cLin);
    fragColor = vec4(cLin / (vec3(1.0) + cLin), 1.0);
}
";

		// -----------------------------------------------------------------
		// 2. SMOOTHED 60 FPS BRIDGE STATE & DYING-HORIZON EVAPORATION POOL
		// -----------------------------------------------------------------
		~ergoGpuBridge = (
			subSmooth:   0.0,
			midSmooth:   0.0,
			cavSmooth:   0.0,
			fluxSmooth:  0.0,
			braidSmooth: 0.0,
			bPhi:        0.0,
			wkSmooth:    5.067,
			palSmooth:   0.0,
			zoomSmooth:  1.0,
			isoSmooth:   0.0,
			prevNodes:   List.new,
			dyingNodes:  List.new
		);

		scinOpts = optsClass.new;
		scinOpts.width  = ~ergoScintWidth  ? 1920;
		scinOpts.height = ~ergoScintHeight ? 1080;
		if(scinOpts.respondsTo(\logLevel_)) { scinOpts.logLevel = 2 };

		~ergoScinServer = scinClass.new(scinOpts);
		scinClass.default = ~ergoScinServer;
		~ergoScinServer.boot;

		// -----------------------------------------------------------------
		// 3. BOOT VULKAN SERVER, COMPILE SINGLE GLSL SHADER & BIND HOOKS
		// -----------------------------------------------------------------
		~ergoScinServer.waitForBoot({
			var srv = ~ergoScinServer;

			defClass.fromGLSL(\ergoWavefieldGLSL, defaultParams, glslSource).add(srv);
			srv.sync;

			while { srv.notNil and: { srv.serverRunning } and: { srv.defaultGroup.isNil } } {
				if(srv.respondsTo(\initTree)) { srv.initTree };
				if(srv.defaultGroup.isNil and: { srv.respondsTo(\prInitTree) }) { srv.prInitTree };
				0.02.wait;
			};

			~ergoActiveScinth = \Scinth.asClass.new(\ergoWavefieldGLSL, [
				\regime, (~ergoState.notNil).if({ (~ergoState[\activeRegime] ? 0).asFloat }, { 0.0 })
			], srv.defaultGroup);

			// Regime & Topology changes are now pure zero-rebuild UBO updates!
			~ergoSetScintRegime   = { |rIdx| /* Tracked continuously at 60 Hz via u_regime */ };
			~ergoSetScintTopology = { |tIdx| /* Tracked continuously at 60 Hz via live (nx_i, ny_i) */ };

			// 60 Hz SystemClock UBO Streamer (Supports Live Deque Push/Pop & Morphs)
			~ergoScintStep = { |dt|
				if(~ergoScinServer.isNil or: { ~ergoScinServer.serverRunning.not }) {
					if(~ergoScintCleanup.notNil) { ~ergoScintCleanup.value };
				} {
					var br  = ~ergoGpuBridge;
					var lat = ~ergoLattice;
					var st  = ~ergoState;
					if(lat.notNil and: { st.notNil } and: { ~ergoActiveScinth.notNil }) {
						var liveNodes      = lat.nodes;
						var nLive          = liveNodes.size.clip(1, maxSlots);
						var coup           = st.coupling;
						var tors           = st.torsion;
						var activeReg      = (st[\activeRegime] ? 0).clip(0, 3);
						var isRetarded     = (activeReg == 3);
						var rewiredOn      = lat.rewired;
						var cryoOn         = (lat.adiabaticTimer > 0.0) or: { (lat[\fdnFlushTimer] ? 0.0) > 0.0 };
						var overclockOn    = lat.overclockTimer > 0.0;
						var dilOn          = (lat[\dilationTimer] ? 0.0) > 0.0;
						var newtOn         = (lat[\newtonTimer] ? 0.0) > 0.0;
						var firewallOn     = ((lat.firewallTimer ? 0.0) > 0.0) or: { (lat[\meridionalTimer] ? 0.0) > 0.0 };
						var berryOn        = lat[\berryFluxActive] ? false;
						var glbRepel       = (lat[\globalRepelTimer] ? 0.0) > 0.0;
						var subRaw         = lat.subRms * 2.6;
						var midRaw         = (lat.midRms * 2.8).min(1.4);
						var cavRaw         = (lat.cavernRms * 2.6).min(1.5);
						var metricMul      = (if(overclockOn) { 1.85 } { 1.0 }) *
							(if(dilOn)  { 0.42 } { 1.0 }) *
							(if(newtOn) { 3.20 } { 1.0 });
						var csVis          = ((0.17 + ((coup ** 1.6) * 3.63)) * metricMul).max(0.08);
						var retSlew        = exp(((dt * csVis).neg) / 0.75);
						var statSlew       = exp(dt.neg / 0.65);
						var staticSnapSlew = if(activeReg == 2) { exp(dt.neg / 0.12) } { statSlew };
						var phiAlpha       = 1.0 - exp(dt.neg / 0.075);
						var visRise        = 1.0 - exp(dt.neg / 0.085);
						var visDecay       = exp(dt.neg / 0.095);
						var tempRise       = exp(dt.neg / 0.26);
						var tempFall       = exp(dt.neg / 0.74);
						var zoomTgt        = (st[\radarZoomScale] ? 1.0).clip(0.65, 1.35);
						var isoTgt         = (st[\radarIsoMix] ? 0.0).clip(0.0, 1.0);
						var fluxTarget     = 0.0;
						var lw             = lat.lastWave;
						var allowOpPulse   = isRetarded.not or: { lw.isGlobal };
						var opPulse        = 0.0;
						var scaleX, scaleY, pyScale, camScale, normGain, wg, palR, palB;
						var braidTarget, wkTarget, palTarget, slotCount, args;

						// A. Capture any popped nodes into `dyingNodes` for smooth 280 ms evaporation
						br.prevNodes.do { |oldNd|
							if(liveNodes.includes(oldNd).not and: { (oldNd[\gpuVis] ? 0.0) > 0.03 }) {
								if(br.dyingNodes.size < 8) {
									br.dyingNodes.add((
										x:           oldNd.x,
										y:           oldNd.y,
										row:         oldNd.row,
										formRatio:   oldNd.formRatio,
										gpuPhi:      oldNd[\gpuPhi]      ? oldNd.phase,
										gpuSpinStat: oldNd[\gpuSpinStat] ? -22.0,
										gpuSpinRet:  oldNd[\gpuSpinRet]  ? -2.2,
										gpuTemp:     oldNd[\gpuTemp]     ? 0.5,
										gpuVis:      oldNd[\gpuVis]      ? 1.0
									));
								};
							};
						};
						br.prevNodes = List.newFrom(liveNodes);

						(br.dyingNodes.size - 1).forBy(0, -1, { |di|
							var dn = br.dyingNodes[di];
							dn[\gpuVis] = dn[\gpuVis] * visDecay;
							if(dn[\gpuVis] < 0.015) { br.dyingNodes.removeAt(di) };
						});

						// B. Smooth camera framing & audio telemetry
						br.zoomSmooth = (br.zoomSmooth * 0.90) + (zoomTgt * 0.10);
						br.isoSmooth  = (br.isoSmooth  * 0.90) + (isoTgt  * 0.10);
						scaleX   = (1.409 * (1.0 - br.isoSmooth)) + (1.365 * br.isoSmooth);
						scaleY   = (1.449 * (1.0 - br.isoSmooth)) + (1.365 * br.isoSmooth);
						pyScale  = (1.120 * (1.0 - br.isoSmooth)) + (1.000 * br.isoSmooth);
						camScale = 0.84 / br.zoomSmooth.max(0.5);
						normGain = 8.0 / nLive.max(5).asFloat;

						br.subSmooth = if(subRaw > br.subSmooth) {
							(br.subSmooth * 0.35) + (subRaw * 0.65);
						} {
							br.subSmooth * 0.86;
						};
						br.midSmooth = (br.midSmooth * 0.82) + (midRaw * 0.18);
						br.cavSmooth = (br.cavSmooth * 0.86) + (cavRaw * 0.14);

						// C. Update per-node GPU state directly on each live node Event
						nLive.do { |i|
							var nd         = liveNodes[i];
							var md         = nd.mods;
							var isNew      = nd[\gpuVis].isNil;
							var prevPhi    = nd[\gpuPhi]      ? nd.phase;
							var prevStat   = nd[\gpuSpinStat] ? -22.0;
							var prevRet    = nd[\gpuSpinRet]  ? -2.2;
							var prevTemp   = nd[\gpuTemp]     ? 0.55;
							var prevVis    = if(isNew) { 0.04 } { nd[\gpuVis] };
							var dPhi       = wrapPi.value(nd.phase - prevPhi);
							var wardBoost  = case
								{ (md.amp ? 0.0) > 0.0 }         { 1.62 }
								{ (md[\conjMir] ? 0.0) > 0.0 }   { 1.50 }
								{ (md.shell ? 0.0) > 0.0 }       { 1.40 }
								{ (md[\balShield] ? 0.0) > 0.0 } { 1.25 }
								{ true }                         { 1.00 };
							var ratioTilt  = if((md.projection ? 0.0) > 0.0) {
								((nd.formRatio / nd.baseRatio.max(0.1)) ** 0.32).clip(0.72, 1.45);
							} {
								1.0;
							};
							var spinTgtStatic = -1.0 * nd.chi * (12.5 + (nd.effSpin * 22.0) + (coup * 5.5)) * wardBoost * ratioTilt;
							var isStasis      = ((md.pinned ? 0.0) > 0.0) or: { (md.sleep ? 0.0) > 0.0 } or: { (md[\brittle] ? 0.0) > 0.0 };
							var omegaI        = if(isStasis) {
								0.0;
							} {
								nd.chi * (0.9 + (nd.effSpin * 3.8)) * (if(overclockOn) { 1.85 } { 1.0 });
							};
							var spinTgtRet = ((omegaI.neg / csVis) * wardBoost).clip(-28.0, 28.0);
							var cloakScale = if((md.cloak ? 0.0) > 0.0) { 0.34 } { 1.0 };
							var sleepScale = if((md.sleep ? 0.0) > 0.0) { 0.78 } { 1.0 };
							var modHeat    =
								(if((md.amp ? 0.0) > 0.0)        { 0.34 } { 0.0 }) +
								(if((md.shell ? 0.0) > 0.0)      { 0.24 } { 0.0 }) +
								(if(((md.impulse ? 0.0) > 0.0) or: { (md.impulseRecv ? 0.0) > 0.0 }) { 0.40 } { 0.0 }) +
								(if((md[\merger] ? 0.0) > 0.0)   { 0.32 } { 0.0 }) +
								(if((md.gate ? 0.0) > 0.0)       { 0.18 } { 0.0 }) +
								(if((md.armorBreak ? 0.0) > 0.0) { 0.22 } { 0.0 }) -
								(if((md.iceStorm ? 0.0) > 0.0)   { 0.10 } { 0.0 });
							var tempTgt = ((0.42 + (nd.energy * 0.68) + modHeat + (br.subSmooth * 0.07)) * nd.weight * cloakScale * sleepScale).clip(0.08, 1.42);

							nd[\gpuVis]      = prevVis + ((1.0 - prevVis) * visRise);
							nd[\gpuPhi]      = prevPhi + (dPhi * phiAlpha);
							nd[\gpuSpinStat] = (prevStat * staticSnapSlew) + (spinTgtStatic * (1.0 - staticSnapSlew));
							nd[\gpuSpinRet]  = (prevRet  * retSlew)        + (spinTgtRet    * (1.0 - retSlew));
							nd[\gpuTemp]     = if(tempTgt > prevTemp) {
								(prevTemp * tempRise) + (tempTgt * (1.0 - tempRise));
							} {
								(prevTemp * tempFall) + (tempTgt * (1.0 - tempFall));
							};
						};

						// D. Global braid, wavenumber & blackbody palette modulation
						lat.solitons.do { |sol|
							var bell = (pi * sol.pos.clip(0.0, 1.0)).sin;
							fluxTarget = fluxTarget + ((bell * bell) * (if(sol.phantom) { 0.06 } { 0.14 }));
						};
						fluxTarget    = fluxTarget.clip(0.0, 0.45);
						br.fluxSmooth = (br.fluxSmooth * 0.93) + (fluxTarget * 0.07);

						if(allowOpPulse and: { lw.age < 1.35 }) {
							var sBell = (pi * (lw.age / 1.35).clip(0.0, 1.0)).sin;
							opPulse = sBell * sBell;
						};

						braidTarget = (
							(tors.abs * 0.055) +
							(if(rewiredOn)  { 0.075 } { 0.0 }) +
							(if(berryOn)    { 0.045 } { 0.0 }) +
							(if(firewallOn) { 0.035 } { 0.0 }) +
							(opPulse * (lw.shearBoost ? 0.028))
						).clip(0.0, 0.16);

						br.bPhi = wrapTwoPi.value(br.bPhi + (0.24 * dt * (if(berryOn) { 1.65 } { 1.0 })));

						wkTarget = (
							5.067 + (tors * 1.45) +
							(if(rewiredOn)   { 1.65 } { 0.0 }) +
							(if(overclockOn) { 1.15 } { 0.0 }) +
							(if(glbRepel)    { 1.25 } { 0.0 }) +
							(opPulse * 0.75)
						).clip(2.8, 9.4);

						palTarget = case
							{ cryoOn }         { -0.40 }
							{ dilOn }          { -0.26 }
							{ newtOn }         { -0.24 }
							{ glbRepel }       {  0.38 }
							{ firewallOn }     {  0.22 }
							{ berryOn }        {  0.24 }
							{ rewiredOn }      {  0.28 }
							{ overclockOn }    { -0.22 }
							{ opPulse > 0.05 } { lw.palBias ? 0.0 }
							{ true }           {  0.00 };

						br.braidSmooth = (br.braidSmooth * 0.94) + (braidTarget * 0.06);
						br.wkSmooth    = (br.wkSmooth    * 0.94) + (wkTarget    * 0.06);
						br.palSmooth   = (br.palSmooth   * 0.94) + (palTarget   * 0.06);

						palR = (0.16 + (br.palSmooth * 0.28)).clip(0.04, 0.65);
						palB = (1.10 - (br.palSmooth * 0.45)).clip(0.45, 1.45);
						wg   = (0.05 + (lat.orderR * 0.22) + (st.cavernGain * 0.22) + (br.cavSmooth * 0.15) + (br.fluxSmooth * 0.22)).clip(0.04, 0.80);

						slotCount = (nLive + br.dyingNodes.size).min(maxSlots);
						args = Array.new(24 + (slotCount * 16));
						args.addAll([
							\regime,   activeReg.asFloat,
							\nSlots,   slotCount.asFloat,
							\camScale, camScale,
							\pyScale,  pyScale,
							\wk,       br.wkSmooth,
							\wg,       wg,
							\braid,    br.braidSmooth,
							\bPhi,     br.bPhi,
							\palR,     palR,
							\palB,     palB,
							\normGain, normGain
						]);

						slotCount.do { |si|
							var src = if(si < nLive) { liveNodes[si] } { br.dyingNodes[si - nLive] };
							var vis = (src[\gpuVis] ? 1.0).clip(0.0, 1.0);
							var spv = if(isRetarded) { src[\gpuSpinRet] ? -2.2 } { src[\gpuSpinStat] ? -22.0 };
							var pol = if((src.row ? 0) == 0) { 1.0 } { -1.0 };
							args.addAll([
								nxKeys[si],   src.x * scaleX,
								nyKeys[si],   src.y * scaleY,
								npKeys[si],   src[\gpuPhi] ? 0.0,
								nsKeys[si],   spv,
								neKeys[si],   (src[\gpuTemp] ? 0.5) * vis,
								nvKeys[si],   vis,
								npolKeys[si], pol,
								nratKeys[si], src.formRatio ? 1.0
							]);
						};

						~ergoActiveScinth.set(*args);
					};
				};
			};

			// Graceful Vulkan & Poller Shutdown (Zero Windows UDP Reset Spam)
			~ergoScintCleanup = {
				var runningSrv = ~ergoScinServer;
				var oldScinth  = ~ergoActiveScinth;

				~ergoScintStep        = nil;
				~ergoSetScintRegime   = nil;
				~ergoSetScintTopology = nil;
				~ergoActiveScinth     = nil;
				~ergoScinServer       = nil;

				if(runningSrv.notNil) {
					var wasRunning = try { runningSrv.serverRunning } { false };
					CmdPeriod.remove(runningSrv);

					Routine({
						if(wasRunning) {
							if(oldScinth.notNil) { try { oldScinth.free } {} };
							try { runningSrv.quit } {};
							0.15.wait;
						};
						runningSrv.instVarSize.do { |i|
							var iv = runningSrv.instVarAt(i);
							if(iv.notNil and: { iv.class.name == \ScinServerStatusPoller }) {
								if(iv.respondsTo(\stop)) { try { iv.stop } {} };
								iv.instVarSize.do { |j|
									var sub = iv.instVarAt(j);
									if(sub.isKindOf(PauseStream) or: { sub.isKindOf(Routine) }) {
										try { sub.stop } {};
									};
								};
							};
						};
					}).play(SystemClock);
				};

				if(~ergoSyncVulkanBtn.notNil) { { ~ergoSyncVulkanBtn.value }.defer };
				if(~ergoLog.notNil) {
					~ergoLog.value("Vulkan ScinServer Offline", "#94a3b8", "Gracefully halted UBO stream and closed Vulkan server.");
				};
			};

			if(~ergoSyncVulkanBtn.notNil) { { ~ergoSyncVulkanBtn.value }.defer };

			if(~ergoLog.notNil) {
				~ergoLog.value(
					"Vulkan GLSL-UBO Engine Online (" ++ scinOpts.width ++ "x" ++ scinOpts.height ++ ")",
					"#14b8a6",
					"Single #version 450 shader live: variable N = 2..16, smooth C1 topology glides & horizon birth/evaporation."
				);
			} {
				("[ERGO-VK] Native GLSL-UBO Vulkan engine online at " ++ scinOpts.width ++ "x" ++ scinOpts.height ++ ".").postln;
			};
		});
	};
};
)