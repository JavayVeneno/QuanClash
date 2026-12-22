#version 460 core
#include <flutter/runtime_effect.glsl>

// Apple macOS 26 Tahoe Liquid Glass real-time backdrop refraction & chromatic
// dispersion filter for Impeller (`ui.ImageFilter.shader` + `BackdropFilter`).
//
// Required ImageFilter.shader uniform contract:
// - Uniform 0..1 (`vec2 uSize`): populated by Impeller with backdrop texture size
// - Sampler 0 (`sampler2D uTexture`): populated by Impeller with live backdrop
// - Uniforms 2..6: custom optical parameters supplied by Dart

uniform vec2 uSize;
uniform float uRadiusPx;  // Corner radius in physical pixels (radius * dpr)
uniform float uDpr;       // Device pixel ratio
uniform float uIsDark;    // 1.0 = dark obsidian, 0.0 = light porcelain
uniform float uActive;    // 1.0 = focused key window, 0.0 = degraded unfocused
uniform float uStrength;  // Optical refraction multiplier (0.0..1.5)

uniform sampler2D uTexture;

out vec4 fragColor;

float sdRoundedBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + vec2(r);
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec2 flipYIfGLES(vec2 uv) {
#ifdef IMPELLER_TARGET_OPENGLES
  return vec2(uv.x, 1.0 - uv.y);
#else
  return uv;
#endif
}

void main() {
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = fragCoord / safeSize;

  float dpr = max(uDpr, 1.0);
  vec2 halfSize = safeSize * 0.5;
  vec2 p = fragCoord - halfSize;
  float minSide = min(safeSize.x, safeSize.y);
  float r = clamp(uRadiusPx, 2.0 * dpr, minSide * 0.5);

  float d = sdRoundedBox(p, halfSize, r);
  float inset = max(0.0, -d);

  // Curved outer lens bezel width: refracts strongly along glass rim, stays clear in center.
  float bevelWidth = clamp(minSide * 0.16, 10.0 * dpr, 26.0 * dpr);
  float edgeT = clamp(1.0 - inset / max(bevelWidth, 1.0), 0.0, 1.0);
  // Smooth convex glass lens curvature profile (steepest near edge, flat in center).
  float curve = edgeT * edgeT * (3.0 - 2.0 * edgeT);

  // Outward normal of the rounded-box SDF (pointing toward outer edge).
  float eps = max(1.0, dpr);
  vec2 grad = vec2(
    sdRoundedBox(p + vec2(eps, 0.0), halfSize, r) - sdRoundedBox(p - vec2(eps, 0.0), halfSize, r),
    sdRoundedBox(p + vec2(0.0, eps), halfSize, r) - sdRoundedBox(p - vec2(0.0, eps), halfSize, r)
  );
  vec2 outwardNormal = normalize(grad + vec2(1e-4));

  // Snell's-law inward UV shift along the curved bevel creates realistic optical lensing.
  float activeScale = mix(0.25, 1.0, uActive) * clamp(uStrength, 0.0, 1.5);
  float maxShiftPx = clamp(minSide * 0.055, 3.5 * dpr, 11.0 * dpr) * activeScale;
  vec2 refractUvShift = (-outwardNormal) * (curve * maxShiftPx) / safeSize;

  // Prismatic RGB chromatic dispersion at the curved glass bevel.
  float dispScale = 0.22 * edgeT * activeScale;
  vec2 uvR = clamp(uv + refractUvShift * (1.0 + dispScale), vec2(0.002), vec2(0.998));
  vec2 uvG = clamp(uv + refractUvShift, vec2(0.002), vec2(0.998));
  vec2 uvB = clamp(uv + refractUvShift * (1.0 - dispScale), vec2(0.002), vec2(0.998));

  vec4 sampleG = texture(uTexture, flipYIfGLES(uvG));
  float chR = texture(uTexture, flipYIfGLES(uvR)).r;
  float chB = texture(uTexture, flipYIfGLES(uvB)).b;
  vec3 refracted = vec3(chR, sampleG.g, chB);

  // Apple Liquid Glass vibrancy saturation & crisp contrast lift.
  float luma = dot(refracted, vec3(0.2126, 0.7152, 0.0722));
  float satBoost = mix(1.06, uIsDark > 0.5 ? 1.48 : 1.40, uActive);
  vec3 vibrant = clamp(mix(vec3(luma), refracted, satBoost), 0.0, 1.0);

  // Subtle internal caustic lift right along the refracting bezel.
  float caustic = curve * (uIsDark > 0.5 ? 0.055 : 0.065) * activeScale;
  vibrant = clamp(vibrant + vec3(caustic), 0.0, 1.0);

  fragColor = vec4(vibrant, sampleG.a);
}
