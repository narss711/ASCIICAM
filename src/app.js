const fileInput = document.querySelector("#fileInput");
const sourceVideo = document.querySelector("#sourceVideo");
const outputCanvas = document.querySelector("#outputCanvas");
const dropZone = document.querySelector("#dropZone");
const sourceStatus = document.querySelector("#sourceStatus");
const uploadButton = document.querySelector("#uploadButton");
const cameraButton = document.querySelector("#cameraButton");
const playButton = document.querySelector("#playButton");
const exportButton = document.querySelector("#exportButton");
const recordButton = document.querySelector("#recordButton");
const recordLabel = document.querySelector("#recordLabel");
const styleGrid = document.querySelector("#styleGrid");
const styleReadout = document.querySelector("#styleReadout");
const fpsReadout = document.querySelector("#fpsReadout");
const recordTime = document.querySelector("#recordTime");
const resetButton = document.querySelector("#resetButton");
const colorToggle = document.querySelector("#colorToggle");
const cellSize = document.querySelector("#cellSize");
const contrastControl = document.querySelector("#contrastControl");
const brightnessControl = document.querySelector("#brightnessControl");
const ditherControl = document.querySelector("#ditherControl");
const saturationControl = document.querySelector("#saturationControl");
const cellValue = document.querySelector("#cellValue");
const contrastValue = document.querySelector("#contrastValue");
const brightnessValue = document.querySelector("#brightnessValue");
const ditherValue = document.querySelector("#ditherValue");
const saturationValue = document.querySelector("#saturationValue");
const toast = document.querySelector("#toast");

const ctx = outputCanvas.getContext("2d", { alpha: false });
const sampleCanvas = document.createElement("canvas");
const sampleCtx = sampleCanvas.getContext("2d", { willReadFrequently: true });

const DENSITY = " .'`^\",:;Il!i><~+_-?][}{1)(|\\/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$";
const BLOCKS = "  ░▒▓█";
const BRAILLE_BASE = 0x2800;
const TARGET_FPS = 24;
const DEFAULT_WIDTH = 1280;
const DEFAULT_HEIGHT = 820;
const BAYER_4 = [
  [0, 8, 2, 10],
  [12, 4, 14, 6],
  [3, 11, 1, 9],
  [15, 7, 13, 5],
];

const styles = [
  { id: "characters", name: "Characters" },
  { id: "dither", name: "Dither" },
  { id: "block", name: "Block" },
  { id: "dots", name: "Dots" },
  { id: "mixed", name: "Mixed" },
  { id: "pixel", name: "Pixel Art" },
  { id: "mosaic", name: "Mosaic" },
  { id: "lego", name: "LEGO" },
  { id: "cross", name: "Cross" },
  { id: "diamond", name: "Diamond" },
  { id: "lines", name: "Lines" },
  { id: "diagonal", name: "Diagonal" },
  { id: "braille", name: "Braille" },
  { id: "voxel", name: "Voxel" },
  { id: "disco", name: "Disco" },
];

const styleRenderers = {
  characters: renderCharacters,
  dither: renderDither,
  block: renderBlock,
  dots: renderDots,
  mixed: renderMixed,
  pixel: renderPixel,
  mosaic: renderMosaic,
  lego: renderLego,
  cross: renderCross,
  diamond: renderDiamond,
  lines: renderLines,
  diagonal: renderDiagonal,
  braille: renderBraille,
  voxel: renderVoxel,
  disco: renderDisco,
};

const state = {
  source: null,
  sourceKind: "empty",
  objectUrl: "",
  stream: null,
  styleId: "characters",
  dpr: 1,
  raf: 0,
  lastFrameAt: 0,
  fpsFrames: 0,
  fpsStartedAt: performance.now(),
  recorder: null,
  recordedChunks: [],
  recordStartedAt: 0,
  recordTimer: 0,
  canvasStream: null,
  mimeType: "",
};

function boot() {
  renderStyleGrid();
  bindControls();
  updateOutputLabels();
  resizeCanvas();
  renderEmpty();
  window.addEventListener("resize", resizeCanvas);

  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("./sw.js").catch(() => {});
  }
}

function bindControls() {
  uploadButton.addEventListener("click", () => fileInput.click());
  cameraButton.addEventListener("click", startCamera);
  playButton.addEventListener("click", togglePlayback);
  exportButton.addEventListener("click", exportPng);
  recordButton.addEventListener("click", toggleRecording);
  resetButton.addEventListener("click", resetControls);
  fileInput.addEventListener("change", () => {
    const file = fileInput.files?.[0];
    if (file) {
      loadFile(file);
    }
    fileInput.value = "";
  });

  [cellSize, contrastControl, brightnessControl, ditherControl, saturationControl, colorToggle].forEach((input) => {
    input.addEventListener("input", () => {
      updateOutputLabels();
      scheduleRender(true);
    });
  });

  ["dragenter", "dragover"].forEach((eventName) => {
    window.addEventListener(eventName, (event) => {
      event.preventDefault();
      dropZone.classList.add("dragging");
    });
  });

  ["dragleave", "drop"].forEach((eventName) => {
    window.addEventListener(eventName, (event) => {
      event.preventDefault();
      if (eventName === "drop") {
        const file = event.dataTransfer?.files?.[0];
        if (file) {
          loadFile(file);
        }
      }
      dropZone.classList.remove("dragging");
    });
  });

  window.addEventListener("paste", (event) => {
    const file = [...(event.clipboardData?.files || [])].find((item) => /^image\/|^video\//.test(item.type));
    if (file) {
      loadFile(file);
    }
  });
}

function renderStyleGrid() {
  styleGrid.innerHTML = "";
  styles.forEach((style) => {
    const button = document.createElement("button");
    button.className = "style-option";
    button.type = "button";
    button.textContent = style.name;
    button.setAttribute("role", "option");
    button.setAttribute("aria-selected", String(style.id === state.styleId));
    button.addEventListener("click", () => setStyle(style.id));
    styleGrid.append(button);
  });
}

function setStyle(styleId) {
  state.styleId = styleId;
  const style = styles.find((item) => item.id === styleId);
  styleReadout.textContent = style?.name || "Characters";
  [...styleGrid.children].forEach((button, index) => {
    const active = styles[index].id === styleId;
    button.classList.toggle("active", active);
    button.setAttribute("aria-selected", String(active));
  });
  scheduleRender(true);
}

function resetControls() {
  colorToggle.checked = true;
  cellSize.value = 12;
  contrastControl.value = 118;
  brightnessControl.value = 0;
  ditherControl.value = 64;
  saturationControl.value = 118;
  updateOutputLabels();
  scheduleRender(true);
}

function updateOutputLabels() {
  cellValue.textContent = cellSize.value;
  contrastValue.textContent = contrastControl.value;
  brightnessValue.textContent = brightnessControl.value;
  ditherValue.textContent = ditherControl.value;
  saturationValue.textContent = saturationControl.value;
}

async function loadFile(file) {
  cleanupSource();
  const objectUrl = URL.createObjectURL(file);
  state.objectUrl = objectUrl;

  if (file.type.startsWith("video/")) {
    await loadVideo(objectUrl, file.name);
    return;
  }

  await loadImage(objectUrl, file.name);
}

function loadImage(url, name) {
  return new Promise((resolve, reject) => {
    const image = new Image();
    image.onload = () => {
      state.source = image;
      state.sourceKind = "image";
      sourceStatus.textContent = name ? `IMAGE: ${clipName(name)}` : "IMAGE READY";
      dropZone.classList.add("hidden");
      playButton.disabled = true;
      exportButton.disabled = false;
      recordButton.disabled = false;
      scheduleRender(true);
      resolve();
    };
    image.onerror = () => {
      showToast("IMAGE LOAD FAILED");
      reject(new Error("Image load failed"));
    };
    image.src = url;
  });
}

function loadVideo(url, name) {
  return new Promise((resolve, reject) => {
    sourceVideo.srcObject = null;
    sourceVideo.src = url;
    sourceVideo.muted = true;
    sourceVideo.loop = true;
    sourceVideo.playsInline = true;
    sourceVideo.onloadedmetadata = async () => {
      state.source = sourceVideo;
      state.sourceKind = "video";
      sourceStatus.textContent = name ? `VIDEO: ${clipName(name)}` : "VIDEO READY";
      dropZone.classList.add("hidden");
      playButton.disabled = false;
      exportButton.disabled = false;
      recordButton.disabled = false;
      try {
        await sourceVideo.play();
        playButton.textContent = "Pause";
      } catch {
        playButton.textContent = "Play";
      }
      scheduleRender(true);
      resolve();
    };
    sourceVideo.onerror = () => {
      showToast("VIDEO LOAD FAILED");
      reject(new Error("Video load failed"));
    };
  });
}

async function startCamera() {
  cleanupSource();
  sourceStatus.textContent = "REQUESTING CAMERA";
  try {
    state.stream = await navigator.mediaDevices.getUserMedia({
      audio: false,
      video: {
        facingMode: "environment",
        width: { ideal: 1280 },
        height: { ideal: 720 },
        frameRate: { ideal: 30, max: 60 },
      },
    });
    sourceVideo.srcObject = state.stream;
    sourceVideo.muted = true;
    sourceVideo.playsInline = true;
    await sourceVideo.play();
    state.source = sourceVideo;
    state.sourceKind = "camera";
    sourceStatus.textContent = "CAMERA LIVE";
    dropZone.classList.add("hidden");
    playButton.disabled = true;
    exportButton.disabled = false;
    recordButton.disabled = false;
    scheduleRender(true);
  } catch (error) {
    sourceStatus.textContent = "CAMERA OFFLINE";
    dropZone.classList.remove("hidden");
    renderEmpty();
    showToast(getCameraErrorMessage(error));
  }
}

function cleanupSource() {
  cancelAnimationFrame(state.raf);
  state.raf = 0;
  stopRecording(true);

  if (state.stream) {
    state.stream.getTracks().forEach((track) => track.stop());
    state.stream = null;
  }

  if (state.objectUrl) {
    URL.revokeObjectURL(state.objectUrl);
    state.objectUrl = "";
  }

  sourceVideo.pause();
  sourceVideo.removeAttribute("src");
  sourceVideo.srcObject = null;
  sourceVideo.load();
  state.source = null;
  state.sourceKind = "empty";
}

function togglePlayback() {
  if (state.sourceKind !== "video") {
    return;
  }

  if (sourceVideo.paused) {
    sourceVideo.play().then(() => {
      playButton.textContent = "Pause";
      scheduleRender(true);
    });
  } else {
    sourceVideo.pause();
    playButton.textContent = "Play";
    scheduleRender(true);
  }
}

function resizeCanvas() {
  const rect = outputCanvas.getBoundingClientRect();
  const width = Math.max(1, rect.width || DEFAULT_WIDTH);
  const height = Math.max(1, rect.height || DEFAULT_HEIGHT);
  state.dpr = Math.min(window.devicePixelRatio || 1, 2);
  const nextWidth = Math.floor(width * state.dpr);
  const nextHeight = Math.floor(height * state.dpr);

  if (outputCanvas.width !== nextWidth || outputCanvas.height !== nextHeight) {
    outputCanvas.width = nextWidth;
    outputCanvas.height = nextHeight;
    scheduleRender(true);
  }
}

function scheduleRender(force = false) {
  if (force) {
    state.lastFrameAt = 0;
  }
  if (!state.raf) {
    state.raf = requestAnimationFrame(renderLoop);
  }
}

function renderLoop(timestamp) {
  state.raf = 0;

  if (!state.source) {
    renderEmpty();
    return;
  }

  const interval = 1000 / TARGET_FPS;
  if (timestamp - state.lastFrameAt < interval && isMovingSource()) {
    scheduleRender();
    return;
  }

  state.lastFrameAt = timestamp;
  renderFrame(timestamp);
  updateFps(timestamp);

  if (isMovingSource() || state.recorder || state.styleId === "disco") {
    scheduleRender();
  }
}

function renderFrame(timestamp) {
  const width = outputCanvas.width || DEFAULT_WIDTH;
  const height = outputCanvas.height || DEFAULT_HEIGHT;
  const sourceSize = getSourceSize();

  if (!sourceSize.width || !sourceSize.height) {
    renderEmpty();
    return;
  }

  const cell = Math.max(4, Number(cellSize.value) * state.dpr);
  const cols = Math.max(8, Math.floor(width / cell));
  const rows = Math.max(8, Math.floor(height / cell));
  const crop = coverCrop(sourceSize.width, sourceSize.height, cols, rows);

  sampleCanvas.width = cols;
  sampleCanvas.height = rows;
  sampleCtx.clearRect(0, 0, cols, rows);
  sampleCtx.drawImage(state.source, crop.sx, crop.sy, crop.sw, crop.sh, 0, 0, cols, rows);

  const pixels = sampleCtx.getImageData(0, 0, cols, rows).data;
  const frame = {
    timestamp,
    width,
    height,
    cell,
    cols,
    rows,
    pixels,
    contrast: Number(contrastControl.value) / 100,
    brightness: Number(brightnessControl.value) / 100,
    dither: Number(ditherControl.value) / 100,
    saturation: Number(saturationControl.value) / 100,
    color: colorToggle.checked,
  };

  ctx.fillStyle = "#050504";
  ctx.fillRect(0, 0, width, height);
  styleRenderers[state.styleId](frame);
  drawPostFx(frame);
}

function renderCharacters(frame) {
  ctx.textAlign = "left";
  ctx.textBaseline = "top";
  ctx.font = `${Math.round(frame.cell * 1.08)}px "Courier New", Courier, monospace`;
  ctx.shadowColor = "rgba(255, 190, 77, 0.42)";
  ctx.shadowBlur = Math.max(2, frame.cell * 0.18);

  forEachCell(frame, (sample) => {
    const char = DENSITY[Math.floor(sample.luma * (DENSITY.length - 1))];
    ctx.fillStyle = ink(sample);
    ctx.fillText(char, sample.x, sample.y - frame.cell * 0.06);
  });

  ctx.shadowBlur = 0;
}

function renderDither(frame) {
  forEachCell(frame, (sample) => {
    const threshold = (BAYER_4[sample.row % 4][sample.col % 4] + 0.5) / 16;
    const value = sample.luma + (threshold - 0.5) * frame.dither;
    if (value > 0.46) {
      ctx.fillStyle = ink(sample, value > 0.72 ? 1 : 0.74);
      ctx.fillRect(sample.x, sample.y, frame.cell + 0.4, frame.cell + 0.4);
    }
  });
}

function renderBlock(frame) {
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.font = `${Math.round(frame.cell * 1.18)}px "Courier New", Courier, monospace`;

  forEachCell(frame, (sample) => {
    const char = BLOCKS[Math.floor(sample.luma * (BLOCKS.length - 1))];
    if (char.trim()) {
      ctx.fillStyle = ink(sample);
      ctx.fillText(char, sample.cx, sample.cy);
    }
  });
}

function renderDots(frame) {
  forEachCell(frame, (sample) => {
    const radius = frame.cell * (0.08 + sample.luma * 0.42);
    ctx.fillStyle = ink(sample);
    ctx.beginPath();
    ctx.arc(sample.cx, sample.cy, radius, 0, Math.PI * 2);
    ctx.fill();
  });
}

function renderMixed(frame) {
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.font = `${Math.round(frame.cell * 0.9)}px "Courier New", Courier, monospace`;

  forEachCell(frame, (sample) => {
    ctx.strokeStyle = ink(sample);
    ctx.fillStyle = ink(sample);
    const selector = (sample.col + sample.row * 2) % 3;
    if (selector === 0) {
      const char = DENSITY[Math.floor(sample.luma * (DENSITY.length - 1))];
      ctx.fillText(char, sample.cx, sample.cy);
    } else if (selector === 1) {
      ctx.lineWidth = Math.max(1, frame.cell * 0.13 * sample.luma);
      ctx.beginPath();
      ctx.moveTo(sample.x + frame.cell * 0.18, sample.cy);
      ctx.lineTo(sample.x + frame.cell * 0.82, sample.cy);
      ctx.stroke();
    } else {
      ctx.beginPath();
      ctx.arc(sample.cx, sample.cy, frame.cell * 0.36 * sample.luma, 0, Math.PI * 2);
      ctx.fill();
    }
  });
}

function renderPixel(frame) {
  forEachCell(frame, (sample) => {
    ctx.fillStyle = quantizedColor(sample);
    ctx.fillRect(sample.x, sample.y, frame.cell + 0.6, frame.cell + 0.6);
  });
}

function renderMosaic(frame) {
  forEachCell(frame, (sample) => {
    const pad = frame.cell * 0.08;
    ctx.fillStyle = ink(sample);
    roundedRect(sample.x + pad, sample.y + pad, frame.cell - pad * 2, frame.cell - pad * 2, frame.cell * 0.12);
    ctx.fill();
  });
}

function renderLego(frame) {
  forEachCell(frame, (sample) => {
    const pad = frame.cell * 0.08;
    const radius = frame.cell * 0.23;
    ctx.fillStyle = shade(ink(sample), 0.78);
    roundedRect(sample.x + pad, sample.y + pad, frame.cell - pad * 2, frame.cell - pad * 2, frame.cell * 0.12);
    ctx.fill();
    ctx.fillStyle = ink(sample);
    ctx.beginPath();
    ctx.arc(sample.cx, sample.cy, radius, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = "rgba(255,255,255,0.18)";
    ctx.lineWidth = Math.max(1, frame.cell * 0.04);
    ctx.stroke();
  });
}

function renderCross(frame) {
  forEachCell(frame, (sample) => {
    const len = frame.cell * (0.14 + sample.luma * 0.38);
    ctx.strokeStyle = ink(sample);
    ctx.lineWidth = Math.max(1, frame.cell * 0.11);
    ctx.beginPath();
    ctx.moveTo(sample.cx - len, sample.cy);
    ctx.lineTo(sample.cx + len, sample.cy);
    ctx.moveTo(sample.cx, sample.cy - len);
    ctx.lineTo(sample.cx, sample.cy + len);
    ctx.stroke();
  });
}

function renderDiamond(frame) {
  forEachCell(frame, (sample) => {
    const len = frame.cell * (0.12 + sample.luma * 0.42);
    ctx.fillStyle = ink(sample);
    ctx.beginPath();
    ctx.moveTo(sample.cx, sample.cy - len);
    ctx.lineTo(sample.cx + len, sample.cy);
    ctx.lineTo(sample.cx, sample.cy + len);
    ctx.lineTo(sample.cx - len, sample.cy);
    ctx.closePath();
    ctx.fill();
  });
}

function renderLines(frame) {
  forEachCell(frame, (sample) => {
    const count = Math.max(1, Math.round(1 + sample.luma * 4));
    ctx.strokeStyle = ink(sample);
    ctx.lineWidth = Math.max(1, frame.cell * 0.045);
    for (let i = 0; i < count; i += 1) {
      const y = sample.y + ((i + 1) / (count + 1)) * frame.cell;
      ctx.beginPath();
      ctx.moveTo(sample.x + frame.cell * 0.15, y);
      ctx.lineTo(sample.x + frame.cell * 0.85, y);
      ctx.stroke();
    }
  });
}

function renderDiagonal(frame) {
  forEachCell(frame, (sample) => {
    const count = sample.luma > 0.68 ? 3 : sample.luma > 0.38 ? 2 : 1;
    ctx.strokeStyle = ink(sample);
    ctx.lineWidth = Math.max(1, frame.cell * 0.055);
    for (let i = 0; i < count; i += 1) {
      const offset = (i - 1) * frame.cell * 0.26;
      ctx.beginPath();
      ctx.moveTo(sample.x + frame.cell * 0.12 + offset, sample.y + frame.cell * 0.82);
      ctx.lineTo(sample.x + frame.cell * 0.82 + offset, sample.y + frame.cell * 0.12);
      ctx.stroke();
    }
  });
}

function renderBraille(frame) {
  const block = 2;
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.font = `${Math.round(frame.cell * block * 0.95)}px "Courier New", Courier, monospace`;

  for (let row = 0; row < frame.rows - 3; row += 4) {
    for (let col = 0; col < frame.cols - 1; col += 2) {
      let bits = 0;
      const samples = [];
      const map = [
        [0, 0, 0x01],
        [0, 1, 0x02],
        [0, 2, 0x04],
        [1, 0, 0x08],
        [1, 1, 0x10],
        [1, 2, 0x20],
        [0, 3, 0x40],
        [1, 3, 0x80],
      ];
      map.forEach(([dx, dy, bit]) => {
        const sample = getSample(frame, col + dx, row + dy);
        samples.push(sample);
        if (sample.luma > 0.33) {
          bits |= bit;
        }
      });
      const avg = averageSamples(samples);
      ctx.fillStyle = ink(avg);
      ctx.fillText(String.fromCharCode(BRAILLE_BASE + bits), (col + 1) * frame.cell, (row + 2) * frame.cell);
    }
  }
}

function renderVoxel(frame) {
  const depth = frame.cell * 0.22;
  forEachCell(frame, (sample) => {
    const size = frame.cell * (0.28 + sample.luma * 0.58);
    const x = sample.cx - size / 2;
    const y = sample.cy - size / 2;
    ctx.fillStyle = shade(ink(sample), 0.58);
    polygon([
      [x + depth, y - depth],
      [x + size + depth, y - depth],
      [x + size, y],
      [x, y],
    ]);
    ctx.fill();
    ctx.fillStyle = shade(ink(sample), 0.74);
    polygon([
      [x + size, y],
      [x + size + depth, y - depth],
      [x + size + depth, y + size - depth],
      [x + size, y + size],
    ]);
    ctx.fill();
    ctx.fillStyle = ink(sample);
    ctx.fillRect(x, y, size, size);
  });
}

function renderDisco(frame) {
  forEachCell(frame, (sample) => {
    const hue = (sample.col * 19 + sample.row * 31 + frame.timestamp * 0.045) % 360;
    const light = 24 + sample.luma * 52;
    const radius = frame.cell * (0.12 + sample.luma * 0.42);
    ctx.fillStyle = `hsl(${hue} 96% ${light}%)`;
    ctx.beginPath();
    ctx.arc(sample.cx, sample.cy, radius, 0, Math.PI * 2);
    ctx.fill();
  });
}

function forEachCell(frame, callback) {
  for (let row = 0; row < frame.rows; row += 1) {
    for (let col = 0; col < frame.cols; col += 1) {
      callback(getSample(frame, col, row));
    }
  }
}

function getSample(frame, col, row) {
  const index = (row * frame.cols + col) * 4;
  const color = adjustColor(
    frame.pixels[index],
    frame.pixels[index + 1],
    frame.pixels[index + 2],
    frame.contrast,
    frame.brightness,
    frame.saturation,
  );
  const luma = clamp((0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b) / 255, 0, 1);
  return {
    col,
    row,
    x: col * frame.cell,
    y: row * frame.cell,
    cx: col * frame.cell + frame.cell / 2,
    cy: row * frame.cell + frame.cell / 2,
    luma,
    r: color.r,
    g: color.g,
    b: color.b,
    color: frame.color,
  };
}

function adjustColor(r, g, b, contrast, brightness, saturation) {
  const gray = r * 0.299 + g * 0.587 + b * 0.114;
  r = gray + (r - gray) * saturation;
  g = gray + (g - gray) * saturation;
  b = gray + (b - gray) * saturation;
  r = (r - 128) * contrast + 128 + brightness * 255;
  g = (g - 128) * contrast + 128 + brightness * 255;
  b = (b - 128) * contrast + 128 + brightness * 255;
  return {
    r: Math.round(clamp(r, 0, 255)),
    g: Math.round(clamp(g, 0, 255)),
    b: Math.round(clamp(b, 0, 255)),
  };
}

function ink(sample, alpha = 1) {
  if (sample.color) {
    return `rgba(${sample.r}, ${sample.g}, ${sample.b}, ${alpha})`;
  }
  const warm = Math.round(126 + sample.luma * 129);
  const green = Math.round(80 + sample.luma * 146);
  const blue = Math.round(26 + sample.luma * 80);
  return `rgba(${warm}, ${green}, ${blue}, ${alpha})`;
}

function quantizedColor(sample) {
  const levels = [22, 76, 138, 204, 246];
  const snap = (value) => levels.reduce((best, next) => (Math.abs(next - value) < Math.abs(best - value) ? next : best));
  if (sample.color) {
    return `rgb(${snap(sample.r)}, ${snap(sample.g)}, ${snap(sample.b)})`;
  }
  return ink(sample);
}

function shade(color, multiplier) {
  const values = color.match(/[\d.]+/g)?.slice(0, 3).map(Number);
  if (!values) {
    return color;
  }
  return `rgb(${Math.round(values[0] * multiplier)}, ${Math.round(values[1] * multiplier)}, ${Math.round(values[2] * multiplier)})`;
}

function averageSamples(samples) {
  const total = samples.reduce(
    (sum, sample) => ({
      r: sum.r + sample.r,
      g: sum.g + sample.g,
      b: sum.b + sample.b,
      luma: sum.luma + sample.luma,
      color: sample.color,
    }),
    { r: 0, g: 0, b: 0, luma: 0, color: samples[0]?.color ?? true },
  );
  return {
    r: Math.round(total.r / samples.length),
    g: Math.round(total.g / samples.length),
    b: Math.round(total.b / samples.length),
    luma: total.luma / samples.length,
    color: total.color,
  };
}

function drawPostFx(frame) {
  const width = frame.width;
  const height = frame.height;
  const gradient = ctx.createRadialGradient(width / 2, height / 2, height * 0.2, width / 2, height / 2, height * 0.72);
  gradient.addColorStop(0, "rgba(0,0,0,0)");
  gradient.addColorStop(1, "rgba(0,0,0,0.54)");
  ctx.fillStyle = gradient;
  ctx.fillRect(0, 0, width, height);

  ctx.fillStyle = "rgba(255,255,255,0.035)";
  for (let y = 0; y < height; y += 4 * state.dpr) {
    ctx.fillRect(0, y, width, Math.max(1, state.dpr));
  }
}

function renderEmpty() {
  const width = outputCanvas.width || DEFAULT_WIDTH;
  const height = outputCanvas.height || DEFAULT_HEIGHT;
  ctx.fillStyle = "#050504";
  ctx.fillRect(0, 0, width, height);
  ctx.fillStyle = "#f4dfad";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.font = `${Math.max(22, width * 0.035)}px "Courier New", Courier, monospace`;
  ctx.fillText("ASCII CAM", width / 2, height / 2);
}

function coverCrop(sourceWidth, sourceHeight, targetWidth, targetHeight) {
  const sourceRatio = sourceWidth / sourceHeight;
  const targetRatio = targetWidth / targetHeight;
  if (sourceRatio > targetRatio) {
    const sw = sourceHeight * targetRatio;
    return { sx: (sourceWidth - sw) / 2, sy: 0, sw, sh: sourceHeight };
  }
  const sh = sourceWidth / targetRatio;
  return { sx: 0, sy: (sourceHeight - sh) / 2, sw: sourceWidth, sh };
}

function getSourceSize() {
  if (state.sourceKind === "image") {
    return { width: state.source.naturalWidth, height: state.source.naturalHeight };
  }
  return { width: sourceVideo.videoWidth, height: sourceVideo.videoHeight };
}

function isMovingSource() {
  return state.sourceKind === "camera" || (state.sourceKind === "video" && !sourceVideo.paused && !sourceVideo.ended);
}

function roundedRect(x, y, width, height, radius) {
  ctx.beginPath();
  ctx.moveTo(x + radius, y);
  ctx.arcTo(x + width, y, x + width, y + height, radius);
  ctx.arcTo(x + width, y + height, x, y + height, radius);
  ctx.arcTo(x, y + height, x, y, radius);
  ctx.arcTo(x, y, x + width, y, radius);
  ctx.closePath();
}

function polygon(points) {
  ctx.beginPath();
  points.forEach(([x, y], index) => {
    if (index === 0) {
      ctx.moveTo(x, y);
    } else {
      ctx.lineTo(x, y);
    }
  });
  ctx.closePath();
}

function updateFps(timestamp) {
  state.fpsFrames += 1;
  if (timestamp - state.fpsStartedAt >= 1000) {
    fpsReadout.textContent = `${String(state.fpsFrames).padStart(2, "0")} fps`;
    state.fpsFrames = 0;
    state.fpsStartedAt = timestamp;
  }
}

async function exportPng() {
  if (!state.source) {
    return;
  }
  scheduleRender(true);
  await waitFrame();
  outputCanvas.toBlob((blob) => {
    if (blob) {
      saveBlob(blob, `ascii-cam-${Date.now()}.png`);
    }
  }, "image/png");
}

function toggleRecording() {
  if (state.recorder) {
    stopRecording();
  } else {
    startRecording();
  }
}

function startRecording() {
  if (!state.source || !("MediaRecorder" in window) || typeof outputCanvas.captureStream !== "function") {
    showToast("RECORDING IS NOT SUPPORTED HERE");
    return;
  }

  const mimeType = preferredVideoMimeType();
  state.mimeType = mimeType;
  state.recordedChunks = [];
  state.canvasStream = outputCanvas.captureStream(TARGET_FPS);
  state.recorder = new MediaRecorder(state.canvasStream, mimeType ? { mimeType } : undefined);
  state.recorder.addEventListener("dataavailable", (event) => {
    if (event.data.size > 0) {
      state.recordedChunks.push(event.data);
    }
  });
  state.recorder.addEventListener("stop", saveRecording);
  state.recorder.start(250);
  state.recordStartedAt = Date.now();
  state.recordTimer = window.setInterval(updateRecordTime, 250);
  recordButton.classList.add("recording");
  recordLabel.textContent = "Stop";
  sourceStatus.textContent = "RECORDING";
  scheduleRender(true);
}

function stopRecording(silent = false) {
  if (state.recorder && state.recorder.state !== "inactive") {
    state.recorder.stop();
  }

  if (state.canvasStream) {
    state.canvasStream.getTracks().forEach((track) => track.stop());
    state.canvasStream = null;
  }

  window.clearInterval(state.recordTimer);
  state.recordTimer = 0;
  recordButton.classList.remove("recording");
  recordLabel.textContent = "Record";
  recordTime.textContent = "00:00";
  if (!silent && state.source) {
    sourceStatus.textContent = state.sourceKind === "camera" ? "CAMERA LIVE" : state.sourceKind.toUpperCase();
  }
  state.recorder = null;
}

function saveRecording() {
  if (!state.recordedChunks.length) {
    return;
  }

  const extension = state.mimeType.includes("mp4") ? "mp4" : "webm";
  const blob = new Blob(state.recordedChunks, { type: state.mimeType || "video/webm" });
  state.recordedChunks = [];
  saveBlob(blob, `ascii-cam-${Date.now()}.${extension}`);
}

function updateRecordTime() {
  const elapsed = Math.floor((Date.now() - state.recordStartedAt) / 1000);
  recordTime.textContent = `${String(Math.floor(elapsed / 60)).padStart(2, "0")}:${String(elapsed % 60).padStart(2, "0")}`;
}

function preferredVideoMimeType() {
  const candidates = ["video/mp4;codecs=h264", "video/webm;codecs=vp9", "video/webm;codecs=vp8", "video/webm"];
  return candidates.find((candidate) => MediaRecorder.isTypeSupported(candidate)) || "";
}

async function saveBlob(blob, filename) {
  const nativeSaved = await saveNative(blob, filename);
  if (nativeSaved) {
    return;
  }

  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = filename;
  document.body.append(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
  showToast(`SAVED ${filename.toUpperCase()}`);
}

async function saveNative(blob, filename) {
  const capacitor = window.Capacitor;
  if (!capacitor?.isNativePlatform?.()) {
    return false;
  }

  try {
    const Filesystem = capacitor.Plugins?.Filesystem;
    const Share = capacitor.Plugins?.Share;
    const Directory = capacitor.FilesystemDirectory || { Documents: "DOCUMENTS" };
    if (!Filesystem || !Share) {
      return false;
    }
    const base64 = await blobToBase64(blob);
    const result = await Filesystem.writeFile({
      path: filename,
      data: base64,
      directory: Directory.Documents,
    });
    await Share.share({ title: "ASCII CAM", url: result.uri });
    showToast(`SAVED ${filename.toUpperCase()}`);
    return true;
  } catch {
    return false;
  }
}

function blobToBase64(blob) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onloadend = () => resolve(String(reader.result).split(",")[1]);
    reader.onerror = reject;
    reader.readAsDataURL(blob);
  });
}

function waitFrame() {
  return new Promise((resolve) => requestAnimationFrame(resolve));
}

function clipName(name) {
  return name.length > 18 ? `${name.slice(0, 8)}...${name.slice(-7)}` : name;
}

function getCameraErrorMessage(error) {
  if (error?.name === "NotAllowedError") {
    return "CAMERA PERMISSION DENIED";
  }
  if (error?.name === "NotFoundError") {
    return "NO CAMERA FOUND";
  }
  return "CAMERA START FAILED";
}

function showToast(message) {
  toast.textContent = message;
  toast.classList.add("visible");
  window.clearTimeout(showToast.timer);
  showToast.timer = window.setTimeout(() => toast.classList.remove("visible"), 2200);
}

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

boot();
