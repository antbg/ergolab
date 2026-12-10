// =========================================================================
// 07_ergo_VulkanScint.scd
// ERGOSPHERIC WAVEFIELD LAB — VARIABLE-N NATIVE GLSL VULKAN ENGINE (UBO)
//
// Powered by the upgraded Scintillator fork (`ScinthDef.fromGLSL` + mapped
// `std140` Uniform Buffers, zero per-frame command-buffer rebuilds):
//   - Compiles ONE `#version 450` fragment shader (`\ergoWavefieldGLSL`)
//     covering all 4 Regimes (Lattice, Cymatic, Wormhole Static, Wormhole
//     Retarded) and variable N = 2..16 autopoiets in pure field algebra.
//   - Renders every stationary & global wavefield coordinate without decals
//     or discrete traveling soliton overlays:
//       * Isotropic circular Kerr shadows scaled dynamically by `M_irr` & `w_i`
//       * Equatorial (`EQ-CUT`, planar or Hub ring) & Meridional (`MER-CUT`,
//         +pi/2 phase step) Schlieren refractive seams (`u_seamCut`, `u_seamMer`)
//       * 4-Octave Phrygian spectral wavenumber & blackbody tilt (`nrat_i`)
//         plus 900 Hz bronze/seal acoustic shimmer (`midSmooth` -> `u_midShim`)
//       * Sakaguchi-Berry / Hatano-Nelson / Bloch azimuthal magnetic curl
//       * Fresnel gold & Andreev violet standing-wave boundary photon rings
//         plus orbiting micro-Kerr satellite moonlets (`FIS-SAT` #108)
//       * Coupled Radar + Vulkan optical lens zoom (`radarUserZoom`) and
//         flicker-free in-place GLSL hot-reload on an already-open ScinServer!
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
		var maxSlots    = 16;
		var existingSrv = ~ergoScinServer;
		var reuseServer = existingSrv.notNil and: { try { existingSrv.serverRunning } { false } };
		var scinOpts, defaultParams, glslSource, installOnServer;
		var wrapTwoPi, wrapPi;
		var nxKeys, nyKeys, npKeys, nsKeys;
		var neKeys, nvKeys, npolKeys, nratKeys;
		var nmassKeys, nvalKeys, nsatKeys, nchiKeys;

		wrapTwoPi = { |a|
			var r = a % 2pi;
			if(r < 0.0) { r + 2pi } { r };
		};

		wrapPi = { |a|
			var r = (a + pi) % 2pi;
			if(r < 0.0) { r = r + 2pi };
			r - pi;
		};

		// Pre-intern parameter symbols matching 16-byte-aligned `std140` `u_paramVec4` slots:
		//   vec4[0]      : regime,   nSlots,    camScale, pyScale
		//   vec4[1]      : wk,       wg,        braid,    bPhi
		//   vec4[2]      : palR,     palB,      normGain, seamCut  (+eq planar / -eq hub ring)
		//   vec4[3]      : seamMer,  gaugeCurl, midShim,  hueShift (0..1 chromatic shade turns)
		//   vec4[4..19]  : (nx_i,    ny_i,      np_i,     ns_i)    for i = 0..15
		//   vec4[20..35] : (ne_i,    nv_i,      npol_i,   nrat_i)  for i = 0..15
		//   vec4[36..51] : (nmass_i, nval_i,    nsat_i,   nchi_i)  for i = 0..15
		nxKeys    = Array.fill(maxSlots, { |i| ("nx"    ++ i).asSymbol });
		nyKeys    = Array.fill(maxSlots, { |i| ("ny"    ++ i).asSymbol });
		npKeys    = Array.fill(maxSlots, { |i| ("np"    ++ i).asSymbol });
		nsKeys    = Array.fill(maxSlots, { |i| ("ns"    ++ i).asSymbol });

		neKeys    = Array.fill(maxSlots, { |i| ("ne"    ++ i).asSymbol });
		nvKeys    = Array.fill(maxSlots, { |i| ("nv"    ++ i).asSymbol });
		npolKeys  = Array.fill(maxSlots, { |i| ("npol"  ++ i).asSymbol });
		nratKeys  = Array.fill(maxSlots, { |i| ("nrat"  ++ i).asSymbol });

		nmassKeys = Array.fill(maxSlots, { |i| ("nmass" ++ i).asSymbol });
		nvalKeys  = Array.fill(maxSlots, { |i| ("nval"  ++ i).asSymbol });
		nsatKeys  = Array.fill(maxSlots, { |i| ("nsat"  ++ i).asSymbol });
		nchiKeys  = Array.fill(maxSlots, { |i| ("nchi"  ++ i).asSymbol });

		defaultParams = [
			\regime,  0.0,   \nSlots,    8.0,   \camScale, 0.84,  \pyScale, 1.12,
			\wk,      5.067, \wg,        0.18,  \braid,    0.0,   \bPhi,    0.0,
			\palR,    0.16,  \palB,      1.10,  \normGain, 1.0,   \seamCut,  0.0,
			\seamMer, 0.0,   \gaugeCurl, 0.0,   \midShim,  0.0,   \hueShift, 0.0
		];
		maxSlots.do { |i|
			var col = i % 4;
			var gx  = [-0.93, -0.31, 0.31, 0.93][col];
			var gy  = if(i < 4) { -0.440 } { 0.440 };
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
		maxSlots.do { |i|
			defaultParams = defaultParams ++ [
				nmassKeys[i], 0.000028, nvalKeys[i], 0.0, nsatKeys[i], -10.0, nchiKeys[i], 1.0
			];
		};

		// -----------------------------------------------------------------
		// 1. NATIVE #version 450 VARIABLE-N CONTINUOUS WAVEFIELD SHADER
		//    NOTE ON SCLANG LEXER (`PyrLexer.cpp` MAXYYLEN = 8192):
		//    SuperCollider's C++ lexer silently truncates any single `"..."`
		//    string literal token > 8191 chars! Splitting `glslSource` across
		//    4 concatenated `"..." ++ "..."` stage blocks keeps every lexer
		//    token < 2.9 KB, and `glslCompact` keeps total GLSL ~5.3 KB.
		// -----------------------------------------------------------------
		glslSource =
"
void main() {
    int reg    = int(u_regime + 0.5);
    int nSlots = clamp(int(u_nSlots + 0.5), 1, 16);

    float rawX  = v_normPos.x * u_camScale;
    float rawY  = -v_normPos.y * u_camScale;
    float rCent = sqrt(rawX * rawX + rawY * rawY + 0.04);
    float cAng  = (u_gaugeCurl * 0.16) / (1.0 + rCent * 0.85);
    float cCos  = cos(cAng);
    float cSin  = sin(cAng);
    float curX  = rawX * cCos - rawY * cSin;
    float curY  = rawX * cSin + rawY * cCos;
    float px    = curX + sin(curY * u_wk + u_bPhi) * u_braid;
    float py    = curY + cos(curX * u_wk - u_bPhi) * u_braid;

    float eqAmt     = abs(u_seamCut);
    float eqTrench  = 1.0;
    float eqCaustic = 0.0;
    if (eqAmt > 0.002) {
        float sDist = py;
        if (u_seamCut < 0.0) { sDist = sqrt(px * px + py * py) - 0.31; }
        float sArg  = sDist * 14.0;
        float sSig  = sArg / sqrt(1.0 + sArg * sArg);
        px          = px + (eqAmt * 0.075) * sSig;
        float s2    = sDist * sDist;
        eqTrench    = 1.0 - eqAmt * 0.50 * exp(-s2 * 95.0);
        eqCaustic   = eqAmt * exp(-s2 * 360.0);
    }

    float merPhase   = 0.0;
    float merTrench  = 1.0;
    float merCaustic = 0.0;
    if (u_seamMer > 0.002) {
        float mArg = px * 15.0;
        float mSig = mArg / sqrt(1.0 + mArg * mArg);
        py         = py - (u_seamMer * 0.055) * mSig;
        merPhase   = (u_seamMer * 0.785398) * mSig;
        float m2   = px * px;
        merTrench  = 1.0 - u_seamMer * 0.48 * exp(-m2 * 115.0);
        merCaustic = u_seamMer * exp(-m2 * 420.0);
    }
    float seamTrench = eqTrench * merTrench;
    float kBase      = u_wk * 4.8 * (1.0 + 0.06 * u_midShim);
    float totSh      = 1.0;
    float lumCool    = 0.0;
    float lumWarm    = 0.0;
    float hotAcc     = 0.0;
    float sumField   = 0.0;
    float difField   = 0.0;
    vec3  valveGlow  = vec3(0.0);
" ++
"
    for (int i = 0; i < nSlots; ++i) {
        vec4  kin    = u_paramVec4[4 + i];
        vec4  dyn    = u_paramVec4[20 + i];
        vec4  hor    = u_paramVec4[36 + i];
        float eps    = hor.x;
        float ratClp = clamp(dyn.w, 0.25, 16.0);
        float kRat   = clamp(sqrt(sqrt(ratClp)), 0.70, 1.88);
        float dxi    = px - kin.x;
        float dyi    = py - kin.y;
        float rSq    = dxi * dxi + dyi * dyi;
        float invPot = 1.0 / (rSq * rSq + eps);
        totSh        = totSh * (1.0 - dyn.y * (eps * invPot));

        if (abs(hor.y) > 0.01) {
            float qRot  = dxi * cos(kin.z) + dyi * sin(kin.z);
            float azim  = 0.54 + 0.46 * ((2.0 * qRot * qRot) / (rSq + 0.0001));
            float dRing = rSq - sqrt(eps) * 3.1;
            float caust = (abs(hor.y) * dyn.y * 0.00014 * azim) / (dRing * dRing + 0.00016);
            vec3  vCol  = vec3(1.25, 0.36, 1.55);
            if (hor.y > 0.0) { vCol = vec3(1.65, 1.05, 0.22); }
            valveGlow   = valveGlow + caust * vCol;
        }

        float satTerm = 0.0;
        if (hor.z > -5.0) {
            float rOrb   = 2.45 * sqrt(sqrt(eps));
            float sdx    = dxi - rOrb * cos(hor.z);
            float sdy    = dyi - rOrb * sin(hor.z);
            float srSq   = sdx * sdx + sdy * sdy;
            float epsSat = 0.0000016;
            float invSat = 1.0 / (srSq * srSq + epsSat);
            totSh        = totSh * (1.0 - dyn.y * (epsSat * invSat));
            if (reg == 0) {
                float sAng   = srSq * (kin.w * 2.2) + hor.z * 2.0;
                float sRot   = sdx * cos(sAng) + sdy * sin(sAng);
                float satLum = ((sRot * sRot + 0.00035) * invSat) * (0.28 * dyn.x);
                valveGlow    = valveGlow + (satLum * 0.016 * u_normGain) * vec3(0.45, 1.35, 1.45);
            } else if (reg == 1) {
                satTerm = (cos(srSq * u_wk * 7.5 - hor.z * 3.0) * 0.32 * dyn.x) / (srSq + 0.022);
            } else {
                float sMet = srSq;
                if (reg == 3) { sMet = sqrt(srSq + 0.0002); }
                float sAng = sMet * (kin.w * 2.2) + hor.z * 2.0;
                satTerm    = ((sdx * cos(sAng) + sdy * sin(sAng)) * (0.34 * dyn.x)) / (srSq + 0.021);
            }
        }
" ++
"
        if (reg == 0) {
            float octTint = clamp(log2(ratClp) * 0.14, -0.28, 0.42);
            float ang     = rSq * (kin.w * (0.86 + 0.14 * kRat)) + kin.z + merPhase;
            float uRot    = dxi * cos(ang) + dyi * sin(ang);
            float mBoost  = sqrt(eps / 0.000028);
            float lum     = ((uRot * uRot + 0.0014) * invPot) * dyn.x * (0.35 + 0.65 * mBoost);
            float chiWarm = 0.5 * (1.0 - clamp(hor.w, -1.0, 1.0));
            float chill   = 1.0 - clamp(abs(hor.w), 0.35, 1.0);
            lumCool       = lumCool + lum * (1.0 - 0.52 * chiWarm + 0.45 * chill) * (1.0 + 0.35 * max(octTint, 0.0));
            lumWarm       = lumWarm + lum * (0.62 * chiWarm + 0.24 * max(-octTint, 0.0));
            hotAcc        = hotAcc  + lum * dyn.x * (1.0 + 0.20 * u_midShim);
        } else if (reg == 1) {
            float waveArg = (rSq * (kBase * kRat) - (rSq * 0.20) * kin.w) - kin.z + merPhase;
            float psi     = (cos(waveArg) * dyn.x) / (rSq + 0.044) + satTerm;
            sumField      = sumField + psi;
            difField      = difField + psi * dyn.z;
            hotAcc        = hotAcc   + (invPot * (eps / 0.000028)) * dyn.x * dyn.x;
        } else if (reg == 2) {
            float ang = (rSq * 1.35 * (0.85 + 0.15 * min(kRat, 1.75))) * kin.w + kin.z + merPhase;
            float dip = ((dxi * cos(ang) + dyi * sin(ang)) * dyn.x) / (rSq + 0.036) + satTerm;
            sumField  = sumField + dip;
            difField  = difField + dip * dyn.z;
            hotAcc    = hotAcc   + (invPot * (eps / 0.000028)) * dyn.x * dyn.x * (1.0 + 0.18 * u_midShim);
        } else {
            float rSqSafe = rSq + 0.0004;
            float ang     = sqrt(rSqSafe) * (kin.w * (0.85 + 0.15 * min(kRat, 1.65))) + kin.z + merPhase;
            float dip     = ((dxi * cos(ang) + dyi * sin(ang)) * dyn.x) / (rSqSafe + 0.042) + satTerm;
            sumField      = sumField + dip;
            difField      = difField + dip * dyn.z;
            hotAcc        = hotAcc   + (invPot * (eps / 0.000028)) * dyn.x * dyn.x * (1.0 + 0.18 * u_midShim);
        }
    }
" ++
"
    vec3 cLin = vec3(0.0);
    if (reg == 0) {
        float wxy  = cos(px * u_wk) * cos((py * u_pyScale) * u_wk);
        float web  = (wxy * wxy) * u_wg * seamTrench;
        float cool = lumCool * 0.013 * u_normGain * seamTrench + web;
        float warm = lumWarm * 0.015 * u_normGain * seamTrench;
        float hot  = hotAcc  * 0.019 * u_normGain;
        cLin = vec3(
            cool * u_palR + warm * 1.42 + hot * 1.55,
            cool * 0.86   + warm * 0.50 + hot * 0.64,
            cool * u_palB + warm * 0.80 + hot * 0.20
        );
    } else if (reg == 1) {
        float pScale    = 0.14 * sqrt(u_normGain) * seamTrench;
        float psiTot    = sumField * pScale;
        float psiDelta  = difField * pScale;
        float cymatic   = (psiTot * psiTot) * (0.48 + u_wg);
        float crossMode = (psiDelta * psiDelta) * (0.27 + 0.14 * u_midShim);
        float hr        = hotAcc * 0.000038 * u_normGain;
        cLin = vec3(
            (cymatic * 1.6) * u_palR + crossMode * 0.38 + hr * 1.55,
            cymatic * 0.86           + crossMode * 0.60 + hr * 0.66,
            cymatic * u_palB         + crossMode * 1.26 + hr * 0.18
        );
    } else if (reg == 2) {
        float fScale     = 0.58 * sqrt(u_normGain) * seamTrench;
        float sF         = sumField * fScale;
        float dF         = difField * fScale;
        float bridgeFlux = (sF * sF) * (0.46 + u_wg);
        float shearFlux  = (dF * dF) * (0.54 + 0.80 * u_wg);
        float hc         = hotAcc * 0.000040 * u_normGain;
        cLin = vec3(
            bridgeFlux * 0.24            + (shearFlux * 3.8) * u_palR + hc * 1.55,
            bridgeFlux * 0.80            + shearFlux * 0.28           + hc * 0.58,
            (bridgeFlux * 1.28) * u_palB + shearFlux * 1.22           + hc * 0.24
        );
    } else {
        float rScale     = sqrt(u_normGain) * seamTrench;
        float sF         = sumField * rScale;
        float dF         = difField * rScale;
        float bridgeFlux = (sF * sF) * (0.144 + 0.314 * u_wg);
        float shearFlux  = (dF * dF) * (0.169 + 0.251 * u_wg);
        float hc         = hotAcc * 0.000038 * u_normGain;
        cLin = vec3(
            bridgeFlux * 0.24            + (shearFlux * 3.8) * u_palR + hc * 1.55,
            bridgeFlux * 0.80            + shearFlux * 0.28           + hc * 0.58,
            (bridgeFlux * 1.28) * u_palB + shearFlux * 1.22           + hc * 0.24
        );
    }

    cLin = cLin + valveGlow;
    cLin = cLin + (eqCaustic  * 0.42) * vec3(1.55, 0.62, 0.12);
    cLin = cLin + (merCaustic * 0.36) * vec3(0.14, 0.82, 1.45);
    cLin = max(vec3(0.0), totSh * cLin);
    if (u_hueShift > 0.0001 && u_hueShift < 0.9999) {
        vec4 hK = vec4(0.0, -0.33333333, 0.66666667, -1.0);
        vec4 hp = mix(vec4(cLin.bg, hK.wz), vec4(cLin.gb, hK.xy), step(cLin.b, cLin.g));
        vec4 hq = mix(vec4(hp.xyw, cLin.r), vec4(cLin.r, hp.yzx), step(hp.x, cLin.r));
        float hMin = min(hq.w, hq.y);
        float hD = hq.x - hMin;
        float hVal = abs(hq.z + (hq.w - hq.y) / (6.0 * hD + 0.0000001));
        vec3 hOut = abs(fract(vec3(hVal + u_hueShift) + vec3(1.0, 0.66666667, 0.33333333)) * 6.0 - 3.0);
        cLin = vec3(hMin) + hD * clamp(hOut - 1.0, 0.0, 1.0);
    }

    fragColor = vec4(cLin / (vec3(1.0) + cLin), 1.0);
}
";

		// -----------------------------------------------------------------
		// 2. SMOOTHED 60 FPS BRIDGE STATE & DYING-HORIZON EVAPORATION POOL
		// -----------------------------------------------------------------
		~ergoGpuBridge = (
			subSmooth:   if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\subSmooth]   ? 0.0 }   { 0.0 },
			midSmooth:   if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\midSmooth]   ? 0.0 }   { 0.0 },
			cavSmooth:   if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\cavSmooth]   ? 0.0 }   { 0.0 },
			fluxSmooth:  if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\fluxSmooth]  ? 0.0 }   { 0.0 },
			braidSmooth: if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\braidSmooth] ? 0.0 }   { 0.0 },
			bPhi:        if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\bPhi]        ? 0.0 }   { 0.0 },
			wkSmooth:    if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\wkSmooth]    ? 5.067 } { 5.067 },
			palSmooth:   if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\palSmooth]   ? 0.0 }   { 0.0 },
			zoomSmooth:  if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\zoomSmooth]  ? 1.0 }   { 1.0 },
			isoSmooth:   if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\isoSmooth]   ? 0.0 }   { 0.0 },
			eqSmooth:    if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\eqSmooth]    ? 0.0 }   { 0.0 },
			merSmooth:   if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\merSmooth]   ? 0.0 }   { 0.0 },
			curlSmooth:  if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\curlSmooth]  ? 0.0 }   { 0.0 },
			huePhi:      if(~ergoGpuBridge.notNil) { ~ergoGpuBridge[\huePhi]      ? 0.0 }   { 0.0 },
			prevNodes:   List.new,
			dyingNodes:  List.new
		);

		// -----------------------------------------------------------------
		// 3. COMPILE / HOT-SWAP GLSL SHADER & BIND 60 Hz UBO STREAMER
		// -----------------------------------------------------------------
		installOnServer = { |srv, wasHotReload = false|
			var oldScinth   = ~ergoActiveScinth;
			var glslCompact = glslSource.split($\n).collect({ |ln|
				var cIdx  = ln.find("//");
				var clean = (if(cIdx.notNil) { ln.copyRange(0, cIdx - 1) } { ln }).stripWhiteSpace;
				while { clean.find("  ").notNil } { clean = clean.replace("  ", " ") };
				[[" = ", "="], [" + ", "+"], [" - ", "-"], [" * ", "*"], [" / ", "/"], [", ", ","]].do { |pair|
					clean = clean.replace(pair[0], pair[1]);
				};
				clean;
			}).reject({ |ln| ln.isEmpty }).join("\n");
			~ergoScintStep = nil;

			defClass.fromGLSL(\ergoWavefieldGLSL, defaultParams, glslCompact).add(srv);
			srv.sync;

			while { srv.notNil and: { srv.serverRunning } and: { srv.defaultGroup.isNil } } {
				if(srv.respondsTo(\initTree)) { srv.initTree };
				if(srv.defaultGroup.isNil and: { srv.respondsTo(\prInitTree) }) { srv.prInitTree };
				0.02.wait;
			};

			if(oldScinth.notNil) {
				try { oldScinth.free } {};
			};

			~ergoActiveScinth = \Scinth.asClass.new(\ergoWavefieldGLSL, [
				\regime, (~ergoState.notNil).if({ (~ergoState[\activeRegime] ? 0).asFloat }, { 0.0 })
			], srv.defaultGroup);

			// Regime & Topology changes are pure zero-rebuild UBO updates!
			~ergoSetScintRegime   = { |rIdx| /* Tracked continuously at 60 Hz via u_regime */ };
			~ergoSetScintTopology = { |tIdx| /* Tracked continuously at 60 Hz via live (nx_i, ny_i) */ };

			// 60 Hz SystemClock UBO Streamer (Live Deque, Seams, Spectral Ratios, Mass & Valves)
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
						var activeTopo     = (st[\activeTopology] ? 0).clip(0, 3);
						var topoSpec       = if(~ergoCurrentTopoSpec.notNil) { ~ergoCurrentTopoSpec.value } { nil };
						var parityArr      = if(topoSpec.notNil) { topoSpec[\paritySign] } { nil };
						var isRetarded     = (activeReg == 3);
						var rewiredOn      = lat.rewired;
						var graphMode      = lat[\graphTopo] ? \native;
						var dirSign        = if(lat[\dirReversed] ? false) { -1.0 } { 1.0 };
						var cryoOn         = (lat.adiabaticTimer > 0.0) or: { (lat[\fdnFlushTimer] ? 0.0) > 0.0 };
						var overclockOn    = lat.overclockTimer > 0.0;
						var dilOn          = (lat[\dilationTimer] ? 0.0) > 0.0;
						var newtOn         = (lat[\newtonTimer] ? 0.0) > 0.0;
						var eqOn           = (lat.firewallTimer ? 0.0) > 0.0;
						var merOn          = (lat[\meridionalTimer] ? 0.0) > 0.0;
						var firewallOn     = eqOn or: { merOn };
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
						var userZoom       = (st[\gpuUserZoom] ? 1.0).clip(0.54, 1.85);
						var zoomTgt        = ((st[\radarZoomScale] ? 1.0).clip(0.65, 1.35) * userZoom).clip(0.36, 2.45);
						var tgtHuePhi      = wrapTwoPi.value((st[\shaderHue] ? 0.0) * 2pi);
						var dHuePhi        = wrapPi.value(tgtHuePhi - (br[\huePhi] ? 0.0));
						var isoTgt         = (st[\radarIsoMix] ? 0.0).clip(0.0, 1.0);
						var eqTgt          = if(eqOn) { if((activeTopo == 1) and: { nLive >= 3 }) { -1.0 } { 1.0 } } { 0.0 };
						var merTgt         = if(merOn) { 1.0 } { 0.0 };
						var windM          = (lat[\windingM] ? 0).clip(-4, 4);
						var windCoh        = (lat[\windingCoh] ? 0.0).clip(0.0, 1.0);
						var curlTgt        = (
							(if(berryOn) { 0.72 * dirSign } { 0.0 }) +
							(if(graphMode == \dirCyc) { 0.58 * dirSign } { 0.0 }) +
							(windM * windCoh * 0.34)
						).clip(-1.65, 1.65);
						var fluxTarget     = 0.0;
						var lw             = lat.lastWave;
						var allowOpPulse   = isRetarded.not or: { lw.isGlobal };
						var opPulse        = 0.0;
						var scaleX, scaleY, pyScale, camScale, normGain, wg, palR, palB, midShim, hueTurns;
						var braidTarget, wkTarget, palTarget, slotCount, args;

						// A. Capture popped nodes into `dyingNodes` for smooth 280 ms evaporation
						br.prevNodes.do { |oldNd|
							if(liveNodes.includes(oldNd).not and: { (oldNd[\gpuVis] ? 0.0) > 0.03 }) {
								if(br.dyingNodes.size < 8) {
									br.dyingNodes.add((
										x:           oldNd.x,
										y:           oldNd.y,
										row:         oldNd.row,
										chi:         oldNd.chi ? 1,
										formRatio:   oldNd.formRatio,
										gpuPhi:      oldNd[\gpuPhi]      ? oldNd.phase,
										gpuSpinStat: oldNd[\gpuSpinStat] ? -22.0,
										gpuSpinRet:  oldNd[\gpuSpinRet]  ? -2.2,
										gpuTemp:     oldNd[\gpuTemp]     ? 0.5,
										gpuVis:      oldNd[\gpuVis]      ? 1.0,
										gpuMass:     oldNd[\gpuMass]     ? 0.000028,
										gpuValve:    oldNd[\gpuValve]    ? 0.0,
										gpuPol:      oldNd[\gpuPol]      ? 1.0,
										gpuChi:      oldNd[\gpuChi]      ? 1.0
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

						// B. Smooth isotropic camera framing, optical zoom, seams, curl & audio telemetry
						br.zoomSmooth = (br.zoomSmooth * 0.88) + (zoomTgt * 0.12);
						br.isoSmooth  = (br.isoSmooth  * 0.90) + (isoTgt  * 0.10);
						br.eqSmooth   = (br.eqSmooth   * 0.86) + (eqTgt   * 0.14);
						br.merSmooth  = (br.merSmooth  * 0.86) + (merTgt  * 0.14);
						br.curlSmooth = (br.curlSmooth * 0.92) + (curlTgt * 0.08);
						br[\huePhi]   = if(dHuePhi.abs < 0.0002) {
							tgtHuePhi;
						} {
							wrapTwoPi.value((br[\huePhi] ? 0.0) + (dHuePhi * 0.22));
						};
						hueTurns      = br[\huePhi] / 2pi;

						scaleX   = (1.409 * (1.0 - br.isoSmooth)) + (1.365 * br.isoSmooth);
						scaleY   = (1.294 * (1.0 - br.isoSmooth)) + (1.365 * br.isoSmooth);
						pyScale  = (1.120 * (1.0 - br.isoSmooth)) + (1.000 * br.isoSmooth);
						camScale = 0.84 / br.zoomSmooth.max(0.32);
						normGain = 8.0 / nLive.max(5).asFloat;

						br.subSmooth = if(subRaw > br.subSmooth) {
							(br.subSmooth * 0.35) + (subRaw * 0.65);
						} {
							br.subSmooth * 0.86;
						};
						br.midSmooth = (br.midSmooth * 0.80) + (midRaw * 0.20);
						br.cavSmooth = (br.cavSmooth * 0.86) + (cavRaw * 0.14);
						midShim      = br.midSmooth.clip(0.0, 1.25);

						// C. Update per-node GPU state directly on each live node Event
						nLive.do { |i|
							var nd         = liveNodes[i];
							var md         = nd.mods;
							var isNew      = nd[\gpuVis].isNil;
							var prevPhi    = nd[\gpuPhi]      ? nd.phase;
							var prevStat   = nd[\gpuSpinStat] ? -22.0;
							var prevRet    = nd[\gpuSpinRet]  ? -2.2;
							var prevTemp   = nd[\gpuTemp]     ? 0.55;
							var prevMass   = nd[\gpuMass]     ? 0.000028;
							var prevVal    = nd[\gpuValve]    ? 0.0;
							var prevPol    = nd[\gpuPol]      ? (if((nd.row ? 0) == 0) { 1.0 } { -1.0 });
							var prevChi    = nd[\gpuChi]      ? (nd.chi ? 1).asFloat;
							var prevVis    = if(isNew) { 0.04 } { nd[\gpuVis] };
							var dPhi       = wrapPi.value(nd.phase - prevPhi);
							var wardBoost  = case
								{ (md.amp ? 0.0) > 0.0 }         { 1.62 }
								{ (md[\conjMir] ? 0.0) > 0.0 }   { 1.50 }
								{ (md.shell ? 0.0) > 0.0 }       { 1.40 }
								{ (md[\balShield] ? 0.0) > 0.0 } { 1.25 }
								{ true }                         { 1.00 };
							var ratioTilt  = ((nd.formRatio / nd.baseRatio.max(0.1)) ** 0.30).clip(0.70, 1.48);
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
								(if(((md.impulse ? 0.0) > 0.0) or: { (md.impulseRecv ? 0.0) > 0.0 }) { 0.42 } { 0.0 }) +
								(if((md[\merger] ? 0.0) > 0.0)   { 0.34 } { 0.0 }) +
								(if((md.gate ? 0.0) > 0.0)       { 0.20 } { 0.0 }) +
								(if((md.armorBreak ? 0.0) > 0.0) { 0.22 } { 0.0 }) +
								(if((md[\srcBeacon] ? 0.0) > 0.0){ 0.20 } { 0.0 }) -
								(if((md.iceStorm ? 0.0) > 0.0)   { 0.10 } { 0.0 });
							var tempTgt = ((0.42 + (nd.energy * 0.68) + modHeat + (br.subSmooth * 0.07) + (midShim * 0.05)) * nd.weight * cloakScale * sleepScale).clip(0.08, 1.44);

							// Consolidated Christodoulou Horizon Mass M_irr & Weight -> Kerr Shadow Scale eps_i
							var mSmooth = (nd.irrMassSmooth ? (nd.irrMass ? 0.0)).clip(0.0, 1.0);
							var mBoost  = if((md[\merger] ? 0.0) > 0.0) { 0.26 } { 0.0 };
							var wScale  = (0.42 + (0.58 * (nd.weight ? 1.0))).clip(0.38, 1.0);
							var massTgt = ((0.000013 + (((mSmooth + mBoost).min(1.15)) ** 1.35) * 0.000062) * (wScale * wScale)).clip(0.000008, 0.000092);

							// Signed Standing-Wave Boundary Valve (+Gold Fresnel/Neumann/QGate vs -Violet Andreev/Match)
							var valTgt  = case
								{ (md[\conjMir] ? 0.0) > 0.0 }   { -0.96 }
								{ (md.amp ? 0.0) > 0.0 }         {  0.96 }
								{ (md.shell ? 0.0) > 0.0 }       {  0.86 }
								{ (md.gate ? 0.0) > 0.0 }        {  0.72 }
								{ (md[\balShield] ? 0.0) > 0.0 } { -0.70 }
								{ (md[\faraday] ? 0.0) > 0.0 }   {  0.58 }
								{ (md[\impMatch] ? 0.0) > 0.0 }  { -0.52 }
								{ true }                         {  0.00 };

							// Topology-intrinsic geometric dipole parity coupled with spinor chirality chi_i
							var geomPol = switch(activeTopo,
								0, { if((nd.row ? 0) == 0) { 1.0 } { -1.0 } },
								1, { if((nLive >= 3) and: { i == 0 }) { -1.0 } { if(parityArr.notNil and: { i < parityArr.size }) { parityArr[i].asFloat } { 1.0 } } },
								{ if(parityArr.notNil and: { i < parityArr.size }) { parityArr[i].asFloat } { if((nd.row ? 0) == 0) { 1.0 } { -1.0 } } }
							);
							var polTgt = geomPol * (nd.chi ? 1).asFloat;
							var chiTgt = (nd.chi ? 1).asFloat * (if(isStasis) { 0.35 } { 1.0 });

							nd[\gpuVis]      = prevVis  + ((1.0 - prevVis) * visRise);
							nd[\gpuPhi]      = prevPhi  + (dPhi * phiAlpha);
							nd[\gpuSpinStat] = (prevStat * staticSnapSlew) + (spinTgtStatic * (1.0 - staticSnapSlew));
							nd[\gpuSpinRet]  = (prevRet  * retSlew)        + (spinTgtRet    * (1.0 - retSlew));
							nd[\gpuMass]     = (prevMass * 0.86)           + (massTgt       * 0.14);
							nd[\gpuValve]    = (prevVal  * 0.82)           + (valTgt        * 0.18);
							nd[\gpuPol]      = (prevPol  * 0.84)           + (polTgt        * 0.16);
							nd[\gpuChi]      = (prevChi  * 0.84)           + (chiTgt        * 0.16);
							nd[\gpuSat]      = if((md[\satTimer] ? 0.0) > 0.0) { wrapTwoPi.value(nd[\satPhase] ? 0.0) } { -10.0 };
							nd[\gpuTemp]     = if(tempTgt > prevTemp) {
								(prevTemp * tempRise) + (tempTgt * (1.0 - tempRise));
							} {
								(prevTemp * tempFall) + (tempTgt * (1.0 - tempFall));
							};
						};

						// D. Global braid, wavenumber & blackbody palette modulation (no discrete soliton rendering)
						lat.solitons.do { |sol|
							var bell = (pi * (sol.pos ? 0.0).clip(0.0, 1.0)).sin;
							fluxTarget = fluxTarget + ((bell * bell) * (if(sol.phantom ? false) { 0.06 } { 0.14 }));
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
							(midShim * 0.28) +
							(opPulse * 0.75)
						).clip(2.8, 9.6);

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
						args = Array.new(30 + (slotCount * 24));
						args.addAll([
							\regime,    activeReg.asFloat,
							\nSlots,    slotCount.asFloat,
							\camScale,  camScale,
							\pyScale,   pyScale,
							\wk,        br.wkSmooth,
							\wg,        wg,
							\braid,     br.braidSmooth,
							\bPhi,      br.bPhi,
							\palR,      palR,
							\palB,      palB,
							\normGain,  normGain,
							\seamCut,   br.eqSmooth,
							\seamMer,   br.merSmooth,
							\gaugeCurl, br.curlSmooth,
							\midShim,   midShim,
							\hueShift,  hueTurns
						]);

						slotCount.do { |si|
							var src = if(si < nLive) { liveNodes[si] } { br.dyingNodes[si - nLive] };
							var vis = (src[\gpuVis] ? 1.0).clip(0.0, 1.0);
							var spv = if(isRetarded) { src[\gpuSpinRet] ? -2.2 } { src[\gpuSpinStat] ? -22.0 };
							args.addAll([
								nxKeys[si],    src.x * scaleX,
								nyKeys[si],    src.y * scaleY,
								npKeys[si],    src[\gpuPhi]   ? 0.0,
								nsKeys[si],    spv,
								neKeys[si],    (src[\gpuTemp] ? 0.5) * vis,
								nvKeys[si],    vis,
								npolKeys[si],  src[\gpuPol]   ? 1.0,
								nratKeys[si],  src.formRatio  ? 1.0,
								nmassKeys[si], src[\gpuMass]  ? 0.000028,
								nvalKeys[si],  src[\gpuValve] ? 0.0,
								nsatKeys[si],  src[\gpuSat]   ? -10.0,
								nchiKeys[si],  src[\gpuChi]   ? 1.0
							]);
						};

						~ergoActiveScinth.set(*args);
					};
				};
			};

			// Graceful Vulkan & Poller Shutdown (Zero Windows UDP Reset Spam)
			~ergoScintCleanup = {
				var runningSrv = ~ergoScinServer;
				var curScinth  = ~ergoActiveScinth;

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
							if(curScinth.notNil) { try { curScinth.free } {} };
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
				if(runningSrv.notNil and: { ~ergoLog.notNil }) {
					~ergoLog.value("Vulkan ScinServer Offline", "#94a3b8", "Gracefully halted UBO stream and closed Vulkan server.");
				};
			};

			if(~ergoSyncVulkanBtn.notNil) { { ~ergoSyncVulkanBtn.value }.defer };

			if(~ergoLog.notNil) {
				~ergoLog.value(
					if(wasHotReload) {
						"Vulkan GLSL-UBO Shader Hot-Swapped Live"
					} {
						"Vulkan GLSL-UBO Engine Online (" ++ (srv.options.width) ++ "x" ++ (srv.options.height) ++ ")"
					},
					"#14b8a6",
					"Active: M_irr Kerr horizons, Schlieren seams, spectral nrat_i, Berry curl, valves & satellites."
				);
			} {
				("[ERGO-VK] Native GLSL-UBO Vulkan engine " ++ (if(wasHotReload) { "hot-reloaded" } { "online" }) ++ ".").postln;
			};
		};

		// Hot-swap shader in-place if ScinServer is already running; otherwise boot fresh!
		if(reuseServer) {
			Routine({
				installOnServer.value(existingSrv, true);
			}).play(SystemClock);
		} {
			if(~ergoScintCleanup.notNil) { ~ergoScintCleanup.value };
			scinOpts = optsClass.new;
			scinOpts.width  = ~ergoScintWidth  ? 1920;
			scinOpts.height = ~ergoScintHeight ? 1080;
			if(scinOpts.respondsTo(\logLevel_)) { scinOpts.logLevel = 2 };

			~ergoScinServer = scinClass.new(scinOpts);
			scinClass.default = ~ergoScinServer;
			~ergoScinServer.boot;
			~ergoScinServer.waitForBoot({
				installOnServer.value(~ergoScinServer, false);
			});
		};
	};
};
)
