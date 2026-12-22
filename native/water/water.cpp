// The reference implementation lives in prototype/scripts/fluid_field.gd.
// Keep all saveable state on that side of the boundary. Only geometry and
// scratch storage belong to the extension, one solver per dish.
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector4_array.hpp>

#include <algorithm>
#include <array>
#include <cmath>

using namespace godot;

namespace {
constexpr int width = 28;
constexpr int count = width * width;
constexpr double step = 1.0 / 20.0;
constexpr float max_speed = 18.0f;
constexpr float max_transport = 95.0f;

struct Cell {
    int index;
    int neighbors;
    Vector2 point;
    Vector2 normal;
    float boundary;
    double curl_a;
    double curl_b;
};

class PetriverseWater : public RefCounted {
    GDCLASS(PetriverseWater, RefCounted)

    std::array<Cell, count> cells{};
    int active = 0;
    std::array<uint8_t, count> wet{};
    std::array<float, count> pressure{}, divergence{};
    Vector2 origin;
    double spacing = 1.0;

    Vector2 interpolate(const Vector2 *field, Vector2 at) const {
        const auto grid = (at - origin) / static_cast<float>(spacing);
        // Bound the indices even if an external caller supplies a bad sample.
        if (!grid.is_finite()) return {};
        const float x = std::clamp(grid.x, 0.0f, width - 1.001f);
        const float y = std::clamp(grid.y, 0.0f, width - 1.001f);
        const int col = static_cast<int>(x), row = static_cast<int>(y);
        const auto *p = field + col + row * width;
        return p[0].lerp(p[1], x - col).lerp(p[width].lerp(p[width + 1], x - col), y - row);
    }

    void project(Vector2 *v) {
        pressure.fill(0);
        for (int k = 0; k < active; ++k) {
            const int i = cells[k].index;
            // GDScript scalar expressions use doubles, but packed fields use floats.
            divergence[i] = static_cast<float>(-0.5 * spacing *
                (double(v[i + 1].x) - v[i - 1].x + v[i + width].y - v[i - width].y));
        }
        // In-place Gauss-Seidel. Traversal order and the dry boundary matter.
        for (int pass = 0; pass < 9; ++pass) {
            for (int k = 0; k < active; ++k) {
                const Cell &c = cells[k];
                const int i = c.index;
                const double sum = double(pressure[i - 1]) + pressure[i + 1] +
                    pressure[i - width] + pressure[i + width];
                pressure[i] = static_cast<float>((divergence[i] + sum) / c.neighbors);
            }
        }
        for (int k = 0; k < active; ++k) {
            const Cell &c = cells[k];
            const int i = c.index;
            const auto adjacent = [&](int j) { return wet[j] ? pressure[j] : pressure[i]; };
            const Vector2 gradient(adjacent(i + 1) - adjacent(i - 1),
                                   adjacent(i + width) - adjacent(i - width));
            Vector2 projected = v[i] - gradient * static_cast<float>(0.5 / spacing);
            if (c.boundary > 0) projected -= c.normal * projected.dot(c.normal) * c.boundary;
            v[i] = projected.limit_length(max_speed);
        }
    }

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("configure", "center", "spacing", "points", "wet", "normals", "strengths"),
                             &PetriverseWater::configure);
        ClassDB::bind_method(D_METHOD("advance", "velocity", "transport", "sources", "phase", "clock"),
                             &PetriverseWater::advance);
    }

public:
    bool configure(Vector2 center, double grid_spacing, const PackedVector2Array &points,
                   const PackedByteArray &mask, const PackedVector2Array &normals,
                   const PackedFloat64Array &strengths) {
        active = 0;
        if (!std::isfinite(grid_spacing) || grid_spacing <= 0 || !center.is_finite() ||
            points.size() != count || mask.size() != count || normals.size() != count ||
            strengths.size() != count) return false;

        spacing = grid_spacing;
        origin = points[0];
        std::copy_n(mask.ptr(), count, wet.begin());
        int n = 0;
        for (int i = 0; i < count; ++i) {
            if (!wet[i]) continue;
            // All stencils require a dry outer ring, including on custom boards.
            if (i < width || i >= count - width || i % width == 0 || i % width == width - 1) return false;
            const int neighbors = wet[i - 1] + wet[i + 1] + wet[i - width] + wet[i + width];
            const Vector2 q = (points[i] - center) / 155.0f;
            cells[n++] = {i, std::max(neighbors, 1), points[i], normals[i], float(strengths[i]),
                          q.x * 1.13 + q.y * 0.71, q.x * -0.64 + q.y * 1.31};
        }
        active = n;
        return active != 0;
    }

    Array advance(const PackedVector2Array &velocity, const PackedVector2Array &transport,
                  const PackedVector4Array &sources, double phase, double clock) {
        if (!active || velocity.size() != count || transport.size() != count) return {};
        const Vector2 *v = velocity.ptr(), *offsets = transport.ptr();
        const int64_t source_count = sources.size();
        const Vector4 *wakes = source_count ? sources.ptr() : nullptr;
        // Copy on write leaves the previous arrays intact for interpolation.
        PackedVector2Array next = velocity, moved = transport;
        Vector2 *out = next.ptrw(), *carried_offsets = moved.ptrw();
        for (int k = 0; k < active; ++k) {
            const Cell &c = cells[k];
            const int i = c.index;
            const Vector2 carried = interpolate(v, c.point - v[i] * float(step));
            const Vector2 viscous = (v[i - 1] + v[i + 1] + v[i - width] + v[i + width]) * 0.25f;
            const double a = c.curl_a + phase + clock * 0.039;
            const double b = c.curl_b - phase * 0.7 - clock * 0.031;
            const Vector2 ambient = Vector2(.71f, -1.13f) * float(std::cos(a)) * 4.8f +
                                    Vector2(1.31f, .64f) * float(std::cos(b)) * 3.5f;
            Vector2 u = carried.lerp(viscous, 0.035f).lerp(ambient, float(step * 0.28));
            for (int64_t j = 0; j < source_count; ++j) {
                const Vector4 &s = wakes[j];
                const Vector2 offset = c.point - Vector2(s.x, s.y);
                const double distance_sq = offset.length_squared();
                if (distance_sq > 420.0 * 420.0) continue;
                double envelope = std::exp(-distance_sq / 6200.0);
                if (distance_sq < 1600.0) {
                    const double t = std::clamp((offset.length() - 12.0) / 28.0, 0.0, 1.0);
                    envelope *= t * t * (3.0 - 2.0 * t);
                }
                const Vector2 radial = offset.normalized();
                Vector2 force = radial.orthogonal() * s.w;
                if (s.z != 0) force += radial * s.z;
                u += force * float(envelope) * float(step);
            }
            out[i] = u;
        }
        project(out);
        const float relaxation = static_cast<float>(std::exp(-step * 0.045));
        for (int k = 0; k < active; ++k) {
            const Cell &c = cells[k];
            const Vector2 drift = out[c.index] * float(step);
            const Vector2 shifted = interpolate(offsets, c.point - drift) + drift;
            carried_offsets[c.index] = (shifted * relaxation).limit_length(max_transport);
        }
        return Array::make(next, moved);
    }
};

void initialize(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(PetriverseWater);
}
void terminate(ModuleInitializationLevel) {}
} // namespace

extern "C" GDExtensionBool GDE_EXPORT petriverse_water_init(GDExtensionInterfaceGetProcAddress get_proc,
        GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
    GDExtensionBinding::InitObject extension(get_proc, library, init);
    extension.register_initializer(initialize);
    extension.register_terminator(terminate);
    extension.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return extension.init();
}
