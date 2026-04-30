#include <metal_stdlib>
using namespace metal;

struct Particle {
    float2 position;
    float2 velocity;
};

struct Uniforms {
    float2 gravity;
    float  dt;
    float  neckHalf;
    float  radius;
    float  height;
    float  damping;
    uint   particleCount;
};

static inline float maxXAtY(float y, float neckHalf, float radius, float height) {
    float ay = min(abs(y), height);
    return neckHalf + (radius - neckHalf) * (ay / height);
}

kernel void hourglass_simulate(device Particle       *particles [[buffer(0)]],
                               constant Uniforms     &u         [[buffer(1)]],
                               uint                  gid        [[thread_position_in_grid]])
{
    if (gid >= u.particleCount) return;
    Particle p = particles[gid];

    p.velocity += u.gravity * u.dt;
    p.velocity *= u.damping;
    p.position += p.velocity * u.dt;

    // top / bottom caps
    if (p.position.y > u.height) {
        p.position.y = u.height;
        p.velocity.y = -p.velocity.y * 0.2;
    } else if (p.position.y < -u.height) {
        p.position.y = -u.height;
        p.velocity.y = -p.velocity.y * 0.2;
    }

    // slanted side walls
    float maxX = maxXAtY(p.position.y, u.neckHalf, u.radius, u.height);
    if (abs(p.position.x) > maxX) {
        float sx = sign(p.position.x);
        float sy = (p.position.y >= 0.0) ? 1.0 : -1.0;
        p.position.x = sx * maxX;

        // wall direction (going from neck (neckHalf,0) outward to (radius, sy*height))
        float dx = u.radius - u.neckHalf;
        float dy = u.height * sy;
        float invLen = rsqrt(dx * dx + dy * dy);
        // outward-pointing normal
        float2 n = float2(dy * invLen * sx, -dx * invLen * sx);

        float vn = dot(p.velocity, n);
        if (vn > 0.0) {
            p.velocity -= n * vn * 1.5;
        }
        p.velocity *= 0.6;
    }

    particles[gid] = p;
}

struct VOut {
    float4 position  [[position]];
    float  pointSize [[point_size]];
};

vertex VOut hourglass_vertex(uint                  vid       [[vertex_id]],
                             device const Particle *particles [[buffer(0)]])
{
    VOut o;
    Particle p = particles[vid];
    o.position = float4(p.position, 0.0, 1.0);
    o.pointSize = 4.0;
    return o;
}

fragment float4 hourglass_fragment(VOut  in        [[stage_in]],
                                   float2 pc       [[point_coord]])
{
    float2 d = pc - float2(0.5);
    float r = length(d);
    if (r > 0.5) discard_fragment();
    float a = smoothstep(0.5, 0.35, r);
    return float4(0.97, 0.86, 0.58, a);
}
