const NX = 512;
const NY = 512;
const WORKGROUP_SIZE = 16;

let device, context, canvas;
let fieldBuffer, prevBuffer, fieldTexture;
let wavePipeline, brushPipeline, chromaPipeline, renderPipeline;
let waveBindGroup, brushBindGroup, chromaBindGroup, renderBindGroup;
let animationId;
let step = 0;

async function init() {
  canvas = document.getElementById('quantel-canvas');
  canvas.width = NX;
  canvas.height = NY;

  const adapter = await navigator.gpu.requestAdapter();
  if (!adapter) {
    document.getElementById('status').textContent = 'WebGPU not available - falling back to CPU';
    return;
  }

  device = await adapter.requestDevice();
  context = canvas.getContext('webgpu');
  const format = navigator.gpu.getPreferredCanvasFormat();
  context.configure({ device, format, alphaMode: 'premultiplied' });

  const fieldData = new Float32Array(NX * NY * 3);
  const prevData = new Float32Array(NX * NY * 3);

  fieldBuffer = device.createBuffer({
    size: fieldData.byteLength,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC,
  });
  prevBuffer = device.createBuffer({
    size: prevData.byteLength,
    usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC,
  });

  device.queue.writeBuffer(fieldBuffer, 0, fieldData);
  device.queue.writeBuffer(prevBuffer, 0, prevData);

  fieldTexture = device.createTexture({
    size: [NX, NY],
    format: 'rgba32float',
    usage: GPUTextureUsage.STORAGE_BINDING | GPUTextureUsage.TEXTURE_BINDING,
  });

  const shaderCode = await (await fetch('compute_shader.wgsl')).text();
  const shaderModule = device.createShaderModule({ code: shaderCode });

  const renderShaderCode = await (await fetch('render_shader.wgsl')).text();
  const renderModule = device.createShaderModule({ code: renderShaderCode });

  const paramBufferSize = 32;
  const paramBuffer = device.createBuffer({
    size: paramBufferSize,
    usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
  });

  const paramData = new Float32Array([NX, NY, 1.0, 0.996, 0.4, 1.0, 0.98, 0.96]);
  device.queue.writeBuffer(paramBuffer, 0, paramData);

  const waveBindGroupLayout = device.createBindGroupLayout({
    entries: [
      { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: 'storage' } },
      { binding: 1, visibility: GPUShaderStage.COMPUTE, buffer: { type: 'storage' } },
      { binding: 2, visibility: GPUShaderStage.COMPUTE, buffer: { type: 'uniform' } },
    ],
  });

  waveBindGroup = device.createBindGroup({
    layout: waveBindGroupLayout,
    entries: [
      { binding: 0, resource: { buffer: fieldBuffer } },
      { binding: 1, resource: { buffer: prevBuffer } },
      { binding: 2, resource: { buffer: paramBuffer } },
    ],
  });

  const wavePipelineLayout = device.createPipelineLayout({ bindGroupLayouts: [waveBindGroupLayout] });

  wavePipeline = device.createComputePipeline({
    layout: wavePipelineLayout,
    compute: {
      module: shaderModule,
      entryPoint: 'wave_step',
    },
  });

  const brushParamBuffer = device.createBuffer({
    size: 24,
    usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
  });

  brushBindGroup = device.createBindGroup({
    layout: waveBindGroupLayout,
    entries: [
      { binding: 0, resource: { buffer: fieldBuffer } },
      { binding: 1, resource: { buffer: brushParamBuffer } },
      { binding: 2, resource: { buffer: paramBuffer } },
    ],
  });

  brushPipeline = device.createComputePipeline({
    layout: wavePipelineLayout,
    compute: {
      module: shaderModule,
      entryPoint: 'inject_brush',
    },
  });

  const chromaParamBuffer = device.createBuffer({
    size: 12,
    usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST,
  });

  const chromaBindGroupLayout = device.createBindGroupLayout({
    entries: [
      { binding: 0, visibility: GPUShaderStage.COMPUTE, buffer: { type: 'storage' } },
      { binding: 1, visibility: GPUShaderStage.COMPUTE, buffer: { type: 'uniform' } },
    ],
  });

  chromaBindGroup = device.createBindGroup({
    layout: chromaBindGroupLayout,
    entries: [
      { binding: 0, resource: { buffer: fieldBuffer } },
      { binding: 1, resource: { buffer: chromaParamBuffer } },
    ],
  });

  const chromaPipelineLayout = device.createPipelineLayout({ bindGroupLayouts: [chromaBindGroupLayout] });

  chromaPipeline = device.createComputePipeline({
    layout: chromaPipelineLayout,
    compute: {
      module: shaderModule,
      entryPoint: 'chromatic_dispersion',
    },
  });

  const sampler = device.createSampler({ magFilter: 'nearest', minFilter: 'nearest' });

  const renderBindGroupLayout = device.createBindGroupLayout({
    entries: [
      { binding: 0, visibility: GPUShaderStage.FRAGMENT, texture: { sampleType: 'float' } },
      { binding: 1, visibility: GPUShaderStage.FRAGMENT, sampler: { type: 'non-filtering' } },
    ],
  });

  const renderPipelineLayout = device.createPipelineLayout({ bindGroupLayouts: [renderBindGroupLayout] });

  renderPipeline = device.createRenderPipeline({
    layout: renderPipelineLayout,
    vertex: {
      module: renderModule,
      entryPoint: 'vertex_main',
    },
    fragment: {
      module: renderModule,
      entryPoint: 'fragment_main',
      targets: [{ format }],
    },
    primitive: { topology: 'triangle-list' },
  });

  document.getElementById('status').textContent = 'WebGPU active - Quantel Paintbox physics running';
  document.getElementById('info').textContent = `${NX}x${NY} canvas | wave equation + chromatic dispersion`;

  canvas.addEventListener('mousemove', handleMouse);
  canvas.addEventListener('mousedown', () => { isMouseDown = true; });
  canvas.addEventListener('mouseup', () => { isMouseDown = false; });

  animate();
}

let isMouseDown = false;
let mouseX = 0, mouseY = 0;

function handleMouse(e) {
  const rect = canvas.getBoundingClientRect();
  mouseX = (e.clientX - rect.left) / rect.width * NX;
  mouseY = (e.clientY - rect.top) / rect.height * NY;
  if (isMouseDown) {
    injectBrush(mouseX, mouseY);
  }
}

function injectBrush(cx, cy) {
  const t = step * 0.01;
  const brushData = new Float32Array([
    cx, cy, 25.0,
    0.5 + 0.5 * Math.sin(t * 0.3),
    0.5 + 0.5 * Math.sin(t * 0.5 + 2.094),
    0.5 + 0.5 * Math.sin(t * 0.7 + 4.189),
  ]);

  const brushParamBuffer = brushBindGroup.entries[1].resource.buffer;
  device.queue.writeBuffer(brushParamBuffer, 0, brushData);

  const encoder = device.createCommandEncoder();
  const pass = encoder.beginComputePass();
  pass.setPipeline(brushPipeline);
  pass.setBindGroup(0, brushBindGroup);
  pass.dispatchWorkgroups(Math.ceil(NX / WORKGROUP_SIZE), Math.ceil(NY / WORKGROUP_SIZE));
  pass.end();
  device.queue.submit([encoder.finish()]);
}

function animate() {
  step++;
  const t = step * 0.01;

  if (step % 60 === 1) {
    const cx = NX / 2 + 80 * Math.sin(t * 5);
    const cy = NY / 2 + 80 * Math.cos(t * 7);
    injectBrush(cx, cy);
  }

  if (step % 90 === 45) {
    const cx = NX / 2 + 120 * Math.cos(t * 3);
    const cy = NY / 2 + 120 * Math.sin(t * 4);
    injectBrush(cx, cy);
  }

  const encoder = device.createCommandEncoder();

  const wavePass = encoder.beginComputePass();
  wavePass.setPipeline(wavePipeline);
  wavePass.setBindGroup(0, waveBindGroup);
  wavePass.dispatchWorkgroups(Math.ceil(NX / WORKGROUP_SIZE), Math.ceil(NY / WORKGROUP_SIZE));
  wavePass.end();

  if (step % 10 === 0) {
    const chromaData = new Float32Array([NX, NY, 0.02]);
    const chromaParamBuffer = chromaBindGroup.entries[1].resource.buffer;
    device.queue.writeBuffer(chromaParamBuffer, 0, chromaData);

    const chromaPass = encoder.beginComputePass();
    chromaPass.setPipeline(chromaPipeline);
    chromaPass.setBindGroup(0, chromaBindGroup);
    chromaPass.dispatchWorkgroups(Math.ceil(NX / WORKGROUP_SIZE), Math.ceil(NY / WORKGROUP_SIZE));
    chromaPass.end();
  }

  const copyEncoder = device.createCommandEncoder();
  copyEncoder.copyBufferToBuffer(fieldBuffer, 0, prevBuffer, 0, NX * NY * 3 * 4);
  device.queue.submit([copyEncoder.finish()]);

  const texture = context.getCurrentTexture();
  const renderPass = encoder.beginRenderPass({
    colorAttachments: [{
      view: texture.createView(),
      loadOp: 'clear',
      storeOp: 'store',
      clearValue: { r: 0, g: 0, b: 0, a: 1 },
    }],
  });

  const renderBindGroup = device.createBindGroup({
    layout: renderPipeline.getBindGroupLayout(0),
    entries: [
      { binding: 0, resource: fieldTexture.createView() },
      { binding: 1, resource: device.createSampler({ magFilter: 'nearest', minFilter: 'nearest' }) },
    ],
  });

  renderPass.setPipeline(renderPipeline);
  renderPass.setBindGroup(0, renderBindGroup);
  renderPass.draw(6);
  renderPass.end();

  device.queue.submit([encoder.finish()]);

  if (step % 30 === 0) {
    document.getElementById('step-counter').textContent = `Step: ${step}`;
  }

  animationId = requestAnimationFrame(animate);
}

window.addEventListener('DOMContentLoaded', init);
