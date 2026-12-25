//
//  Shaders.swift
//  NaadiUI
//

let shaderSource = """
#include <metal_stdlib>
using namespace metal;

struct Uniforms { float4 frame, a, b, c; };
struct Out { float4 position [[position]]; };

vertex Out cover(uint id [[vertex_id]]) {
    float2 p = float2((id << 1) & 2, id & 2) * 2.0 - 1.0;
    return { float4(p, 0, 1) };
}

static float3 hash3(float3 p) {
    p = fract(p * float3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yxz + 33.33);
    return fract((p.xxy + p.yxx) * p.zyx);
}
static float noise(float3 p) {
    float3 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float v = 0.0;
    for (int k = 0; k < 8; k++) {
        float3 o = float3(k & 1, (k >> 1) & 1, (k >> 2) & 1);
        float3 w = mix(1.0 - f, f, o);
        v += hash3(i + o).x * w.x * w.y * w.z;
    }
    return v;
}
static float fbm(float3 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + 7.1; a *= 0.5; }
    return v;
}
// One layer of craters: a bowl with a raised rim in most cells.
static float craters(float3 p) {
    float3 i = floor(p), f = fract(p);
    float h = 0.0;
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
        float3 o = float3(x, y, z), r = hash3(i + o);
        float size = mix(0.14, 0.46, r.x * r.x);
        float d = length(o + 0.2 + 0.6 * r.yzx - f) / size;
        if (d < 1.5) h += size * (smoothstep(0.35, 0.95, d) - 1.0 + 1.35 * exp(-28.0 * (d - 1.0) * (d - 1.0)) * step(0.6, d)) * step(d, 1.5) * smoothstep(1.5, 1.1, d);
    }
    return h;
}
static float3 place(float lon, float lat) {
    lon *= M_PI_F / 180.0; lat *= M_PI_F / 180.0;
    return float3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon));
}
// The near side's real seas: longitude, latitude, radius in degrees.
static float maria(float3 q) {
    const float3 seas[12] = {
        float3(-16, 33, 19), float3(18, 27, 12), float3(31, 9, 14), float3(59, 17, 8), float3(52, -6, 12), float3(35, -15, 7),
        float3(-17, -20, 13), float3(-39, -24, 7), float3(-56, 20, 19), float3(-47, -4, 15), float3(-2, 57, 9), float3(-26, 8, 12) };
    float3 bend = float3(fbm(q * 3.1), fbm(q * 3.1 + 5.0), fbm(q * 3.1 + 11.0)) - 0.47;
    q = normalize(q + bend * 0.42 + (fbm(q * 11.0) - 0.47) * 0.10);
    float land = 1.0;
    for (int i = 0; i < 12; i++) {
        float a = acos(clamp(dot(q, place(seas[i].x, seas[i].y)), -1.0, 1.0));
        float r = seas[i].z * M_PI_F / 180.0;
        land *= 1.0 - 0.94 * smoothstep(1.45, 0.62, a / r);
    }
    return smoothstep(0.28, 0.80, 1.0 - land);
}
static float height(float3 q, float sea) {
    float rough = mix(1.0, 0.25, sea);
    return rough * (0.022 * craters(q * 4.2) + 0.017 * craters(q * 9.0 + 3.0) + 0.010 * craters(q * 19.0 + 9.0) + 0.026 * fbm(q * 14.0));
}
static float rays(float3 q, float3 c, float reach) {
    float a = acos(clamp(dot(q, c), -1.0, 1.0));
    float3 u = normalize(cross(c, float3(0.13, 1, 0.21))), v = cross(c, u);
    float t = atan2(dot(q, v), dot(q, u));
    float streak = pow(0.5 + 0.5 * noise(float3(cos(t) * 5.0, sin(t) * 5.0, 2.0)), 5.0) * 3.2;
    return exp(-a / reach) * (0.25 + streak) + smoothstep(0.045, 0.02, a) * 0.5;
}

static float dither(float2 p) { return (fract(52.98 * fract(dot(p, float2(0.0671, 0.00584)))) - 0.5) / 255.0; }
// Holds hue in the highlights, then rolls off like film.
static float3 curve(float3 x) { return saturate(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14)); }
static float3 film(float3 c) {
    float peak = max(c.r, max(c.g, c.b));
    return mix(curve(c), c / max(peak, 1e-4) * curve(float3(peak)), 0.45);
}
// Relief between here and the Sun. A crater wall that catches light also throws a shadow.
static float sunlit(float3 q, float3 l, float sea, float h0) {
    float up = dot(q, l), block = 0.0;
    if (up > 0.45 || up < -0.1) return 1.0;
    float3 along = normalize(l - q * up);
    for (int i = 1; i <= 7; i++) {
        float t = 0.004 * pow(1.72, float(i));
        float over = height(normalize(q + along * t), sea) - h0 - up * t - 0.5 * t * t;
        block = max(block, over / (0.10 * t));                                   // sharp at contact, soft with distance
    }
    return 1.0 - smoothstep(0.0, 1.0, block);
}

static float4 moonAt(float2 pixel, constant Uniforms &u) {
    float2 size = u.frame.xy;
    float time = u.frame.z, e = atan2(u.a.y, u.a.x);
    float3 tint = u.b.rgb;
    float unit = min(size.x, size.y);
    float2 p = (pixel * 2.0 - size) / unit;
    p.y = -p.y;
    const float R = 0.80;
    float r = length(p) / R, lit = 0.5 - 0.5 * cos(e);
    float3 L = normalize(float3(sin(e), 0.10, -cos(e)));

    // Stars.
    float3 colour = float3(0.0);
    float2 cell = floor(pixel / 9.0);
    float3 s = hash3(float3(cell, 4.0));
    float star = step(0.965, s.x) * smoothstep(1.6, 0.0, length(fract(pixel / 9.0) * 9.0 - 2.0 - 5.0 * s.yz));
    colour += star * (0.2 + 0.4 * s.y) * smoothstep(1.05, 1.25, r);

    float edge = 2.0 / (unit * R);
    float cover = smoothstep(1.0 + edge, 1.0 - edge, r);
    if (cover > 0.0) {
        float2 d = p / R; float rr = min(dot(d, d), 0.9999);
        float3 n = float3(d, sqrt(1.0 - rr));
        float ay = u.a.z, ax = -u.a.w;
        float3x3 my = float3x3(float3(cos(ay), 0, sin(ay)), float3(0, 1, 0), float3(-sin(ay), 0, cos(ay)));
        float3x3 mx = float3x3(float3(1, 0, 0), float3(0, cos(ax), -sin(ax)), float3(0, sin(ax), cos(ax)));
        float3x3 m = mx * my;
        float3 q = m * n;
        float sea = maria(q);
        // Tilt the normal by the slope of the height field.
        float k = 0.006, h0 = height(q, sea);
        float3 t1 = normalize(cross(abs(q.y) < 0.9 ? float3(0, 1, 0) : float3(1, 0, 0), q)), t2 = cross(q, t1);
        float3 g = t1 * (height(normalize(q + k * t1), sea) - h0) + t2 * (height(normalize(q + k * t2), sea) - h0);
        float3 bent = normalize(n - transpose(m) * g / k * 0.95);

        float mu0 = max(dot(bent, L), 0.0), mu = max(n.z, 0.05);
        // Lunar dust barely darkens at the limb, unlike a painted ball.
        float shade = mix(mu0, 2.0 * mu0 / (mu0 + mu + 0.05), 0.42) * smoothstep(-0.06, 0.12, dot(n, L)) * sunlit(q, m * L, sea, h0);
        float albedo = mix(0.88, 0.46, sea) * (0.82 + 0.36 * fbm(q * 9.0));
        albedo += 0.20 * rays(q, place(-11, -43), 0.42) + 0.12 * rays(q, place(-20, 10), 0.16) + 0.08 * rays(q, place(-38, 8), 0.12);
        float3 dust = mix(float3(1.0, 0.955, 0.87), float3(0.86, 0.88, 0.92), sea * 0.6);
        float3 body = dust * albedo * shade * 1.05;
        body += float3(0.13, 0.16, 0.23) * albedo * mix(1.0, 0.12, lit) * (0.35 + 0.65 * n.z);           // earthshine
        body += mix(tint, float3(1.0), 0.6) * pow(1.0 - n.z, 5.0) * 0.55 * smoothstep(0.12, 0.0, lit);  // a new Moon keeps a thin rim
        body = film(body * 0.92);
        body = pow(body, float3(1.0 / 1.25));
        if (u.c.x > 0.5) {
            // First sight: a drawn globe that turns solid from the bottom up.
            float2 grid = float2(atan2(q.x, q.z), asin(clamp(q.y, -1.0, 1.0))) * 12.0 / M_PI_F;
            float2 near = abs(fract(grid - 0.5) - 0.5) / max(fwidth(grid), 1e-4);
            float line = max(1.0 - smoothstep(0.5, 1.5, min(near.x, near.y)), smoothstep(1.0 - 5.0 * edge, 1.0 - 2.0 * edge, r));
            float front = mix(-1.15, 1.15, smoothstep(0.5, 2.6, time)) + 0.05 * (fbm(q * 6.0) - 0.5);
            float solid = smoothstep(0.0, 0.03, front - d.y);
            body = mix(float3(0.75) * line + 0.03, body, solid) + tint * exp(-abs(front - d.y) * 34.0) * step(time, 2.6);
        }
        colour = mix(colour, body, cover);
    }
    float alpha = clamp(max(cover, max(colour.r, max(colour.g, colour.b))), 0.0, 1.0);
    return float4(min(colour, float3(alpha)), alpha);
}

// One sample while it moves, a clean still once it stops.
fragment float4 moon(Out in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
    int count = max(int(u.frame.w), 1);
    float4 sum = float4(0.0);
    for (int i = 0; i < count; i++) {
        float2 jitter = count == 1 ? float2(0.0) : fract(float2(i + 0.5) * float2(0.7548777, 0.5698403)) - 0.5;
        sum += moonAt(in.position.xy + jitter, u);
    }
    sum /= float(count);
    sum.rgb += dither(in.position.xy);
    return float4(clamp(sum.rgb, 0.0, sum.a), sum.a);
}

// ---- The other eight. a.x: 0 Sun, 2 Mars, 3 Mercury, 4 Jupiter, 5 Venus, 6 Saturn, 7 Rahu, 8 Ketu

static float3 skin(int kind, float3 q) {
    float lat = q.y, swirl = fbm(q * 3.0);
    if (kind == 2) {
        float3 c = mix(float3(0.78, 0.33, 0.15), float3(0.36, 0.15, 0.10), smoothstep(0.42, 0.62, fbm(q * 2.4 + 3.0)));
        c *= 0.80 + 0.45 * fbm(q * 9.0);
        return mix(c, float3(0.95, 0.92, 0.88), smoothstep(0.90, 0.94, abs(lat) + 0.06 * (swirl - 0.5)));
    }
    if (kind == 3) return mix(float3(0.62, 0.56, 0.50), float3(0.36, 0.33, 0.32), smoothstep(0.35, 0.65, fbm(q * 4.0))) * (0.8 + 0.4 * fbm(q * 13.0));
    if (kind == 4) {
        float curl = fbm(q * float3(4.0, 14.0, 4.0) + 1.6 * fbm(q * 7.0)) - 0.47;
        float y = lat + 0.055 * curl;
        // Belts of uneven width, the two by the equator darkest.
        float belts = 0.95 * smoothstep(0.075, 0.03, abs(y - 0.17)) + 0.85 * smoothstep(0.095, 0.04, abs(y + 0.18)) + 0.5 * smoothstep(0.05, 0.01, abs(y - 0.42))
                    + 0.45 * smoothstep(0.05, 0.01, abs(y + 0.47)) + 0.35 * smoothstep(0.03, 0.0, abs(y + 0.02)) + 0.3 * smoothstep(0.04, 0.0, abs(y - 0.62));
        float3 c = mix(float3(0.93, 0.85, 0.72), float3(0.55, 0.28, 0.15), saturate(belts * (0.95 + 1.3 * curl)));
        c = mix(c, float3(0.55, 0.48, 0.43), smoothstep(0.60, 0.95, abs(y)));
        c *= 0.90 + 0.25 * fbm(q * float3(5.0, 30.0, 5.0));
        float2 spot = float2(atan2(q.x, q.z) - 0.02, asin(clamp(lat, -1.0, 1.0)) + 0.36) / float2(0.25, 0.13);
        c = mix(c, float3(0.94, 0.86, 0.74), smoothstep(1.5, 1.1, length(spot)) * 0.8);
        return mix(c, float3(0.74, 0.23, 0.12), smoothstep(1.05, 0.8, length(spot)));
    }
    if (kind == 5) return mix(float3(0.96, 0.86, 0.64), float3(0.80, 0.58, 0.34), smoothstep(0.35, 0.68, fbm(q * float3(1.6, 5.0, 1.6) + 2.2 * swirl)));
    if (kind == 6) return mix(float3(0.93, 0.82, 0.60), float3(0.72, 0.56, 0.36), smoothstep(-0.4, 0.8, sin(lat * 19.0 + 3.0 * sin(lat * 5.0) + 0.3 * swirl)));
    if (kind == 7) return float3(0.10, 0.12, 0.20) * (0.6 + 0.8 * fbm(q * 5.0));
    return mix(float3(0.50, 0.19, 0.10), float3(0.20, 0.07, 0.06), smoothstep(0.38, 0.62, fbm(q * 3.4)));
}

static float4 planetAt(float2 pixel, constant Uniforms &u) {
    float2 size = u.frame.xy;
    int kind = int(u.a.x + 0.5);
    float unit = min(size.x, size.y), R = kind == 6 ? 0.46 : 0.90;
    float2 d = (pixel * 2.0 - size) / unit / R;
    d.y = -d.y;
    float r = length(d), edge = 2.0 / (unit * R);
    float cover = smoothstep(1.0 + edge, 1.0 - edge, r);
    float3 L = normalize(float3(-0.52, 0.50, 0.70)), n = float3(d, sqrt(max(1.0 - r * r, 0.0001)));
    float ay = u.a.z + 0.3, ax = -u.a.w;
    float3x3 my = float3x3(float3(cos(ay), 0, sin(ay)), float3(0, 1, 0), float3(-sin(ay), 0, cos(ay)));
    float3x3 mx = float3x3(float3(1, 0, 0), float3(0, cos(ax), -sin(ax)), float3(0, sin(ax), cos(ax)));
    float3 axis = normalize(float3(0.25, 0.90, 0.34));

    float3 colour = float3(0.0);
    if (cover > 0.0) {
        float3 q = mx * (my * n);
        if (kind == 6) q = float3(q.x, dot(n, axis), q.z);
        if (kind == 0) {
            float cell = 0.6 * fbm(q * 5.0 + 2.6 * fbm(q * 4.0)) + 0.4 * fbm(q * 22.0), dark = smoothstep(0.27, 0.20, fbm(q * 3.6 + 9.0));
            colour = mix(float3(1.0, 0.42, 0.05), float3(1.0, 0.84, 0.36), smoothstep(0.26, 0.66, cell));
            colour += float3(0.5, 0.45, 0.3) * smoothstep(0.60, 0.74, cell);
            colour *= (0.62 + 0.38 * n.z) * (1.0 - 0.6 * dark);
            colour = mix(colour, float3(1.0, 0.36, 0.05), 0.55 * pow(1.0 - n.z, 2.0));
        } else {
            float3 bent = n;
            if (kind == 3 || kind == 2) {
                float k = 0.012, soft = kind == 3 ? 0.55 : 0.18;
                float3 t1 = normalize(cross(float3(0.1, 1.0, 0.2), q)), t2 = cross(q, t1);
                float h = height(q, 0.0);
                float3 g = t1 * (height(normalize(q + k * t1), 0.0) - h) + t2 * (height(normalize(q + k * t2), 0.0) - h);
                bent = normalize(n - transpose(mx * my) * g / k * soft);
            }
            float light = max(dot(bent, L), 0.0);
            if (kind == 6) {
                // The rings lay a band of shade across the ball.
                float t = -dot(n, axis) / dot(L, axis); float reach = length(n + L * t);
                if (t > 0.0 && reach > 1.25 && reach < 2.1) light *= 0.45;
            }
            float3 base = skin(kind, q);
            if (kind >= 7) {
                // Eclipses: a dark ball with the Sun just behind its edge.
                float rim = pow(1.0 - n.z, 2.4) * smoothstep(-0.9, 0.7, dot(normalize(d + 1e-4), L.xy));
                colour = base * (0.35 + 0.75 * light) + (kind == 7 ? float3(0.62, 0.78, 1.0) : float3(1.0, 0.56, 0.26)) * rim * 1.9;
            } else {
                colour = film(base * (0.045 + 1.25 * light));
                colour = pow(colour, float3(1.0 / 1.25));
            }
        }
    }
    float alpha = cover;
    if (kind == 6) {
        float3 at = float3(d, -(d.x * axis.x + d.y * axis.y) / axis.z);
        float reach = length(at), soft = 3.0 * edge;
        float band = smoothstep(1.25, 1.25 + soft, reach) * smoothstep(2.1, 2.1 - soft, reach);
        band *= 1.0 - 0.85 * smoothstep(0.05 + soft, 0.02, abs(reach - 1.80));
        float along = dot(at, L);
        float shade = along < 0.0 && dot(at, at) - along * along < 1.0 ? 0.12 : 1.0;
        float3 dust = mix(float3(0.62, 0.50, 0.36), float3(0.92, 0.82, 0.64), noise(float3(reach * 16.0, 1.0, 4.0))) * shade;
        float front = (r > 1.0 || at.z > n.z) ? 1.0 : 1.0 - cover;
        band *= front * 0.95;
        colour = mix(colour * alpha, dust, band);
        alpha = max(alpha, band);
        return float4(min(colour, float3(alpha)), alpha);
    }
    return float4(clamp(colour, 0.0, 1.0) * alpha, alpha);
}

fragment float4 planet(Out in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
    int count = max(int(u.frame.w), 1);
    float4 sum = float4(0.0);
    for (int i = 0; i < count; i++) {
        float2 jitter = count == 1 ? float2(0.0) : fract(float2(i + 0.5) * float2(0.7548777, 0.5698403)) - 0.5;
        sum += planetAt(in.position.xy + jitter, u);
    }
    return sum / float(count);
}
"""
