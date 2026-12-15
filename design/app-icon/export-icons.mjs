#!/usr/bin/env node
// Exports the Android launcher icon set and the HTML preview page from the
// generated master image and its transparent cutout.
//
//   node design/app-icon/export-icons.mjs
//
// Options (all optional):
//   --master <file>   master image with its background  (default ime-keycap-icon.jpg)
//   --cutout <file>   transparent cutout                (default ime-keycap-icon-cutout.png)
//   --res <dir>       Android res directory             (default android/app/src/main/res)
//   --out <dir>       folder for icon-512.png           (default this folder)
//   --preview <file>  preview page to write             (default preview.html)
//
// Headless Chrome draws both sources onto <canvas> at every target size and
// returns PNG data URLs; this script writes them to disk. Every output is a
// plain rescale of a source image: nothing is cropped, recoloured or redrawn.

import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const projectRoot = path.resolve(here, '..', '..');

function option(name, fallback) {
  const index = process.argv.indexOf('--' + name);
  return index > -1 && process.argv[index + 1] ? process.argv[index + 1] : fallback;
}

const masterPath = path.resolve(option('master', path.join(here, 'ime-keycap-icon.jpg')));
const cutoutPath = path.resolve(option('cutout', path.join(here, 'ime-keycap-icon-cutout.png')));
const resDir = path.resolve(option('res', path.join(projectRoot, 'android', 'app', 'src', 'main', 'res')));
const outDir = path.resolve(option('out', here));
const previewPath = path.resolve(option('preview', path.join(here, 'preview.html')));
const templatePath = path.join(here, 'preview-template.html');

// The adaptive foreground is the cutout scaled to 66% of the 108dp canvas and
// centred, so the keycap stays inside the 66dp safe zone of every launcher mask.
const FOREGROUND_SCALE = 0.66;
const BACKGROUND_COLOR = '#FFFFFF';

const DENSITIES = [
  ['mdpi', 1],
  ['hdpi', 1.5],
  ['xhdpi', 2],
  ['xxhdpi', 3],
  ['xxxhdpi', 4],
];

const jobs = [];
for (const [name, factor] of DENSITIES) {
  jobs.push({ name: 'mipmap-' + name + '/ic_launcher.png', src: 'master', size: Math.round(48 * factor), scale: 1, target: resDir });
  jobs.push({ name: 'mipmap-' + name + '/ic_launcher_foreground.png', src: 'cutout', size: Math.round(108 * factor), scale: FOREGROUND_SCALE, target: resDir });
}
jobs.push({ name: 'icon-512.png', src: 'master', size: 512, scale: 1, target: outDir });

const sources = {
  master: pathToFileURL(masterPath).href,
  cutout: pathToFileURL(cutoutPath).href,
};

// Runs inside the page. No Node variables are referenced here.
async function pageExport(sources, jobs) {
  const load = (src) => new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = () => reject(new Error('cannot load ' + src));
    img.src = src;
  });

  const render = (img, size, scale) => {
    const draw = Math.round(size * scale);
    let current = document.createElement('canvas');
    current.width = img.naturalWidth;
    current.height = img.naturalHeight;
    current.getContext('2d').drawImage(img, 0, 0);
    // Halve step by step first: one 4096 -> 48 downscale would alias.
    while (current.width / 2 >= draw && current.height / 2 >= draw) {
      const next = document.createElement('canvas');
      next.width = Math.round(current.width / 2);
      next.height = Math.round(current.height / 2);
      const ctx = next.getContext('2d');
      ctx.imageSmoothingEnabled = true;
      ctx.imageSmoothingQuality = 'high';
      ctx.drawImage(current, 0, 0, next.width, next.height);
      current = next;
    }
    const out = document.createElement('canvas');
    out.width = size;
    out.height = size;
    const ctx = out.getContext('2d');
    ctx.imageSmoothingEnabled = true;
    ctx.imageSmoothingQuality = 'high';
    const offset = Math.round((size - draw) / 2);
    ctx.drawImage(current, offset, offset, draw, draw);
    return out.toDataURL('image/png');
  };

  try {
    const images = {};
    for (const [key, src] of Object.entries(sources)) images[key] = await load(src);
    const result = {};
    for (const job of jobs) result[job.name] = render(images[job.src], job.size, job.scale);
    window.__exportResult = result;
  } catch (error) {
    window.__exportError = String(error && error.message ? error.message : error);
  }
}

function launchChrome() {
  const candidates = [
    process.env.CHROME_PATH,
    'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
    'C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/usr/bin/google-chrome',
    '/usr/bin/chromium',
  ].filter(Boolean);
  const chromePath = candidates.find((candidate) => existsSync(candidate));
  if (!chromePath) throw new Error('Chrome not found. Set CHROME_PATH.');

  const profileDir = path.join(tmpdir(), 'ime-icon-export-chrome-profile');
  const proc = spawn(chromePath, [
    '--headless=new',
    '--disable-gpu',
    '--hide-scrollbars',
    '--no-first-run',
    '--no-default-browser-check',
    '--allow-file-access-from-files',
    '--remote-debugging-port=0',
    '--user-data-dir=' + profileDir,
    'about:blank',
  ], { stdio: ['ignore', 'ignore', 'pipe'] });

  const wsUrl = new Promise((resolve, reject) => {
    let log = '';
    const timer = setTimeout(() => reject(new Error('Chrome did not expose DevTools in time:\n' + log)), 30000);
    proc.stderr.on('data', (chunk) => {
      log += chunk;
      const match = log.match(/DevTools listening on (ws:\/\/\S+)/);
      if (match) {
        clearTimeout(timer);
        resolve(match[1]);
      }
    });
    proc.on('exit', (code) => {
      clearTimeout(timer);
      reject(new Error('Chrome exited early with code ' + code + '\n' + log));
    });
  });
  return { proc, wsUrl };
}

function connect(url) {
  const socket = new WebSocket(url);
  let nextId = 0;
  const pending = new Map();
  const ready = new Promise((resolve, reject) => {
    socket.addEventListener('open', () => resolve(), { once: true });
    socket.addEventListener('error', () => reject(new Error('DevTools socket failed')), { once: true });
  });
  socket.addEventListener('message', (event) => {
    const message = JSON.parse(event.data);
    const entry = message.id ? pending.get(message.id) : null;
    if (!entry) return;
    pending.delete(message.id);
    if (message.error) entry.reject(new Error(message.error.message));
    else entry.resolve(message.result);
  });
  const send = (method, params = {}, sessionId) => new Promise((resolve, reject) => {
    const id = ++nextId;
    pending.set(id, { resolve, reject });
    socket.send(JSON.stringify(sessionId ? { id, method, params, sessionId } : { id, method, params }));
  });
  return { ready, send };
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function renderAll() {
  const scratchDir = path.join(tmpdir(), 'ime-icon-export');
  mkdirSync(scratchDir, { recursive: true });
  const pagePath = path.join(scratchDir, 'export.html');
  writeFileSync(pagePath, [
    '<!doctype html><meta charset="utf-8"><title>export</title>',
    '<script>(' + pageExport.toString() + ')(' + JSON.stringify(sources) + ',' + JSON.stringify(jobs.map(({ name, src, size, scale }) => ({ name, src, size, scale }))) + ');</script>',
    '',
  ].join('\n'));

  const { proc, wsUrl } = launchChrome();
  try {
    const cdp = connect(await wsUrl);
    await cdp.ready;
    const { targetInfos } = await cdp.send('Target.getTargets');
    const page = targetInfos.find((target) => target.type === 'page');
    const { sessionId } = await cdp.send('Target.attachToTarget', { targetId: page.targetId, flatten: true });
    await cdp.send('Page.enable', {}, sessionId);
    await cdp.send('Page.navigate', { url: pathToFileURL(pagePath).href }, sessionId);

    const deadline = Date.now() + 120000;
    for (;;) {
      const evaluated = await cdp.send('Runtime.evaluate', {
        expression: 'JSON.stringify({ result: window.__exportResult || null, error: window.__exportError || null })',
        returnByValue: true,
      }, sessionId);
      const state = JSON.parse(evaluated.result.value);
      if (state.error) throw new Error('Export failed in page: ' + state.error);
      if (state.result) return state.result;
      if (Date.now() > deadline) throw new Error('Export timed out');
      await sleep(250);
    }
  } finally {
    proc.kill();
  }
}

function pngSize(buffer) {
  return buffer.readUInt32BE(16) + 'x' + buffer.readUInt32BE(20);
}

function writeFile(target, contents) {
  mkdirSync(path.dirname(target), { recursive: true });
  writeFileSync(target, contents);
  return target;
}

const rendered = await renderAll();
const report = [];
const dataUrls = {};

for (const job of jobs) {
  const dataUrl = rendered[job.name];
  const buffer = Buffer.from(dataUrl.slice(dataUrl.indexOf(',') + 1), 'base64');
  dataUrls[job.name] = dataUrl;
  const target = writeFile(path.join(job.target, job.name), buffer);
  report.push(path.relative(projectRoot, target) + '  ' + pngSize(buffer) + '  ' + buffer.length + ' bytes');
}

const colorXml = '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">' + BACKGROUND_COLOR + '</color>\n</resources>\n';
const adaptiveXml = [
  '<?xml version="1.0" encoding="utf-8"?>',
  '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">',
  '    <background android:drawable="@color/ic_launcher_background" />',
  '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />',
  '</adaptive-icon>',
  '',
].join('\n');
writeFile(path.join(resDir, 'values', 'ic_launcher_background.xml'), colorXml);
writeFile(path.join(resDir, 'mipmap-anydpi-v26', 'ic_launcher.xml'), adaptiveXml);
report.push(path.relative(projectRoot, path.join(resDir, 'values', 'ic_launcher_background.xml')));
report.push(path.relative(projectRoot, path.join(resDir, 'mipmap-anydpi-v26', 'ic_launcher.xml')));

const placeholders = {
  ICON_512: 'icon-512.png',
  FOREGROUND_432: 'mipmap-xxxhdpi/ic_launcher_foreground.png',
  LEGACY_192: 'mipmap-xxxhdpi/ic_launcher.png',
  LEGACY_144: 'mipmap-xxhdpi/ic_launcher.png',
  LEGACY_96: 'mipmap-xhdpi/ic_launcher.png',
  LEGACY_72: 'mipmap-hdpi/ic_launcher.png',
  LEGACY_48: 'mipmap-mdpi/ic_launcher.png',
};
let html = readFileSync(templatePath, 'utf8');
for (const [key, jobName] of Object.entries(placeholders)) {
  const token = '{{' + key + '}}';
  if (!html.includes(token)) throw new Error('Template is missing ' + token);
  html = html.replaceAll(token, () => dataUrls[jobName]);
}
writeFile(previewPath, html);
report.push(path.relative(projectRoot, previewPath) + '  ' + Buffer.byteLength(html) + ' bytes');

console.log(report.join('\n'));
