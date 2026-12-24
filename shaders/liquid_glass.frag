#version 460 core
#include <flutter/runtime_effect.glsl>

// Apple macOS 26 Tahoe Pure Liquid Glass optical surface overlay shader (Impeller/Metal).
// Renders crisp top-left specular bevel highlight, chromatic ice-cyan / violet-indigo
// edge dispersion, luminous internal lensing depth, and cursor-tracking radial sheen.

uniform vec2 uSize;        // Widget logical pixel size (w, h)
uniform float uRadius;     // Corner radius (pt)
uniform vec2 uPointer;     // Local cursor position (x, y); (-1, -1) when inactive
uniform float uIsDark;     // 1.0 = dark obsidian, 0.0 = light porcelain
uniform float uActive;     // 1.0 = focused key window, 0.0 = degraded unfocused
uniform float uHover;      // 0.0..1.0 hover intensity

out vec4 fragColor;

float sdRoundedBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + vec2(r);
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 halfSize = uSize * 0.5;
  vec2 p = fragCoord - halfSize;
  float r = min(uRadius, min(halfSize.x, halfSize.y));

  float d = sdRoundedBox(p, halfSize, r);
  if (d > 0.5) {
    fragColor = vec4(0.0);
    return;
  }

  // Distance inward from outer glass edge (0 at border, positive inside)
  float inset = max(0.0, -d);
  vec2 uv = fragCoord / max(uSize, vec2(1.0));

  // Outward surface normal for directional optical specular & chromatic dispersion
  float eps = 1.0;
  vec2 grad = vec2(
    sdRoundedBox(p + vec2(eps, 0.0), halfSize, r) - sdRoundedBox(p - vec2(eps, 0.0), halfSize, r),
    sdRoundedBox(p + vec2(0.0, eps), halfSize, r) - sdRoundedBox(p - vec2(0.0, eps), halfSize, r)
  );
  vec2 n = normalize(grad + vec2(1e-4));

  // Directional top-left key light (Apple Tahoe crisp specular bevel)
  vec2 lightDir = normalize(vec2(-0.38, -0.92));
  float topLight = clamp(dot(n, lightDir), 0.0, 1.0);

  // Left-side cool cyan dispersion catchlight
  vec2 cyanDir = normalize(vec2(-0.94, -0.34));
  float cyanLight = clamp(dot(n, cyanDir), 0.0, 1.0);

  // Bottom-right violet-indigo prismatic bounce
  vec2 bounceDir = normalize(vec2(0.32, 0.95));
  float bottomBounce = clamp(dot(n, bounceDir), 0.0, 1.0);

  // 1. Crisp 1.25px outer specular bevel rim
  float sharpRim = smoothstep(2.0, 0.30, inset);
  // 2. Soft 8px inner optical lens thickness band
  float lensBand = smoothstep(8.5, 0.0, inset) * (1.0 - sharpRim * 0.35);

  float rimStrength = mix(0.18, uIsDark > 0.5 ? 0.36 : 0.52, uActive);
  float specTop = sharpRim * (0.18 + 0.82 * pow(topLight, 1.35)) * rimStrength;
  float specLens = lensBand * (0.03 + 0.10 * topLight) * mix(0.25, 1.0, uActive);
  float cyanGlow = (sharpRim * 0.72 + lensBand * 0.28) * pow(cyanLight, 1.6)
      * (uIsDark > 0.5 ? 0.11 : 0.12) * uActive;
  float bounceGlow = (sharpRim * 0.78 + lensBand * 0.22) * pow(bottomBounce, 1.7)
      * (uIsDark > 0.5 ? 0.13 : 0.10) * uActive;

  // Restrained Liquid Glass edge tints
  vec3 topColor = uIsDark > 0.5
      ? mix(vec3(0.86, 0.92, 1.0), vec3(1.0, 1.0, 1.0), topLight)
      : vec3(1.0, 1.0, 1.0);
  vec3 cyanColor = uIsDark > 0.5
      ? vec3(0.49, 0.83, 0.99)
      : vec3(0.72, 0.91, 1.0);
  vec3 bounceColor = uIsDark > 0.5
      ? vec3(0.62, 0.54, 0.98)
      : vec3(0.64, 0.55, 0.98);

  // 3. Cursor-tracking radial specular sheen
  float pointerGlow = 0.0;
  if (uPointer.x >= 0.0 && uPointer.y >= 0.0 && uActive > 0.5) {
    float dist = length(fragCoord - uPointer);
    float sheenRadius = clamp(min(uSize.x, uSize.y) * 1.15, 76.0, 190.0);
    pointerGlow = pow(clamp(1.0 - dist / sheenRadius, 0.0, 1.0), 2.2)
        * (uIsDark > 0.5 ? 0.14 : 0.30) * uHover;
  }

  // Subtle top-to-bottom internal glass depth sheen
  float topSheen = pow(clamp(1.0 - uv.y, 0.0, 1.0), 2.4)
      * (uIsDark > 0.5 ? 0.032 : 0.09) * uActive;

  float sumW = specTop + specLens + cyanGlow + bounceGlow + pointerGlow + topSheen;
  float alpha = clamp(sumW, 0.0, 0.68);
  float scale = sumW > 1e-4 ? (alpha / sumW) : 0.0;
  vec3 premulColor = (topColor * (specTop + specLens + pointerGlow + topSheen)
                    + cyanColor * cyanGlow
                    + bounceColor * bounceGlow) * scale;

  // Anti-aliased outer clip
  float edgeMask = smoothstep(0.5, -0.5, d);
  fragColor = vec4(premulColor, alpha) * edgeMask;
}
