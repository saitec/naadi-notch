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
    colour += u.c.y * star * (0.2 + 0.4 * s.y) * smoothstep(1.05, 1.25, r);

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
    return float4(colour, cover);
}

// Raw light, and the part of it bright enough to bloom.
struct Light { float4 colour [[color(0)]]; float4 glow [[color(1)]]; };
static Light split(float4 c) {
    float peak = max(c.r, max(c.g, c.b));
    return { c, float4(c.rgb * smoothstep(0.35, 1.1, peak), 1.0) };
}
static float2 spread(int i, int count) { return count == 1 ? float2(0.0) : fract(float2(i + 0.5) * float2(0.7548777, 0.5698403)) - 0.5; }

// One sample while it moves, a clean still once it stops.
fragment Light moon(Out in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
    int count = max(int(u.frame.w), 1);
    float4 sum = float4(0.0);
    for (int i = 0; i < count; i++) sum += min(moonAt(in.position.xy + spread(i, count), u), 5.0);
    return split(sum / float(count));
}

// Adds the bloom to the light, then does the film curve once, on the total.
fragment float4 finish(Out in [[stage_in]], constant Uniforms &u [[buffer(0)]], texture2d<float> scene [[texture(0)]],
                       texture2d<float> tight [[texture(1)]], texture2d<float> wide [[texture(2)]]) {
    constexpr sampler soft(filter::linear, address::clamp_to_edge);
    float2 size = u.frame.xy, at = in.position.xy, uv = at / size;
    float4 c = scene.read(uint2(at));
    float2 rim = min(at, size - at);
    float room = smoothstep(0.0, 0.10 * min(size.x, size.y), min(rim.x, rim.y));     // gone before the frame ends
    float3 bloom = (tight.sample(soft, uv).rgb * 0.16 + wide.sample(soft, uv).rgb * 0.38) * room;
    float3 lit = pow(film((c.rgb + bloom) * 0.92), float3(1.0 / 1.25)) + dither(at);
    float alpha = saturate(max(c.a, max(lit.r, max(lit.g, lit.b))));
    return float4(clamp(lit, 0.0, alpha), alpha);
}

// ---- The other eight. a.x: 0 Sun, 2 Mars, 3 Mercury, 4 Jupiter, 5 Venus, 6 Saturn, 7 Rahu, 8 Ketu

static float3 skin(int kind, float3 q) {
    float lat = q.y, swirl = fbm(q * 3.0);
    if (kind == 2) {
        float3 w = q + 0.35 * (float3(fbm(q * 2.0), fbm(q * 2.0 + 4.0), fbm(q * 2.0 + 8.0)) - 0.47);
        float dark = smoothstep(0.44, 0.66, fbm(w * 2.3 + 3.0)), dust = fbm(w * 7.0);
        float3 c = mix(float3(0.72, 0.33, 0.16), float3(0.30, 0.15, 0.11), dark * (0.6 + 0.6 * dust));
        c = mix(c, float3(0.86, 0.52, 0.30), smoothstep(0.50, 0.75, fbm(w * 3.7 + 12.0)) * 0.7);
        c *= 0.72 + 0.60 * fbm(q * 15.0);
        return mix(c, float3(0.92, 0.90, 0.88), smoothstep(0.905, 0.955, abs(lat) + 0.13 * (fbm(q * 8.0) - 0.47)));
    }
    if (kind == 3) {
        float3 c = mix(float3(0.56, 0.50, 0.44), float3(0.30, 0.28, 0.27), smoothstep(0.35, 0.65, fbm(q * 3.2 + swirl))) * (0.70 + 0.62 * fbm(q * 13.0));
        return c + float3(0.50, 0.48, 0.45) * (0.42 * rays(q, place(-34, 26), 0.26) + 0.36 * rays(q, place(12, -38), 0.20) + 0.25 * rays(q, place(22, 34), 0.13));
    }
    if (kind == 4) {
        float curl = fbm(q * float3(4.0, 16.0, 4.0) + 1.9 * fbm(q * float3(6.0, 10.0, 6.0))) - 0.47;
        float y = lat + 0.075 * curl;
        // Belts of uneven width, the two by the equator darkest.
        float belts = 0.95 * smoothstep(0.085, 0.03, abs(y - 0.17)) + 0.90 * smoothstep(0.105, 0.04, abs(y + 0.18)) + 0.55 * smoothstep(0.06, 0.01, abs(y - 0.42))
                    + 0.50 * smoothstep(0.06, 0.01, abs(y + 0.50)) + 0.30 * smoothstep(0.03, 0.0, abs(y + 0.02)) + 0.35 * smoothstep(0.05, 0.0, abs(y - 0.62));
        float3 c = mix(float3(0.88, 0.78, 0.64), float3(0.48, 0.25, 0.14), saturate(belts * (0.95 + 2.0 * curl)));
        c = mix(c, float3(0.46, 0.41, 0.38), smoothstep(0.55, 0.95, abs(y)));
        c *= 0.80 + 0.42 * fbm(q * float3(7.0, 34.0, 7.0) + 2.0 * curl);
        float2 spot = float2(atan2(q.x, q.z) - 0.02, asin(clamp(lat, -1.0, 1.0)) + 0.36) / float2(0.24, 0.125);
        float turn = length(spot) + 0.25 * curl;
        c = mix(c, float3(0.90, 0.80, 0.68), smoothstep(1.55, 1.1, turn) * 0.75);
        return mix(c, float3(0.66, 0.24, 0.13) * (0.85 + 0.2 * sin(turn * 14.0)), smoothstep(1.10, 0.80, turn));
    }
    if (kind == 5) {
        float3 w = q * float3(1.3, 4.2, 1.3); w.y += 0.9 * abs(q.x);                    // Venus' clouds sweep back into a V
        float c = fbm(w + 1.6 * fbm(q * 2.4 + 5.0)), fine = fbm(w * 4.0);
        return mix(float3(0.90, 0.78, 0.56), float3(0.66, 0.46, 0.26), smoothstep(0.30, 0.72, c)) * (0.86 + 0.28 * fine);
    }
    if (kind == 6) {
        float y = lat + 0.010 * (swirl - 0.47);
        float bands = 0.5 + 0.5 * sin(y * 17.0 + 3.0 * sin(y * 5.0)), fine = noise(float3(y * 46.0, 2.0, 7.0));
        float3 c = mix(float3(0.88, 0.74, 0.51), float3(0.62, 0.47, 0.30), 0.62 * bands + 0.38 * fine);
        return mix(c, float3(0.50, 0.46, 0.36), smoothstep(0.62, 0.98, abs(lat)));
    }
    if (kind == 7) return float3(0.05, 0.065, 0.12) * (0.5 + 1.1 * fbm(q * 4.0 + 1.5 * swirl));
    return mix(float3(0.36, 0.12, 0.06), float3(0.09, 0.035, 0.03), smoothstep(0.36, 0.60, fbm(q * 3.0 + 1.2 * swirl)));
}

// How much a gas ball's cloud tops, or a rock's ground, stand up.
static float relief(int kind, float3 q) {
    if (kind == 2) return 0.38 * height(q, 0.35) + 0.030 * fbm(q * 5.0);
    if (kind == 3) return height(q, 0.0);
    if (kind == 5) return 0.014 * fbm(q * float3(3.0, 9.0, 3.0));
    if (kind == 4) return 0.008 * fbm(q * float3(8.0, 26.0, 8.0));
    return 0.0;
}

// A lamp with some width: light creeps a little past the edge of night.
static float lamp(float up, float w) { return up > w ? up : up < -w ? 0.0 : (up + w) * (up + w) / (4.0 * w); }

// How much of the light the rings stop, by distance from the ball: thin inner ring, dense
// middle, the dark gap, a paler outer ring with a hairline in it.
static float ringed(float reach, float soft) {
    float c = 0.30 * smoothstep(1.24 - soft, 1.30 + soft, reach) + 0.62 * smoothstep(1.50 - soft, 1.54 + soft, reach);
    c *= 1.0 - 0.94 * smoothstep(1.93 - soft, 1.95 + soft, reach) * smoothstep(2.03 + soft, 2.01 - soft, reach);
    c *= mix(1.0, 0.72, smoothstep(2.0, 2.03, reach)) * (1.0 - 0.6 * smoothstep(0.014 + soft, 0.0, abs(reach - 2.20)));
    c *= 0.70 + 0.30 * noise(float3(reach * 34.0, 1.0, 4.0)) + 0.18 * (noise(float3(reach * 95.0, 5.0, 4.0)) - 0.5);
    return saturate(c) * smoothstep(2.30 + soft, 2.28 - soft, reach);
}

static float4 planetAt(float2 pixel, constant Uniforms &u) {
    float2 size = u.frame.xy;
    int kind = int(u.a.x + 0.5);
    float unit = min(size.x, size.y), R = kind == 6 ? 0.41 : kind == 0 ? 0.72 : 0.80;
    float2 d = (pixel * 2.0 - size) / unit / R;
    d.y = -d.y;
    float2 flat = d;
    float3 axis = normalize(float3(0.25, 0.90, 0.34));
    // Fast spinners bulge at the middle.
    if (kind == 6) { float2 a = normalize(axis.xy); d += a * dot(d, a) * 0.09; }
    if (kind == 4) d.y *= 1.04;
    float r = length(d), edge = 2.0 / (unit * R);
    float cover = smoothstep(1.0 + edge, 1.0 - edge, r);
    float3 L = normalize(float3(-0.60, 0.46, 0.60)), n = float3(d, sqrt(max(1.0 - r * r, 0.0001)));
    float ay = u.a.z + 0.3, ax = -u.a.w;
    float3x3 my = float3x3(float3(cos(ay), 0, sin(ay)), float3(0, 1, 0), float3(-sin(ay), 0, cos(ay)));
    float3x3 mx = float3x3(float3(1, 0, 0), float3(0, cos(ax), -sin(ax)), float3(0, sin(ax), cos(ax)));
    float3x3 m = mx * my;
    float limb = 1.0 - n.z;

    float3 colour = float3(0.0);
    if (cover > 0.0) {
        float3 q = m * n;
        if (kind == 6) q = float3(q.x, dot(n, axis), q.z);
        if (kind == 0) {
            // Boiling cells between dark lanes, brighter plages, a few spots with a paler ring.
            float3 w = q + 0.22 * (float3(fbm(q * 3.0), fbm(q * 3.0 + 6.0), fbm(q * 3.0 + 12.0)) - 0.47);
            float broad = fbm(w * 3.2), cell = noise(w * 34.0 + 3.0 * fbm(w * 9.0)), lace = 1.0 - abs(2.0 * fbm(w * 7.0 + 1.8 * broad) - 1.0);
            float heat = 0.50 * smoothstep(0.25, 0.70, broad) + 0.24 * cell + 0.42 * smoothstep(0.72, 1.0, lace);
            float spot = fbm(q * 3.6 + 9.0);
            heat *= (1.0 - 0.45 * smoothstep(0.29, 0.25, spot)) * (1.0 - 0.6 * smoothstep(0.24, 0.20, spot));
            colour = mix(float3(0.62, 0.10, 0.008), float3(1.45, 0.45, 0.045), smoothstep(0.05, 0.62, heat));
            colour = mix(colour, float3(2.7, 1.45, 0.38), smoothstep(0.55, 1.05, heat));
            // The edge is cooler, so it dims and reddens.
            colour *= mix(float3(0.50, 0.22, 0.10), float3(1.12), pow(n.z, 0.55));
            colour += float3(1.5, 0.42, 0.06) * pow(limb, 5.0);
        } else {
            float3 bent = n; float open = 1.0;
            bool rock = kind == 2 || kind == 3;
            if (rock || kind == 4 || kind == 5) {
                float k = rock ? 0.007 : 0.012;
                float3 t1 = normalize(cross(float3(0.1, 1.0, 0.2), q)), t2 = cross(q, t1);
                float h = relief(kind, q);
                float3 g = t1 * (relief(kind, normalize(q + k * t1)) - h) + t2 * (relief(kind, normalize(q + k * t2)) - h);
                bent = normalize(n - transpose(m) * g / k * (kind == 3 ? 0.85 : 1.0));
                if (rock) open = sunlit(q, m * L, kind == 3 ? 0.0 : 0.55, height(q, kind == 3 ? 0.0 : 0.55));
            }
            float up = dot(n, L), night = smoothstep(-0.10, 0.16, up);
            float light = lamp(dot(bent, L), kind == 5 ? 0.30 : rock ? 0.05 : 0.18) * night * open;
            // Rock throws light straight back and stays bright to the rim; gas dims toward it.
            light = rock ? mix(light, 2.0 * light / (light + max(n.z, 0.05) + 0.05), 0.30) : light * mix(1.0, pow(n.z, 0.45), 0.75);
            if (kind == 6) {
                float t = -dot(n, axis) / dot(L, axis), reach = length(n + L * t);
                if (t > 0.0) light *= 1.0 - 0.82 * ringed(reach, 0.035);
            }
            float3 base = skin(kind, q);
            float3 sun = mix(float3(1.0, 0.50, 0.26), float3(1.0, 0.97, 0.92), rock && kind == 3 ? 1.0 : smoothstep(-0.05, 0.40, up));   // air warms the last light
            float3 fill = mix(float3(0.030, 0.022, 0.018), float3(0.020, 0.028, 0.046), 0.5 + 0.5 * n.y);
            if (kind == 6) fill += float3(0.055, 0.042, 0.026) * smoothstep(0.5, -0.4, dot(n, axis));     // lit by its own rings
            colour = base * (sun * light * 1.5 + fill * (0.6 + 0.4 * n.z));
            // A second, faint cold light behind, so the night side keeps an outline.
            colour += float3(0.10, 0.15, 0.26) * pow(limb, 3.5) * smoothstep(0.0, 0.9, dot(n, normalize(float3(0.75, -0.45, -0.25)))) * (kind >= 7 ? 0.0 : 0.55);
            // Air glowing along the lit edge.
            float3 air = kind == 2 ? float3(0.85, 0.52, 0.36) * 0.40 : kind == 4 ? float3(0.80, 0.66, 0.52) * 0.30 : kind == 5 ? float3(1.0, 0.82, 0.52) * 0.95 : kind == 6 ? float3(0.9, 0.74, 0.48) * 0.28 : float3(0.0);
            colour += air * pow(limb, 2.6) * smoothstep(-0.30, 0.75, up);
            if (kind >= 7) {
                // Eclipses: the Sun just behind the edge, with one bead of it breaking through.
                float2 out = normalize(d + 1e-4), from = normalize(float2(-0.62, 0.60));
                float near = dot(out, from), rim = pow(limb, 5.0) * smoothstep(-0.75, 0.95, near);
                float3 fire = kind == 7 ? float3(0.42, 0.66, 1.25) : float3(1.45, 0.46, 0.12);
                colour = base * (0.22 + 0.50 * light) + fire * (0.10 * pow(limb, 1.8) * smoothstep(-0.9, 0.8, near) + 2.4 * rim);
                colour += (fire + 0.8) * 9.0 * exp(-170.0 * dot(d - from * 0.985, d - from * 0.985));
            }
        }
    }
    float alpha = cover;
    colour *= cover;
    if (kind == 0 && r > 0.97) {
        // The corona: thin streamers, uneven round the disc.
        float2 a = d / r;
        float stream = 0.45 + 1.1 * fbm(float3(a * 3.2, 0.7 * r)) * (0.6 + 0.8 * noise(float3(a * 11.0, 3.0)));
        colour += (1.0 - cover) * float3(1.0, 0.36, 0.07) * 0.42 * stream * exp(-(r - 1.0) * 11.0) * smoothstep(1.36, 1.10, r);
    }
    if (kind == 6) {
        float3 at = float3(flat, -(flat.x * axis.x + flat.y * axis.y) / axis.z);
        float reach = length(at), thick = ringed(reach, 1.5 * edge);
        float along = dot(at, L), off = sqrt(max(dot(at, at) - along * along, 0.0));
        float shade = along < 0.0 ? mix(0.03, 1.0, smoothstep(0.93, 1.05, off)) : 1.0;                 // the ball's own shadow, soft at the edge
        float3 dust = mix(float3(0.50, 0.38, 0.25), float3(0.92, 0.79, 0.58), smoothstep(1.3, 1.8, reach) * (0.55 + 0.45 * noise(float3(reach * 26.0, 1.0, 4.0))));
        dust *= shade * (0.95 + 0.25 * dot(normalize(at), L));
        float band = thick * ((r > 1.0 || at.z > n.z) ? 1.0 : 1.0 - cover);
        colour = mix(colour, dust, band);
        alpha = max(alpha, band);
    }
    return float4(colour, alpha);
}

fragment Light planet(Out in [[stage_in]], constant Uniforms &u [[buffer(0)]]) {
    int count = max(int(u.frame.w), 1);
    float4 sum = float4(0.0);
    for (int i = 0; i < count; i++) sum += min(planetAt(in.position.xy + spread(i, count), u), 5.0);
    return split(sum / float(count));
}

// The wall: soft clouds of one planet's colours, slowly folding, with light coming up from the foot.
struct Clouds { float4 frame, place, deep, main, side, bright, cloud; };
fragment float4 liquid(Out in [[stage_in]], constant Clouds &u [[buffer(0)]]) {
    float2 uv = in.position.xy / u.frame.xy;
    float aspect = u.frame.x / u.frame.y, t = u.frame.z;
    // The pointer pushes a shallow dent that the clouds slide round.
    float2 p = float2(uv.x * aspect, uv.y), away = p - float2(u.place.z * aspect, u.place.w);
    p = (p + away * 0.22 * exp(-dot(away, away) * 7.0)) * 1.1 + u.place.xy;
    for (int i = 1; i < 5; i++) {
        float k = float(i), a = 0.42 / k;
        p.x += a * sin(k * 1.9 * p.y + t * 0.21 + k * 1.7);
        p.y += a * cos(k * 1.7 * p.x - t * 0.16 + k * 2.3);
    }
    float dark = 0.5 + 0.5 * sin(p.x * 2.3 + p.y * 1.3 + 0.4), hue = 0.5 + 0.5 * sin(p.y * 2.1 - p.x * 1.7 + t * 0.05 + 2.0);
    float hill = 0.5 + 0.5 * sin(p.x * 1.9 + p.y * 2.6 + 4.0), pale = 0.5 + 0.5 * sin(p.x * 2.7 - p.y * 1.9 + 1.0);
    float3 c = mix(u.main.rgb, u.deep.rgb, smoothstep(0.35, 1.0, dark) * 0.9 * (1.0 - 0.6 * uv.y));
    c = mix(c, u.side.rgb, smoothstep(0.30, 0.95, hue) * 0.9 * (1.0 - smoothstep(0.35, 0.95, uv.y)) * (0.45 + 0.55 * uv.x));
    c = mix(c, mix(u.main.rgb, u.bright.rgb, 0.2), smoothstep(0.45, 1.0, pale) * (0.35 + 0.45 * uv.y));
    // A ceiling, so white words read, before the light from above is laid over it.
    float light = dot(pow(c, 2.2), float3(0.2126, 0.7152, 0.0722)) / 0.18;
    c *= pow(1.0 / pow(1.0 + light * light * light * light, 0.25), 1.0 / 2.2);
    float wave = 0.20 * (hill - 0.5) + 0.12 * (hue - 0.5);
    if (u.frame.w > 0.5) {
        // Beside the menu: light falls in from above, and the foot is dark, where the words are.
        float fall = 1.0 - uv.y + wave;
        c = mix(c, u.bright.rgb, pow(smoothstep(0.78, 1.14, fall), 1.25) * 0.55);
        c = mix(c, u.cloud.rgb, smoothstep(0.98, 1.22, fall) * 0.20);
        c = mix(c, float3(0.035, 0.035, 0.045), smoothstep(0.52, 1.0, uv.y + wave * 0.5) * 0.88);
    } else {
        // In the notch: behind the picture only, gone by the camera above and by the words beside it.
        c *= smoothstep(0.0, 0.85, uv.y) * (1.0 - smoothstep(0.45, 1.0, uv.x));
    }
    return float4(c + dither(in.position.xy), 1.0);
}
// ---- The board. A field of heights: twelve raised tiles, brass between them, and a soft lamp up on the left.
// u[0]: size, unit, samples. u[1]: lean, distance, zoom, turn. u[2]: middle, southern or not, how far the tiles are up.
// u[3]: how far two tiles are lifted. u[4...7]: their corners. u[8...16]: the planets, for their shadows.
static float slab(float a, float b) {
    const float k = 0.045;
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}
// How far a spot is from the nearest line of the chart.
static float lines(float2 p, float south) {
    float2 q = abs(p);
    float o = slab(1.0 - q.x, 1.0 - q.y);
    if (south > 0.5) return slab(o, slab(slab(abs(q.x - 0.5), abs(q.y - 0.5)), slab(q.y > 0.5 ? q.x : 1.0, q.x > 0.5 ? q.y : 1.0)));
    return slab(o, slab(abs(q.x - q.y) * 0.7071, abs(q.x + q.y - 1.0) * 0.7071));
}
static float within(float2 p, float4 a, float4 b) {
    float2 c[4] = { a.xy, a.zw, b.xy, b.zw };
    float t = 1.0;
    for (int i = 0; i < 4; i++) {
        float2 e = c[(i + 1) % 4] - c[i], w = p - c[i];
        if (dot(e, e) > 1e-6) t *= step(0.0, e.x * w.y - e.y * w.x);
    }
    return t;
}
static float rim(float2 p) {
    float2 q = abs(p) - 0.98;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.09;
}
static float bevel(float x) { x = saturate(x); return sqrt(max(1.0 - (1.0 - x) * (1.0 - x), 0.0)); }
static float tall(float2 p, constant float4 *u) {
    float s = rim(p);
    if (s > 0.0) return -0.17;
    float h = -0.17 + 0.17 * bevel(-s / 0.02 + 0.25);
    if (max(abs(p.x), abs(p.y)) < 1.0) {
        float up = 0.030 * u[2].w + 0.105 * (u[3].x * within(p, u[4], u[5]) + u[3].y * within(p, u[6], u[7]));
        h += bevel((lines(p, u[2].z) - 0.0068) / 0.020) * up;
    }
    return h;
}
static float3 boardAt(float2 pixel, constant float4 *u, texture2d<float> ink) {
    constexpr sampler soft(filter::linear, mip_filter::linear, address::clamp_to_edge);
    float2 a = (pixel - u[2].xy * u[0].xy) / u[0].z;
    a.y = -a.y;
    float t = u[1].x, yaw = u[1].w;
    float3 eye = u[1].y * float3(sin(yaw) * cos(t), sin(t), -cos(yaw) * cos(t));
    float3 f = normalize(-eye), right = normalize(cross(float3(0, 1, 0), f)), up = cross(f, right);
    float3 ray = normalize(f * u[1].z + right * a.x + up * a.y);
    float t0 = (0.17 - eye.y) / ray.y, t1 = (-0.17 - eye.y) / ray.y, k = t0, stride = (t1 - t0) / 32.0;
    float3 q = eye + ray * t1;
    // Off the board altogether there is only the table.
    bool near = rim((eye + ray * t0).xz) < 0.0 || rim(q.xz) < 0.0 || rim((eye + ray * (t0 + t1) * 0.5).xz) < 0.0;
    for (int i = 0; near && i < 32; i++) {
        k += stride;
        float3 at = eye + ray * k;
        if (at.y < tall(at.xz, u)) {
            float lo = k - stride, hi = k;
            for (int j = 0; j < 6; j++) {
                float m = 0.5 * (lo + hi);
                at = eye + ray * m;
                if (at.y < tall(at.xz, u)) hi = m; else lo = m;
            }
            q = eye + ray * hi;
            break;
        }
    }
    const float3 L = normalize(float3(-0.55, 0.75, 0.35));
    float2 lamp0 = q.xz - float2(-0.25, 0.25);
    float pool = exp(-dot(lamp0, lamp0) * 0.42);
    if (rim(q.xz) > 0.0 && q.y < -0.165)
        return float3(0.030, 0.031, 0.035) * pool * smoothstep(-0.02, 0.26, rim(q.xz + float2(-0.12, 0.08)));
    // The planets' shadows, thrown away from the lamp and gathered at their feet.
    float shade = 1.0;
    for (int i = 8; i < 17; i++) {
        float3 c = u[i].xyz - q;
        float along = dot(c, L), r = max(u[i].w, 0.001), foot = length(q.xz - u[i].xz) / r;
        if (along > 0.0) shade *= 1.0 - 0.88 * (1.0 - smoothstep(r * 0.6, r * 1.35, length(c - L * along)));
        shade *= 1.0 - 0.5 * exp(-foot * foot * 1.5);
    }
    const float2 e = float2(0.0016, 0);
    float3 n = normalize(float3(tall(q.xz - e.xy, u) - tall(q.xz + e.xy, u), 2.0 * e.x, tall(q.xz - e.yx, u) - tall(q.xz + e.yx, u)));
    float edge = max(abs(q.x), abs(q.z)), l = edge < 1.02 ? lines(q.xz, u[2].z) : 9.0;
    float chosen = within(q.xz, u[4], u[5]) * u[3].x + within(q.xz, u[6], u[7]) * u[3].y;
    bool frame = edge > 1.0;
    float brass = frame ? 0.0 : (1.0 - smoothstep(0.0062, 0.0095, l)) * u[2].w * (1.0 - smoothstep(0.016, 0.034, q.y));
    // And the shadow a raised tile throws on its neighbours.
    float cast = 1.0;
    for (int i = 1; i <= 7; i++) {
        float3 w = q + L * (0.012 * float(i) + 0.004);
        cast = min(cast, 1.0 - smoothstep(0.0, 0.012, tall(w.xz, u) - w.y));
    }
    float3 bounce = reflect(ray, n);
    float grain = (noise(float3(q.xz * 620.0, 0)) - 0.5) * 0.35, mottle = noise(float3(q.xz * 3.0, 5)) - 0.5;
    float box = smoothstep(0.62, 1.0, dot(normalize(bounce + float3(0, 0, grain * 0.10)), normalize(float3(-0.62, 0.62, 0.52))));
    float graze = pow(1.0 - max(dot(n, -ray), 0.0), 4.0);
    float3 base = frame ? float3(0.030, 0.031, 0.036) : mix(float3(0.034, 0.036, 0.044), float3(0.235, 0.222, 0.205), chosen);
    float facing = max(dot(n, L), 0.0);
    float3 lamp = float3(1.0, 0.95, 0.88) * (0.35 + 0.9 * pool);
    float3 c = base * (facing * 1.9 * shade * cast + 0.10) * lamp;
    c += float3(0.95, 0.93, 0.92) * box * (0.085 + 0.13 * chosen) * (1.0 + grain * 0.8 + mottle * 0.25) * shade * mix(0.35, 1.0, cast) * pool;
    c += float3(0.16, 0.19, 0.26) * graze * 0.35;
    const float3 metal = float3(0.95, 0.62, 0.27);
    c = mix(c, metal * ((facing * 0.42 * shade + 0.05) * lamp + box * 0.75 * shade + 0.10), brass);
    c += metal * chosen * (1.0 - smoothstep(0.0, 0.075, q.y)) * 0.55 * (frame ? 0.0 : 1.0);
    if (!frame && n.y > 0.97) {
        float4 word = ink.sample(soft, float2(0.5 + q.x * 0.5, 0.5 - q.z * 0.5), level(0));
        c = mix(c, word.rgb / max(word.a, 0.001) * (facing * 0.95 * shade + 0.10) * lamp, word.a * saturate(u[2].w));
    }
    return c;
}
fragment float4 board(Out in [[stage_in]], constant float4 *u [[buffer(0)]], texture2d<float> ink [[texture(0)]]) {
    int count = max(int(u[0].w), 1);
    float3 sum = float3(0.0);
    for (int i = 0; i < count; i++) sum += min(boardAt(in.position.xy + spread(i, count), u, ink), 2.0);
    float3 c = sum / float(count);
    c = c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14);
    return float4(pow(max(c, 0.0), float3(1.0 / 1.6)) + dither(in.position.xy), 1.0);
}

// A planet's picture, stood on the board.
struct Spot { float4 position [[position]]; float2 uv; };
vertex Spot stand(uint id [[vertex_id]], constant float4 &at [[buffer(0)]]) {
    float2 c = float2(id & 1, id >> 1) * 2.0 - 1.0;
    return { float4(at.xy + c * at.zw, 0, 1), float2(0.5 + c.x * 0.5, 0.5 - c.y * 0.5) };
}
fragment float4 ball(Spot in [[stage_in]], texture2d<float> face [[texture(0)]]) {
    constexpr sampler soft(filter::linear, mip_filter::linear);
    return face.sample(soft, in.uv);
}
"""
