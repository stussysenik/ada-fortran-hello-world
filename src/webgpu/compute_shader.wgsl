struct Params {
  nx: u32,
  ny: u32,
  dt: f32,
  damping: f32,
  wave_speed: f32,
  dispersion_r: f32,
  dispersion_g: f32,
  dispersion_b: f32,
};

@group(0) @binding(0) var<storage, read_write> field: array<f32>;
@group(0) @binding(1) var<storage, read_write> prev: array<f32>;
@group(0) @binding(2) var<uniform> params: Params;

@compute @workgroup_size(16, 16)
fn wave_step(@builtin(global_invocation_id) gid: vec3<u32>) {
  let i = gid.x;
  let j = gid.y;
  let nx = params.nx;
  let ny = params.ny;

  if (i < 1u || i >= nx - 1u || j < 1u || j >= ny - 1u) {
    return;
  }

  let dispersion = vec3<f32>(params.dispersion_r, params.dispersion_g, params.dispersion_b);

  for (var c: u32 = 0u; c < 3u; c++) {
    let idx = (i + j * nx) * 3u + c;

    let left  = field[(i - 1u + j * nx) * 3u + c];
    let right = field[(i + 1u + j * nx) * 3u + c];
    let up    = field[(i + (j - 1u) * nx) * 3u + c];
    let down  = field[(i + (j + 1u) * nx) * 3u + c];
    let cur   = field[idx];
    let prv   = prev[idx];

    let laplacian = left + right + up + down - 4.0 * cur;
    let velocity = (cur - prv) * params.damping;

    prev[idx] = cur;
    field[idx] = cur + velocity + params.wave_speed * params.wave_speed * params.dt * params.dt * laplacian * dispersion[c];
  }
}

struct BrushParams {
  cx: f32,
  cy: f32,
  radius: f32,
  r: f32,
  g: f32,
  b: f32,
};

@group(0) @binding(0) var<storage, read_write> brush_field: array<f32>;
@group(0) @binding(1) var<uniform> brush: BrushParams;
@group(0) @binding(2) var<uniform> grid: Params;

@compute @workgroup_size(16, 16)
fn inject_brush(@builtin(global_invocation_id) gid: vec3<u32>) {
  let i = gid.x;
  let j = gid.y;

  if (i >= grid.nx || j >= grid.ny) {
    return;
  }

  let dx = f32(i) - brush.cx;
  let dy = f32(j) - brush.cy;
  let dist = sqrt(dx * dx + dy * dy);

  if (dist < brush.radius) {
    let weight = pow(1.0 - dist / brush.radius, 2.0);
    let idx = (i + j * grid.nx) * 3u;
    brush_field[idx]     = brush_field[idx]     + brush.r * weight;
    brush_field[idx + 1u] = brush_field[idx + 1u] + brush.g * weight;
    brush_field[idx + 2u] = brush_field[idx + 2u] + brush.b * weight;
  }
}

struct ChromaParams {
  nx: u32,
  ny: u32,
  strength: f32,
};

@group(0) @binding(0) var<storage, read_write> chroma_field: array<f32>;
@group(0) @binding(1) var<uniform> chroma: ChromaParams;

@compute @workgroup_size(16, 16)
fn chromatic_dispersion(@builtin(global_invocation_id) gid: vec3<u32>) {
  let i = gid.x;
  let j = gid.y;

  if (i < 1u || i >= chroma.nx - 1u || j < 1u || j >= chroma.ny - 1u) {
    return;
  }

  let idx = (i + j * chroma.nx) * 3u;
  let s = chroma.strength;

  let red_shifted = chroma_field[(i + 1u + j * chroma.nx) * 3u];
  chroma_field[idx] = chroma_field[idx] * (1.0 - s) + red_shifted * s;

  let blue_shifted = chroma_field[(i - 1u + j * chroma.nx) * 3u + 2u];
  chroma_field[idx + 2u] = chroma_field[idx + 2u] * (1.0 - s) + blue_shifted * s;
}
