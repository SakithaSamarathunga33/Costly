#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// The Home moon: a flat map of the whole surface wrapped on a sphere, turned
// by uTurn, lit from the left so that uLit of the disc is bright. A painted
// look, as in the design: brightest at the lit rim, falling to violet at a
// craggy shadow line.
uniform vec2 uOrigin;  // top left of the moon's square
uniform float uSize;   // side of that square
uniform float uTurn;   // rotation, in turns
uniform float uLit;    // 0 new moon .. 1 full moon
uniform vec3 uHigh;    // lit surface: highlights
uniform vec3 uLow;     // lit surface: seas and the dusk by the shadow
uniform vec4 uNight;   // the unlit side, and how solid it is
uniform sampler2D uMap;

out vec4 fragColor;

const float PI = 3.14159265;

float surface(vec2 uv) { return texture(uMap, vec2(fract(uv.x), uv.y)).r; }

void main() {
  vec2 p = (FlutterFragCoord().xy - uOrigin) / uSize * 2.0 - 1.0;
  float r = length(p);
  if (r > 1.0) { fragColor = vec4(0.0); return; }

  float z = sqrt(max(0.0, 1.0 - r * r));
  // The map's near side is centred at 0.42.
  vec2 uv = vec2(0.42 + uTurn + atan(p.x, max(z, 1e-4)) / (2.0 * PI),
                 0.5 + asin(clamp(p.y, -1.0, 1.0)) / PI);
  float s = surface(uv);
  // Slope of the surface away from the light: crater walls.
  float slope = surface(uv + vec2(0.0035, 0.0)) - surface(uv - vec2(0.0035, 0.0));

  // Terminator: an ellipse, so the lit share of the disc is uLit. Relief
  // roughens it, less as a sliver gets thin.
  float thin = min(uLit, 1.0 - uLit);
  float w = sqrt(max(0.0, 1.0 - p.y * p.y));
  float soft = clamp(thin * 0.4, 0.012, 0.035);
  float k = 2.0 * uLit - 1.0;
  float d = k * (1.0 + soft) * w - p.x;
  float rough = min(thin * 2.0, 1.0) * smoothstep(0.0, 0.25, z);
  float lit = smoothstep(-soft, soft, d + (s - 0.7) * 0.09 * rough
                                       - slope * 0.22 * rough);

  // 1 at the lit rim, 0 at the shadow line.
  float sun = clamp(d / max((k + 1.0) * w, 1e-3), 0.0, 1.0);
  float near = 1.0 - smoothstep(0.0, 0.30, d);
  float rim = pow(1.0 - z, 3.0) * smoothstep(0.1, 0.8, sun);
  float tone = (s - 0.70) * 1.15 + 0.50 + 0.20 * sun * sun
             - 0.20 * near * min(thin * 3.0, 1.0)
             - slope * (0.25 + 1.7 * near) + 0.75 * rim;
  vec3 day = mix(uLow, uHigh, clamp(tone, 0.0, 1.0));

  vec3 night = uNight.rgb * (0.72 + 0.42 * s) + uNight.rgb * 0.35 * pow(1.0 - z, 3.0);
  float a = mix(uNight.a, 1.0, lit) * (1.0 - smoothstep(1.0 - 3.0 / uSize, 1.0, r));
  fragColor = vec4(clamp(mix(night, day, lit), 0.0, 1.0) * a, a);
}
