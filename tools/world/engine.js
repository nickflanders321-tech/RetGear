// Draws the game's world (tools/world/world.py) as a painted picture: terrain, buildings, trees, water, a sky, soft shadows,
// haze, and a brush pass. WebGL2. Jobs come from serve.py; each is a scene spec (see README.md).
"use strict";
const cv = document.getElementById("c");
const gl = cv.getContext("webgl2", { antialias: false, alpha: false, preserveDrawingBuffer: true, powerPreference: "high-performance" });
const S3 = gl.getExtension("WEBGL_compressed_texture_s3tc"), S3S = gl.getExtension("WEBGL_compressed_texture_s3tc_srgb");
const ANI = gl.getExtension("EXT_texture_filter_anisotropic"); gl.getExtension("EXT_color_buffer_float"); gl.getExtension("OES_texture_float_linear");
const log = m => fetch("/log", { method: "POST", body: String(m) }).catch(() => 0);
window.onerror = (m, s, l) => log(m + " @" + l);
const C0 = 17066 + 2 / 3, TILE = 1600 / 3, CHUNK = 100 / 3;

// ------------------------------------------------------------------ maths (column major)
const V = { sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], mul: (a, s) => [a[0] * s, a[1] * s, a[2] * s],
  dot: (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
  len: a => Math.hypot(a[0], a[1], a[2]), norm: a => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; } };
function mmul(a, b) { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) { let s = 0; for (let k = 0; k < 4; k++) s += a[k * 4 + r] * b[c * 4 + k]; o[c * 4 + r] = s; } return o; }
function lookAt(e, t, up) { const f = V.norm(V.sub(t, e)); let s = V.norm(V.cross(f, up)); const u = V.cross(s, f); return new Float32Array([s[0], u[0], -f[0], 0, s[1], u[1], -f[1], 0, s[2], u[2], -f[2], 0, -V.dot(s, e), -V.dot(u, e), V.dot(f, e), 1]); }
function persp(fy, asp, n, f) { const t = 1 / Math.tan(fy / 2); return new Float32Array([t / asp, 0, 0, 0, 0, t, 0, 0, 0, 0, (f + n) / (n - f), -1, 0, 0, 2 * f * n / (n - f), 0]); }
function ortho(l, r, b, t, n, f) { return new Float32Array([2 / (r - l), 0, 0, 0, 0, 2 / (t - b), 0, 0, 0, 0, -2 / (f - n), 0, -(r + l) / (r - l), -(t + b) / (t - b), -(f + n) / (f - n), 1]); }
function inv(m) { const a = Array.from(m), o = new Float32Array(16), M = []; for (let r = 0; r < 4; r++) { M.push([]); for (let c = 0; c < 4; c++) M[r][c] = a[c * 4 + r]; for (let c = 0; c < 4; c++) M[r][4 + c] = r == c ? 1 : 0; }
  for (let i = 0; i < 4; i++) { let p = i; for (let r = i; r < 4; r++) if (Math.abs(M[r][i]) > Math.abs(M[p][i])) p = r; [M[i], M[p]] = [M[p], M[i]]; const d = M[i][i]; for (let c = 0; c < 8; c++) M[i][c] /= d; for (let r = 0; r < 4; r++) if (r != i) { const q = M[r][i]; for (let c = 0; c < 8; c++) M[r][c] -= q * M[i][c]; } }
  for (let r = 0; r < 4; r++) for (let c = 0; c < 4; c++) o[c * 4 + r] = M[r][4 + c]; return o; }
const xf = (m, p) => [m[0] * p[0] + m[4] * p[1] + m[8] * p[2] + m[12], m[1] * p[0] + m[5] * p[1] + m[9] * p[2] + m[13], m[2] * p[0] + m[6] * p[1] + m[10] * p[2] + m[14]];

// ------------------------------------------------------------------ data
const TY = { f4: Float32Array, u4: Uint32Array, u1: Uint8Array, i1: Int8Array };
async function get(url) { for (let t = 0; ; t++) { try { const r = await fetch(url), b = await r.arrayBuffer(); const n = new Uint32Array(b, 0, 1)[0], h = JSON.parse(new TextDecoder().decode(new Uint8Array(b, 4, n))); const a = {}; for (const k in h.a) { const [ty, off, cnt] = h.a[k]; a[k] = new TY[ty](b, 4 + n + off, cnt); } return { m: h.m, a }; } catch (e) { if (t > 2) throw e; } } }
const RC = new Map(), hold = l => { for (const f of l) RC.set(f, (RC.get(f) || 0) + 1); return l; };
class Cache { constructor(load, max, free) { this.l = load; this.m = new Map(); this.max = max; this.free = free; } get(k) { let v = this.m.get(k); if (v) { this.m.delete(k); this.m.set(k, v); return v; } v = this.l(k); this.m.set(k, v); return v; }
  bad(fid, d) { const nv = d.a.pos.length / 3, ni = d.a.idx.length; let mx = 0; for (const v of d.a.idx) if (v > mx) mx = v; const k = d.m.bat.length; if (mx >= nv) { log(`mesh ${fid}: index ${mx} of ${nv}`); for (let i = 0; i < ni; i++) if (d.a.idx[i] >= nv) d.a.idx[i] = 0; } d.m.bat = d.m.bat.filter(b => b[0] + b[1] <= ni); if (d.m.bat.length != k) log(`mesh ${fid}: ${k - d.m.bat.length} of ${k} parts past the end (${ni})`); }
  async trimT() { if (this.m.size <= this.max) return; for (const [k, v] of [...this.m]) { if (this.m.size <= this.max) break; if ((RC.get(k) || 0) > 0) continue; this.m.delete(k); const o = await v; if (o) gl.deleteTexture(o.t); } }
  async trim() { while (this.m.size > this.max) { const [k, v] = this.m.entries().next().value; this.m.delete(k); const o = await v; if (o && this.free) this.free(o); } } }
const white = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, white); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([255, 255, 255, 255]));
const FMT = { dxt1: S3.COMPRESSED_RGB_S3TC_DXT1_EXT, dxt1a: S3.COMPRESSED_RGBA_S3TC_DXT1_EXT, dxt3: S3.COMPRESSED_RGBA_S3TC_DXT3_EXT, dxt5: S3.COMPRESSED_RGBA_S3TC_DXT5_EXT };
const texs = new Cache(async fid => {
  const d = await get("/tex/" + fid); if (!d.m) return null;
  const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); const m = d.m;
  if (m.kind == "rgba") { gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, m.w, m.h, 0, gl.RGBA, gl.UNSIGNED_BYTE, d.a.data); gl.generateMipmap(gl.TEXTURE_2D); }
  else { let o = 0; m.mips.forEach(([w, h, n], i) => { gl.compressedTexImage2D(gl.TEXTURE_2D, i, FMT[m.kind], w, h, 0, d.a.data.subarray(o, o + n)); o += n; }); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAX_LEVEL, m.mips.length - 1); }
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR); if (ANI) gl.texParameterf(gl.TEXTURE_2D, ANI.TEXTURE_MAX_ANISOTROPY_EXT, 8);
  { const e = gl.getError(); if (e) log("tex " + fid + " err " + e + " " + JSON.stringify(m).slice(0, 200)); }
  return { t, w: m.w, h: m.h, alpha: m.kind != "dxt1" };
}, 1600, o => gl.deleteTexture(o.t));
function vbuf(d, loc, n, ty, norm, stride, off) { const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, d, gl.STATIC_DRAW); gl.enableVertexAttribArray(loc); gl.vertexAttribPointer(loc, n, ty, !!norm, stride || 0, off || 0); return b; }
function ibuf(d) { const b = gl.createBuffer(); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, b); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, d, gl.STATIC_DRAW); return b; }
const freeVao = o => { for (const f of o.held || []) RC.set(f, RC.get(f) - 1); if (o.vao) gl.deleteVertexArray(o.vao); (o.bufs || []).forEach(b => gl.deleteBuffer(b)); if (o.alpha && o.alpha.deleteMe) gl.deleteTexture(o.alpha.t); };
const models = new Cache(async fid => { const d = await get("/m2/" + fid); if (!d.m || !d.a.pos.length) return null; models.bad(fid, d);
  const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
  const bufs = [vbuf(d.a.pos, 0, 3, gl.FLOAT), vbuf(d.a.nor, 1, 3, gl.FLOAT), vbuf(d.a.uv, 2, 2, gl.FLOAT)]; gl.disableVertexAttribArray(3); bufs.push(ibuf(d.a.idx));
  const inst = gl.createBuffer(); bufs.push(inst); gl.bindBuffer(gl.ARRAY_BUFFER, inst); for (let i = 0; i < 4; i++) { gl.enableVertexAttribArray(4 + i); gl.vertexAttribPointer(4 + i, 4, gl.FLOAT, false, 64, i * 16); gl.vertexAttribDivisor(4 + i, 1); }
  gl.bindVertexArray(null); const held = hold(d.m.bat.map(b => b[2])); const tx = await Promise.all(d.m.bat.map(b => texs.get(b[2])));
  return { held, vao, bufs, inst, bat: d.m.bat.map((b, i) => ({ s: b[0], n: b[1], tex: tx[i], fl: b[3], bl: b[4], al: b[5], col: b[6] })).filter(b => b.tex), box: d.m.box, rad: d.m.rad, em: d.m.em }; }, 2000, freeVao);
const wmos = new Cache(async fid => { const d = await get("/wmo/" + fid); if (!d.m || !d.a.pos.length) return null; models.bad(fid, d);
  const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
  const bufs = [vbuf(d.a.pos, 0, 3, gl.FLOAT), vbuf(d.a.nor, 1, 3, gl.FLOAT), vbuf(d.a.uv, 2, 2, gl.FLOAT), vbuf(d.a.col, 3, 4, gl.UNSIGNED_BYTE, true), ibuf(d.a.idx)];
  const inst = gl.createBuffer(); bufs.push(inst); gl.bindBuffer(gl.ARRAY_BUFFER, inst); for (let i = 0; i < 4; i++) { gl.enableVertexAttribArray(4 + i); gl.vertexAttribPointer(4 + i, 4, gl.FLOAT, false, 64, i * 16); gl.vertexAttribDivisor(4 + i, 1); }
  gl.bindVertexArray(null); const held = hold(d.m.mats.map(m => m[3]).filter(Boolean)); const mt = await Promise.all(d.m.mats.map(m => m[3] ? texs.get(m[3]) : null));
  const p = d.a.pos; const mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9]; for (let i = 0; i < p.length; i++) { const k = i % 3; if (p[i] < mn[k]) mn[k] = p[i]; if (p[i] > mx[k]) mx[k] = p[i]; }
  return { held, vao, bufs, inst, bat: d.m.bat.map(b => { const m = d.m.mats[b[2]] || [0, 0, 0, 0, 0]; return { s: b[0], n: b[1], ext: b[3], fl: m[0], bl: m[2], em: m[4], tex: mt[b[2]] }; }).filter(b => b.tex), sets: d.m.sets, dood: d.m.dood, dm: d.a.dm, box: [...mn, ...mx], wv: d.a.wv, wi: d.a.wi, wk: d.a.wk }; }, 130, freeVao);
const tiles = new Cache(async key => { const [map, x, y, det] = key.split("/"); const d = await get(`/tile/${map}/${x}/${y}/${det}`); if (!d.m) return null; const a = d.a;
  const n = 256 * 145, pos = new Float32Array(n * 3), uv = new Float32Array(n * 2); const ox = [], oy = []; for (let i = 0; i < 17; i++) for (let j = 0; j < (i % 2 ? 8 : 9); j++) { ox.push(i / 16); oy.push((j + (i % 2 ? .5 : 0)) / 8); }
  let zmin = 1e9, zmax = -1e9;
  for (let k = 0; k < 256; k++) for (let v = 0; v < 145; v++) { const i = k * 145 + v, z = a.P[k * 3 + 2] + a.H[i]; pos[i * 3] = a.P[k * 3] - ox[v] * CHUNK; pos[i * 3 + 1] = a.P[k * 3 + 1] - oy[v] * CHUNK; pos[i * 3 + 2] = z; uv[i * 2] = (k % 16) + oy[v]; uv[i * 2 + 1] = (k >> 4) + ox[v]; if (z < zmin) zmin = z; if (z > zmax) zmax = z; }
  const vao = gl.createVertexArray(); gl.bindVertexArray(vao);
  const bufs = [vbuf(pos, 0, 3, gl.FLOAT), vbuf(a.N, 1, 3, gl.BYTE, true), vbuf(uv, 2, 2, gl.FLOAT), vbuf(a.V, 3, 4, gl.UNSIGNED_BYTE, true), ibuf(a.idx)]; gl.bindVertexArray(null);
  const held = hold([d.m.maptex, ...(det == "1" ? d.m.tex.flatMap(p => [p[0], p[1]]) : [])].filter(Boolean)); let alpha = null, lay = null; const mt = d.m.maptex ? await texs.get(d.m.maptex) : null;
  if (det == "1" && a.alpha.length) { const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1024, 1024, 0, gl.RGBA, gl.UNSIGNED_BYTE, a.alpha); for (const p of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, p, gl.LINEAR); for (const p of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, p, gl.CLAMP_TO_EDGE); alpha = { t, deleteMe: 1 };
    lay = await Promise.all(d.m.tex.map(async p => ({ d: await texs.get(p[0]), h: p[1] ? await texs.get(p[1]) : null, s: p[2], hs: p[3], ho: p[4] }))); }
  return { held, vao, bufs, pos, rng: a.rng, area: a.area, layers: d.m.layers, lay, alpha, mt, zmin, zmax, wv: a.wv, wi: a.wi, wk: a.wk, dood: d.m.dood, dm: a.dm, wmo: d.m.wmo, wm: a.wm, x: +x, y: +y, P: a.P, am: det == "1" && a.alpha.length ? a.alpha : null, N: a.N }; }, 60, freeVao);
function ground(tm, x, y) { const tx = Math.floor((C0 - y) / TILE), ty = Math.floor((C0 - x) / TILE), t = tm.get(tx + "," + ty); if (!t) return null;
  const cx = Math.min(15, Math.floor(((C0 - y) / TILE - tx) * 16)), cy = Math.min(15, Math.floor(((C0 - x) / TILE - ty) * 16)), k = cy * 16 + cx;
  const fx = (t.P[k * 3] - x) / CHUNK * 8, fy = (t.P[k * 3 + 1] - y) / CHUNK * 8, i = Math.min(7, Math.max(0, Math.floor(fx))), j = Math.min(7, Math.max(0, Math.floor(fy))), u = fx - i, v = fy - j, z = o => t.pos[(k * 145 + o) * 3 + 2];
  const a = z(i * 17 + j), b = z(i * 17 + j + 1), c = z(i * 17 + 17 + j), d = z(i * 17 + 18 + j); return a * (1 - u) * (1 - v) + b * (1 - u) * v + c * u * (1 - v) + d * u * v; }

let GE = null; const geLoad = async () => GE || (GE = await (await fetch("/ge")).json());
function hrnd(n) { n = Math.imul(n ^ n >>> 15, 2246822519); n = Math.imul(n ^ n >>> 13, 3266489917); return ((n ^ n >>> 16) >>> 0) / 4294967296; }
// the grass, flowers and stones the game strews on the ground by its texture: near the camera only
function strew(tm, eye, R, K, add) { for (const t of tm.values()) { if (!t.am) continue; for (let k = 0; k < 256; k++) { const cx = t.P[k * 3] - CHUNK / 2, cy = t.P[k * 3 + 1] - CHUNK / 2; if (Math.hypot(cx - eye[0], cy - eye[1]) > R + 24) continue; const L = t.layers[k]; const n = Math.round(150 * K);
  for (let i = 0; i < n; i++) { const sd = (t.x * 64 + t.y) * 40009 + k * 7919 + i * 31, u = hrnd(sd), v = hrnd(sd + 1); const px = (k % 16) * 64 + Math.min(62, v * 63 | 0), py = (k >> 4) * 64 + Math.min(62, u * 63 | 0), o = (py * 1024 + px) * 4; let best = 0, bw = 255 - t.am[o] - t.am[o + 1] - t.am[o + 2]; for (let q = 0; q < 3; q++) if (t.am[o + q] > bw && L[q + 1]) { bw = t.am[o + q]; best = q + 1; }
    const e = L[best] && GE[L[best][1]]; if (!e || !e[1].length || hrnd(sd + 2) > e[0] / 20 + .15) continue; const x = t.P[k * 3] - u * CHUNK, y = t.P[k * 3 + 1] - v * CHUNK, d = Math.hypot(x - eye[0], y - eye[1]); if (d > R || hrnd(sd + 3) < (d / R - .6) * 2) continue; const z = ground(tm, x, y); if (z == null) continue; const a = hrnd(sd + 4) * 6.28, s = .8 + hrnd(sd + 5) * .6, c = Math.cos(a) * s, w = Math.sin(a) * s; add(e[1][hrnd(sd + 6) * e[1].length | 0], new Float32Array([c, w, 0, 0, -w, c, 0, 0, 0, 0, s, 0, x, y, z, 1]), 1); } } } }

// ------------------------------------------------------------------ shaders
const COMMON = `#version 300 es
precision highp float; precision highp int; precision highp sampler2DShadow; precision highp sampler2D;
uniform vec3 uEye, uSunDir, uSun, uAmbUp, uAmbDn, uFogC, uFogS, uZen, uHor; uniform vec4 uFog; uniform vec4 uFogH; uniform float uTime, uNight, uCloud, uStars, uAurora;
float h11(float p){p=fract(p*.1031);p*=p+33.33;p*=p+p;return fract(p);} float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float a=.5,s=0.;mat2 r=mat2(.8,-.6,.6,.8);for(int i=0;i<6;i++){s+=a*vn(p);p=r*p*2.03+17.;a*=.5;}return s;}
vec3 lin(vec3 c){return pow(max(c,0.),vec3(2.2));}
vec3 fogAt(vec3 d){float s=max(dot(d,uSunDir),0.);return mix(uFogC,uFogS,pow(s,6.)*.85+pow(s,2.)*.15);}
vec3 fog(vec3 c,vec3 p){vec3 v=p-uEye;float d=length(v);vec3 dir=v/max(d,.001);
  float a=1.-exp(-pow(max(d-uFog.x,0.)*uFog.y,uFog.z)); float hz=max(p.z,uEye.z)-uFogH.x; float lo=min(p.z,uEye.z)-uFogH.x;
  float hd=uFogH.y*(exp(-max(lo,0.)*uFogH.z)+exp(-max(hz,0.)*uFogH.z))*.5; float b=1.-exp(-hd*max(d-uFog.x*.5,0.));
  return mix(c,fogAt(dir),clamp(max(a,b)*uFog.w,0.,1.));}
vec3 sky(vec3 d){float e=max(d.z,0.);float s=max(dot(d,uSunDir),0.);
  vec3 c=mix(uHor,uZen,pow(smoothstep(0.,.75,e),.62));
  c=mix(c,uFogS,pow(s,7.)*.65*(1.-e*.4)); c+=uSun*(pow(s,900.)*9.*(1.-uNight*.4)+pow(s,60.)*.16+pow(s,10.)*.05);
  if(uStars>0.){vec2 g=d.xy/(d.z+.35)*140.;vec2 id=floor(g);float r=h21(id);vec2 o=vec2(h21(id+3.),h21(id+7.))*.7+.15;float m=smoothstep(.13,.0,length(fract(g)-o));c+=step(.93,r)*m*uStars*vec3(.8,.9,1.)*(.4+2.*h21(id+11.))*smoothstep(.02,.2,d.z);}
  if(uAurora>0.){vec2 q=d.xy/(d.z+.25);float n=fbm(q*1.3+uTime*.05);float band=pow(1.-abs(sin(q.x*1.7+n*5.)),9.)*smoothstep(.05,.3,d.z)*(.5+fbm(q*vec2(9.,.7)));c+=uAurora*band*mix(vec3(.05,.9,.45),vec3(.45,.2,.9),n);}
  if(uCloud>0.){vec2 q=d.xy/(d.z+.12)*1.05+uTime*3.; vec2 w=vec2(fbm(q*.9+3.),fbm(q*.9+9.)); float n=fbm(q*1.15+w*1.5); float cov=1.-uCloud*.62;
    float k=smoothstep(cov-.18,cov+.2,n+.12); vec2 sd=normalize(uSunDir.xy+1e-4)*.16; float n2=fbm((q+sd)*1.15+w*1.5); float lit=clamp((n-n2)*3.2+.45,0.,1.);
    vec3 cc=mix(mix(uZen,uHor,.45)*.62+uAmbUp*.12,mix(uHor,uSun,.55)*1.12+uFogS*.25,lit); cc+=uSun*pow(s,14.)*.55*(1.-k*.6);
    c=mix(c,cc,k*smoothstep(-.01,.16,d.z)*.92);}
  return mix(c,fogAt(d),(1.-smoothstep(0.,uFogH.w,d.z))*.9);}
uniform sampler2DShadow uSh0,uSh1,uSh2; uniform mat4 uS0,uS1,uS2; uniform float uShadow;
float pcf(sampler2DShadow s,vec3 p,float r){float a=0.;float an=h21(gl_FragCoord.xy)*6.28;mat2 m=mat2(cos(an),sin(an),-sin(an),cos(an));
  for(int i=0;i<12;i++){float q=sqrt((float(i)+.5)/12.)*r,t=float(i)*2.39996;a+=texture(s,vec3(p.xy+m*vec2(cos(t),sin(t))*q,p.z));}return a/12.;}
float shadow(vec3 w,vec3 n){vec3 q=w+n*.12;vec3 a=(uS0*vec4(q,1.)).xyz*.5+.5;if(all(greaterThan(a,vec3(.01)))&&all(lessThan(a,vec3(.99))))return pcf(uSh0,a-vec3(0,0,.0004),.0012);
  q=w+n*.5;a=(uS1*vec4(q,1.)).xyz*.5+.5;if(all(greaterThan(a,vec3(.01)))&&all(lessThan(a,vec3(.99))))return pcf(uSh1,a-vec3(0,0,.0005),.0009);
  q=w+n*1.5;a=(uS2*vec4(q,1.)).xyz*.5+.5;if(all(greaterThan(a,vec3(.01)))&&all(lessThan(a,vec3(.99))))return pcf(uSh2,a-vec3(0,0,.0007),.0007);return 1.;}
#define NL 24
uniform vec4 uLP[NL]; uniform vec3 uLC[NL]; uniform int uLN;
vec3 lamps(vec3 p,vec3 n){vec3 s=vec3(0);for(int i=0;i<uLN;i++){vec3 d=uLP[i].xyz-p;float r=length(d),R=uLP[i].w;if(r<R){float a=1.-r/R;s+=uLC[i]*a*a*(.35+.65*max(dot(n,d/max(r,.01)),0.))*2.;}}return s;}
vec3 lit(vec3 alb,vec3 n,vec3 p,float trans,float sh){float nl=dot(n,uSunDir);float df=max(nl,0.)+trans*max(-nl,0.)*.75+trans*.12;
  vec3 amb=mix(uAmbDn,uAmbUp,n.z*.5+.5); return alb*(uSun*df*mix(1.,sh,uShadow)+amb+lamps(p,n));}
`;
const OUT = `layout(location=0) out vec4 oC; layout(location=1) out vec4 oN; uniform float uClip; uniform float uClipZ;`;
const SRC = {
  terr: [`layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec2 aU; layout(location=3) in vec4 aC; uniform mat4 uVP; out vec3 vP; out vec3 vN; out vec2 vU; out vec3 vC; void main(){vP=aP;vN=aN;vU=aU;vC=aC.rgb;gl_Position=uVP*vec4(aP,1.);}`,
    `in vec3 vP; in vec3 vN; in vec2 vU; in vec3 vC; ${OUT} uniform sampler2D uT0,uT1,uT2,uT3,uH0,uH1,uH2,uH3,uA,uMap; uniform vec4 uTS,uHS,uHO; uniform int uNLay; uniform vec2 uCh; uniform float uFar;
    void main(){ if(uClip>0.&&vP.z<uClipZ)discard; vec3 n=normalize(vN); vec3 alb;
      vec3 mp=texture(uMap,vU/16.).rgb;
      if(uNLay==0) alb=lin(mp)*1.5;
      else { vec2 lu=fract(clamp((vU-uCh),0.,.99999)); vec3 a=texture(uA,(uCh+(lu*63.+.5)/64.)/16.).rgb; if(uNLay<4)a.b=0.;if(uNLay<3)a.g=0.;if(uNLay<2)a.r=0.;
        vec4 w=vec4(max(1.-a.r-a.g-a.b,0.),a); vec4 h=vec4(texture(uH0,vU*uTS.x).a,texture(uH1,vU*uTS.y).a,texture(uH2,vU*uTS.z).a,texture(uH3,vU*uTS.w).a);
        vec4 q=w*(h*uHS+uHO); float mxx=max(max(q.x,q.y),max(q.z,q.w)); q*=1.-clamp(vec4(mxx)-q,0.,1.); q/=max(q.x+q.y+q.z+q.w,1e-4);
        vec3 c=vec3(0); if(q.x>0.)c+=texture(uT0,vU*uTS.x).rgb*q.x; if(q.y>0.)c+=texture(uT1,vU*uTS.y).rgb*q.y; if(q.z>0.)c+=texture(uT2,vU*uTS.z).rgb*q.z; if(q.w>0.)c+=texture(uT3,vU*uTS.w).rgb*q.w;
        c*=vC*2.; float d=length(vP-uEye); alb=mix(lin(c),lin(mp)*1.5,smoothstep(uFar*.6,uFar,d)*.65); alb*=.88+.28*fbm(vP.xy*.045); }
      oC=vec4(fog(lit(alb,n,vP,0.,shadow(vP,n)),vP),1.); oN=vec4(n*.5+.5,1.); }`],
  mesh: [`layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec2 aU; layout(location=3) in vec4 aC; layout(location=4) in mat4 aM; uniform mat4 uVP; uniform float uSway; out vec3 vP; out vec3 vN; out vec2 vU; out vec4 vC; void main(){vec4 w=aM*vec4(aP,1.);vP=w.xyz;vN=mat3(aM)*aN;vU=aU;vC=aC;gl_Position=uVP*w;}`,
    `in vec3 vP; in vec3 vN; in vec2 vU; in vec4 vC; ${OUT} uniform sampler2D uT; uniform float uCut,uTrans,uExt,uAl,uGlow,uUnlit,uInt; uniform vec3 uTint;
    void main(){ if(uClip>0.&&vP.z<uClipZ)discard; vec4 t=texture(uT,vU); if(t.a<uCut)discard; vec3 n=normalize(vN); if(!gl_FrontFacing&&uTrans<.01)n=-n; if(uTrans>0.)n=normalize(n+vec3(0,0,.25));
      vec3 alb=lin(t.rgb*uTint); vec3 c; if(uUnlit>.5)c=alb*uGlow; else if(uExt>.5)c=lit(alb,n,vP,uTrans,shadow(vP,n)); else c=alb*(lin(vC.rgb*2.)*uInt*.9+uAmbUp*.22*uInt+lamps(vP,n)+uSun*max(dot(n,uSunDir),0.)*shadow(vP,n)*uShadow*.6);
      if(uUnlit<.5&&uGlow>0.)c+=alb*uGlow*smoothstep(.35,.8,max(t.r,max(t.g,t.b)));
      oC=vec4(fog(c,vP),t.a*uAl); oN=vec4(n*.5+.5,1.); }`],
  add: [`layout(location=0) in vec3 aP; layout(location=1) in vec3 aN; layout(location=2) in vec2 aU; layout(location=4) in mat4 aM; uniform mat4 uVP; out vec3 vP; out vec2 vU; void main(){vec4 w=aM*vec4(aP,1.);vP=w.xyz;vU=aU;gl_Position=uVP*w;}`,
    `in vec3 vP; in vec2 vU; ${OUT} uniform sampler2D uT; uniform float uAl; uniform vec3 uTint; void main(){ if(uClip>0.&&vP.z<uClipZ)discard; vec4 t=texture(uT,vU); float d=length(vP-uEye); oC=vec4(lin(t.rgb*uTint)*t.a*uAl*1.6*exp(-d*uFog.y*.8),1.); oN=vec4(0); }`],
  depth: [`layout(location=0) in vec3 aP; layout(location=2) in vec2 aU; layout(location=4) in mat4 aM; uniform mat4 uVP; uniform float uInst; out vec2 vU; void main(){vU=aU;gl_Position=uVP*((uInst>.5?aM:mat4(1.))*vec4(aP,1.));}`,
    `in vec2 vU; uniform sampler2D uT; uniform float uCut; void main(){ if(uCut>0.&&texture(uT,vU).a<uCut)discard; }`],
  water: [`layout(location=0) in vec3 aP; layout(location=1) in float aK; uniform mat4 uVP; out vec3 vP; out float vK; void main(){vP=aP;vK=aK;gl_Position=uVP*vec4(aP,1.);}`,
    `in vec3 vP; in float vK; ${OUT} uniform sampler2D uRefl,uDepth,uCol; uniform vec2 uRes,uNF; uniform mat4 uVP2; uniform vec3 uWat,uWatS; uniform float uWave,uReflZ,uFoam;
    float ld(float z){float n=z*2.-1.;return 2.*uNF.x*uNF.y/(uNF.y+uNF.x-n*(uNF.y-uNF.x));}
    float wh(vec2 p){return fbm(p*.11+uTime)*1.2+fbm(p*.42-uTime*2.)*.38+fbm(p*1.6)*.1;}
    void main(){ if(uClip>0.)discard; vec3 v=vP-uEye;float d=length(v);v/=d; vec2 s=gl_FragCoord.xy/uRes;
      if(vK>3.5){ float n=fbm(vP.xy*.12+uTime*.3); oC=vec4(fog(mix(vec3(.006,.005,.004),vec3(.05,.042,.034),smoothstep(.45,.8,n)),vP),1.);oN=vec4(.5,.5,1.,1.);return; }
      if(vK>2.5){ vec2 q=vP.xy*.11; vec2 w=vec2(fbm(q+uTime),fbm(q+5.)); float n=fbm(q*1.5+w*2.6); float ve=pow(1.-abs(2.*n-1.),9.); float e2=.5+d*.004; vec3 sn=normalize(vec3((wh(vP.xy)-wh(vP.xy+vec2(e2,0)))/e2,(wh(vP.xy)-wh(vP.xy+vec2(0,e2)))/e2,1.4)); vec3 sr=reflect(v,sn); sr.z=abs(sr.z);
        vec3 c=mix(vec3(.012,.06,.012),vec3(.055,.21,.018),smoothstep(.3,.68,n))+vec3(.4,.85,.07)*ve*.5; float fr=.03+.5*pow(1.-max(dot(-v,sn),0.),4.); c=mix(c,sky(normalize(sr+vec3(0,0,.02)))*vec3(.6,.85,.55),fr); c+=uSun*pow(max(dot(sn,normalize(uSunDir-v)),0.),120.)*.9; oC=vec4(fog(c,vP),1.);oN=vec4(sn*.5+.5,1.);return; }
      if(vK>1.5){ vec2 q=vP.xy*.06; vec2 w=vec2(fbm(q+uTime),fbm(q+5.)); float n=fbm(q*1.6+w*2.4); float cr=smoothstep(.36,.62,n); vec3 c=vK<2.5?mix(vec3(.12,.012,.002),vec3(3.4,.75,.06),cr*cr)+vec3(5.,2.4,.4)*pow(cr,7.):mix(vec3(.03,.08,.01),vec3(.35,.8,.06),cr); oC=vec4(fog(c,vP),1.);oN=vec4(.5,.5,1.,1.);return; }
      float e=.35+d*.004; float h0=wh(vP.xy); vec3 n=normalize(vec3((h0-wh(vP.xy+vec2(e,0)))/e*uWave,(h0-wh(vP.xy+vec2(0,e)))/e*uWave,1.)); n=normalize(mix(n,vec3(0,0,1),smoothstep(30.,900.,d)*.75));
      float zb=ld(texture(uDepth,s).r),zs=ld(gl_FragCoord.z); float th=max(zb-zs,0.); float dep=th*max(-v.z,.06);
      vec2 rs=s+n.xy*vec2(.05,.09); vec3 R=reflect(v,n); R.z=abs(R.z); vec3 rf=sky(normalize(R+vec3(0,0,.02))); float mz=1.-smoothstep(3.,16.,abs(vP.z-uReflZ)); if(mz>0.){vec4 q=texture(uRefl,clamp(vec2(rs.x,rs.y),.002,.998)); rf=mix(rf,q.rgb,q.a*mz);} rf*=mix(.5,1.,mz);
      vec2 off=n.xy*.02*clamp(th*.3,0.,1.); vec3 under=texture(uCol,clamp(s+off,.002,.998)).rgb; float sh=shadow(vP,vec3(0,0,1)); float ws=mix(.25,1.,sh); vec3 deep=uWat*(uAmbUp*.75+uSun*.35*ws); vec3 shal=uWatS*(uAmbUp*.6+uSun*.5*ws)*mix(.7,1.,sh);
      vec3 body=mix(mix(under,shal,.25),mix(shal,deep,smoothstep(.0,9.,dep)),1.-exp(-dep*.45)); float fr=.03+.97*pow(1.-max(dot(-v,n),0.),5.); fr=clamp(fr,.0,.88);
      vec3 c=mix(body,rf,fr); vec3 H=normalize(uSunDir-v); c+=uSun*pow(max(dot(n,H),0.),260.)*3.*sh; 
      float fm=.42*smoothstep(0.,.1,dep)*(1.-smoothstep(.12,.75,dep))*smoothstep(.38,.72,fbm(vP.xy*.9+uTime*4.)); c=mix(c,(uSun*.7*ws+uAmbUp*.7)*.85,fm*uFoam*step(vK,1.5));
      oC=vec4(fog(c,vP),1.); oN=vec4(n*.5+.5,1.); }`],
  sky: [`out vec2 vS; void main(){vec2 p=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.);vS=p;gl_Position=vec4(p,.99999,1.);}`,
    `in vec2 vS; ${OUT} uniform mat4 uIVP; void main(){vec4 a=uIVP*vec4(vS,1.,1.);vec3 d=normalize(a.xyz/a.w-uEye);oC=vec4(sky(d),1.);oN=vec4(0.);}`],
  spr: [`layout(location=0) in vec4 aQ; layout(location=1) in vec4 aCo; uniform mat4 uVP; uniform vec3 uR,uU; out vec2 vS; out vec4 vCo; out vec3 vP; void main(){vec2 c=vec2(gl_VertexID%2,gl_VertexID/2)*2.-1.;vS=c;vCo=aCo;vP=aQ.xyz+(uR*c.x+uU*c.y)*aQ.w;gl_Position=uVP*vec4(vP,1.);}`,
    `in vec2 vS; in vec4 vCo; in vec3 vP; ${OUT} uniform sampler2D uDepth; uniform vec2 uRes,uNF; float ld(float z){float n=z*2.-1.;return 2.*uNF.x*uNF.y/(uNF.y+uNF.x-n*(uNF.y-uNF.x));}
     void main(){float r=length(vS);if(r>1.)discard;float a=pow(1.-r,2.4);float s=clamp((ld(texture(uDepth,gl_FragCoord.xy/uRes).r)-ld(gl_FragCoord.z)+.6)*.6,0.,1.);float d=length(vP-uEye);oC=vec4(vCo.rgb*a*s*exp(-d*uFog.y*.6)*vCo.a,1.);oN=vec4(0);}`],
};
const QV = `#version 300 es
precision highp float; out vec2 vS; void main(){vec2 p=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.);vS=p*.5+.5;gl_Position=vec4(p,0.,1.);}`, QH = `#version 300 es
precision highp float; precision highp sampler2D; in vec2 vS; out vec4 o; uniform sampler2D uC,uD,uN,uB,uE; uniform vec2 uRes; `;
const POST = {
  ssao: `uniform vec2 uNF; uniform mat4 uIP,uV; uniform float uAO; float ld(float z){float n=z*2.-1.;return 2.*uNF.x*uNF.y/(uNF.y+uNF.x-n*(uNF.y-uNF.x));}
    vec3 vp(vec2 s){float z=texture(uD,s).r;vec4 p=uIP*vec4(s*2.-1.,z*2.-1.,1.);return p.xyz/p.w;} float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
    void main(){vec3 p=vp(vS);vec4 nn=texture(uN,vS);if(nn.a<.5){o=vec4(1);return;}vec3 n=normalize(mat3(uV)*(nn.xyz*2.-1.));float R=clamp(-p.z*.035,.7,14.);float oc=0.;float an=h(gl_FragCoord.xy)*6.28;
     for(int i=0;i<20;i++){float r=(float(i)+.5)/20.;float t=float(i)*2.4+an;vec2 q=vS+vec2(cos(t),sin(t)*uRes.x/uRes.y)*r*R/(-p.z)*.75;vec3 d=vp(clamp(q,.001,.999))-p;float l=length(d);oc+=max(dot(n,d/max(l,1e-3))-.12,0.)*(1.-smoothstep(R*.6,R*1.6,l));}
     o=vec4(clamp(1.-oc/20.*2.6*uAO,0.,1.));}`,
  blur: `uniform vec2 uDir; void main(){vec4 s=vec4(0);float w=0.;for(int i=-6;i<=6;i++){float g=exp(-float(i*i)/14.);s+=texture(uC,vS+uDir*float(i))*g;w+=g;}o=s/w;}`,
  bright: `uniform float uThr; void main(){vec3 c=min(texture(uC,vS).rgb,vec3(14.));float l=max(c.r,max(c.g,c.b));o=vec4(c*smoothstep(uThr,uThr*2.,l),1.);}`,
  rays: `uniform vec2 uSP; uniform float uOn; void main(){vec2 d=(uSP-vS)/64.;vec3 s=vec3(0);vec2 p=vS;float w=1.;for(int i=0;i<64;i++){p+=d;vec2 q=clamp(p,.001,.999);float sk=step(.99995,texture(uD,q).r);s+=min(texture(uC,q).rgb,vec3(3.))*sk*w;w*=.965;}o=vec4(s/64.*uOn,1.);}`,
  comp: `uniform sampler2D uR,uAOt; uniform float uBloom,uRays,uExp,uSat,uCon,uVig; uniform vec3 uTintS,uTintH; uniform vec4 uFocus; 
    vec3 aces(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}
    void main(){vec3 c=texture(uC,vS).rgb;float ao=texture(uAOt,vS).r;c*=mix(vec3(1.),vec3(ao),.9);c+=texture(uB,vS).rgb*uBloom+texture(uR,vS).rgb*uRays;float fo=exp(-dot((vS-uFocus.xy)*vec2(uRes.x/uRes.y,1.),(vS-uFocus.xy)*vec2(uRes.x/uRes.y,1.))/(uFocus.z*uFocus.z));c*=mix(1.-uFocus.w*.55,1.+uFocus.w*.4,fo);c*=uExp;c=aces(c);c=pow(c,vec3(1./2.2));
     float l=dot(c,vec3(.299,.587,.114));c=mix(vec3(l),c,uSat);c=mix(c,c*c*(3.-2.*c),uCon);c+=uTintS*(1.-l)*(1.-l)+uTintH*l*l;vec2 q=vS-.5;c*=1.-uVig*pow(dot(q,q)*1.9,1.25);o=vec4(clamp(c,0.,1.),1.);}`,
  tens: `void main(){vec2 e=1./uRes;
    #define T(x,y) texture(uC,vS+vec2(x,y)*e).rgb
    vec3 u=-T(-1,-1)-2.*T(-1,0)-T(-1,1)+T(1,-1)+2.*T(1,0)+T(1,1),v=-T(-1,-1)-2.*T(0,-1)-T(1,-1)+T(-1,1)+2.*T(0,1)+T(1,1);o=vec4(dot(u,u),dot(v,v),dot(u,v),1.);}`,
  kuwa: `uniform float uRad; void main(){vec3 g=texture(uE,vS).xyz;float d=sqrt((g.x-g.y)*(g.x-g.y)+4.*g.z*g.z);float l1=.5*(g.x+g.y+d),l2=.5*(g.x+g.y-d);vec2 t=vec2(l1-g.x,-g.z);t=length(t)>0.?normalize(t):vec2(0,1);float A=l1+l2>0.?(l1-l2)/(l1+l2):0.;
    float ph=-atan(t.y,t.x);float a=uRad*clamp((1.+A)/1.,.1,2.),b=uRad*clamp(1./(1.+A),.1,2.);float cp=cos(ph),sp=sin(ph);mat2 SR=mat2(.5/a,0.,0.,.5/b)*mat2(cp,-sp,sp,cp);
    int mx=int(sqrt(a*a*cp*cp+b*b*sp*sp)),my=int(sqrt(a*a*sp*sp+b*b*cp*cp));vec4 m[8];vec3 s[8];for(int k=0;k<8;k++){m[k]=vec4(0);s[k]=vec3(0);}vec2 e=1./uRes;
    for(int j=-my;j<=my;j++)for(int i=-mx;i<=mx;i++){vec2 v=SR*vec2(i,j);float vv=dot(v,v);if(vv<=.25){vec3 c=texture(uC,vS+vec2(i,j)*e).rgb;float w[8];float sm=0.;float zt=.6,et=.6;
      vec2 q=v*2.;float vx=zt-et*q.x*q.x,vy=zt-et*q.y*q.y;float z;z=max(0.,q.y+vx);w[0]=z*z;z=max(0.,-q.x+vy);w[2]=z*z;z=max(0.,-q.y+vx);w[4]=z*z;z=max(0.,q.x+vy);w[6]=z*z;
      q=.7071*vec2(q.x-q.y,q.x+q.y);vx=zt-et*q.x*q.x;vy=zt-et*q.y*q.y;z=max(0.,q.y+vx);w[1]=z*z;z=max(0.,-q.x+vy);w[3]=z*z;z=max(0.,-q.y+vx);w[5]=z*z;z=max(0.,q.x+vy);w[7]=z*z;
      for(int k=0;k<8;k++)sm+=w[k];float G=exp(-3.125*vv*4.)/max(sm,1e-5);for(int k=0;k<8;k++){float W=w[k]*G;m[k]+=vec4(c*W,W);s[k]+=c*c*W;}}}
    vec4 r=vec4(0);for(int k=0;k<8;k++){float W=max(m[k].w,1e-5);vec3 u=m[k].rgb/W;vec3 q=abs(s[k]/W-u*u);float sg=q.r+q.g+q.b;float w=1./(1.+pow(255.*sg,4.));r+=vec4(u*w,w);}o=vec4(r.rgb/r.w,1.);}`,
  dst: `uniform vec2 uNF; void main(){float n=texture(uD,vS).r*2.-1.;o=vec4(2.*uNF.x*uNF.y/(uNF.y+uNF.x-n*(uNF.y-uNF.x)));}`,
  fin: `uniform float uMixP,uSharp,uGrain; float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);} void main(){vec2 e=1.2/uRes;vec3 k=texture(uB,vS).rgb,c=texture(uC,vS).rgb;vec3 r=mix(c,k,uMixP);
     vec3 b=(texture(uB,vS+vec2(e.x,0)).rgb+texture(uB,vS-vec2(e.x,0)).rgb+texture(uB,vS+vec2(0,e.y)).rgb+texture(uB,vS-vec2(0,e.y)).rgb)*.25;r+=(k-b)*uSharp;r+=(h(gl_FragCoord.xy)-.5)*uGrain;o=vec4(clamp(r,0.,1.),1.);}`,
};
function prog(vs, fs, name) { const p = gl.createProgram(); for (const [t, s] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) log("shader " + name + ": " + gl.getShaderInfoLog(o)); gl.attachShader(p, o); } gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) log("link " + name + ": " + gl.getProgramInfoLog(p));
  const u = {}; const n = gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); let unit = 0; for (let i = 0; i < n; i++) { const a = gl.getActiveUniform(p, i), k = a.name.replace("[0]", ""); u[k] = { l: gl.getUniformLocation(p, a.name), t: a.type, n: a.size }; if (a.type == gl.SAMPLER_2D || a.type == gl.SAMPLER_2D_SHADOW) { u[k].unit = unit++; gl.useProgram(p); gl.uniform1i(u[k].l, u[k].unit); } } return { p, u }; }
const VH = "#version 300 es\nprecision highp float; precision highp int;\n"; const PR = {}; for (const k in SRC) PR[k] = prog(VH + SRC[k][0], COMMON + SRC[k][1], k); for (const k in POST) PR[k] = prog(QV, QH + POST[k], k);
let cur = null; const G = {}; let DBG = false, CURM = ""; { const de = gl.drawElementsInstanced.bind(gl); gl.drawElementsInstanced = (...a) => { de(...a); if (DBG) { const e = gl.getError(); if (e) { log("draw err " + e + " " + a + " tag " + DBG + " " + CURM); DBG = false; } } }; const d2 = gl.drawElements.bind(gl); gl.drawElements = (...a) => { d2(...a); if (DBG) { const e = gl.getError(); if (e) { log("draw2 err " + e + " " + a + " tag " + DBG); DBG = false; } } }; }
function set(k, v) { const u = cur.u[k]; if (!u || v == null) return; switch (u.t) { case gl.FLOAT: gl.uniform1f(u.l, v); break; case gl.INT: gl.uniform1i(u.l, v); break; case gl.FLOAT_VEC2: gl.uniform2fv(u.l, v); break; case gl.FLOAT_VEC3: gl.uniform3fv(u.l, v); break; case gl.FLOAT_VEC4: gl.uniform4fv(u.l, v); break; case gl.FLOAT_MAT4: gl.uniformMatrix4fv(u.l, false, v); break; default: gl.activeTexture(gl.TEXTURE0 + u.unit); gl.bindTexture(gl.TEXTURE_2D, v.t || v); gl.uniform1i(u.l, u.unit); } }
function use(k, o) { cur = PR[k]; gl.useProgram(cur.p); for (let i = 0; i < 16; i++) { gl.activeTexture(gl.TEXTURE0 + i); gl.bindTexture(gl.TEXTURE_2D, white); } for (const g in G) set(g, G[g]); for (const g in o) set(g, o[g]); }
function tex2(w, h, f, filt) { const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.texStorage2D(gl.TEXTURE_2D, 1, f, w, h); for (const p of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, p, filt || gl.LINEAR); for (const p of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, p, gl.CLAMP_TO_EDGE); return t; }
function fbo(w, h, cols, depth) { const f = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, f); const t = cols.map((c, i) => { const x = tex2(w, h, c); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0 + i, gl.TEXTURE_2D, x, 0); return x; }); let d = null; if (depth) { d = tex2(w, h, gl.DEPTH_COMPONENT24, gl.NEAREST); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, d, 0); } gl.drawBuffers(cols.length ? cols.map((_, i) => gl.COLOR_ATTACHMENT0 + i) : [gl.NONE]); return { f, t, d, w, h }; }
function kill(o) { gl.deleteFramebuffer(o.f); o.t.forEach(t => gl.deleteTexture(t)); if (o.d) gl.deleteTexture(o.d); }
const SHN = 4096, shad = [0, 1, 2].map(() => { const o = fbo(SHN, SHN, [], true); gl.bindTexture(gl.TEXTURE_2D, o.d); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR); return o; });
const qvao = gl.createVertexArray();
function quad(k, dst, o) { gl.bindFramebuffer(gl.FRAMEBUFFER, dst ? dst.f : null); gl.viewport(0, 0, dst ? dst.w : cv.width, dst ? dst.h : cv.height); gl.disable(gl.DEPTH_TEST); gl.disable(gl.BLEND); gl.disable(gl.CULL_FACE); use(k, o); gl.bindVertexArray(qvao); gl.drawArrays(gl.TRIANGLES, 0, 3); if (DBGQ) { const e = gl.getError(); if (e) log("quad " + k + " err " + e); } }
let DBGQ = false;

// ------------------------------------------------------------------ light and mood
const hx = s => { if (Array.isArray(s)) return s; const n = parseInt(s.slice(1), 16); return [n >> 16, n >> 8 & 255, n & 255].map(v => Math.pow(v / 255, 2.2)); };
const MOODS = {
  gold:   { sunEl: 14, sun: "#ffc27a", sunI: 3.6, zen: "#4a78b8", hor: "#ffd9a0", fogC: "#d9b48c", fogS: "#ffce86", ambU: "#8fa6d0", ambD: "#7a5a40", ambI: .62, cloud: .55 },
  day:    { sunEl: 42, sun: "#fff0d0", sunI: 3.4, zen: "#2f6fc4", hor: "#bfe0f5", fogC: "#a9cbe4", fogS: "#f2ecd2", ambU: "#9cc0ee", ambD: "#6a6a4c", ambI: .7, cloud: .5 },
  dawn:   { sunEl: 9, sun: "#ffb08a", sunI: 3.0, zen: "#5a6cae", hor: "#ffc4b0", fogC: "#c9a6b4", fogS: "#ffcaa4", ambU: "#94a0d4", ambD: "#705a68", ambI: .66, cloud: .5 },
  dusk:   { sunEl: 5, sun: "#ff7a44", sunI: 2.8, zen: "#2c2f68", hor: "#ff9a62", fogC: "#8c5a74", fogS: "#ff9450", ambU: "#6f74b8", ambD: "#553848", ambI: .56, cloud: .6 },
  night:  { sunEl: 34, sun: "#9fc0ff", sunI: 1.15, zen: "#070d26", hor: "#29406e", fogC: "#1f3358", fogS: "#4a6a9c", ambU: "#3d5a9c", ambD: "#182238", ambI: .5, cloud: .35, stars: 1, night: 1, lamp: 1.6 },
  storm:  { sunEl: 28, sun: "#c8d4dc", sunI: 1.7, zen: "#39434f", hor: "#9aa8ae", fogC: "#7f8d95", fogS: "#b4bdbd", ambU: "#8a9cae", ambD: "#4c5048", ambI: .75, cloud: .95 },
  mist:   { sunEl: 20, sun: "#f4e6c0", sunI: 2.2, zen: "#7f9fa8", hor: "#dfe6d6", fogC: "#b4c4bc", fogS: "#f3ecce", ambU: "#a4bcc0", ambD: "#5e6a56", ambI: .75, cloud: .7, fog: 1.9 },
  gloom:  { sunEl: 24, sun: "#a9bcd8", sunI: 1.5, zen: "#1c2740", hor: "#566c88", fogC: "#34455c", fogS: "#7d92a8", ambU: "#51688c", ambD: "#262c34", ambI: .62, cloud: .8, lamp: 1.4, fog: 1.3 },
  plague: { sunEl: 17, sun: "#ffc878", sunI: 2.5, zen: "#5a5a38", hor: "#d8b468", fogC: "#a08a52", fogS: "#f0c46c", ambU: "#8c8a62", ambD: "#4a4028", ambI: .62, cloud: .8, fog: 1.4 },
  ember:  { sunEl: 13, sun: "#ff8a4a", sunI: 2.7, zen: "#2c1a22", hor: "#c4502c", fogC: "#7c3626", fogS: "#ff7a38", ambU: "#7c4c4c", ambD: "#6a2c18", ambI: .6, cloud: .85, fog: 1.4, lamp: 1.5 },
  fel:    { sunEl: 20, sun: "#d6e88a", sunI: 2.2, zen: "#1e3420", hor: "#8cae50", fogC: "#4c6a3a", fogS: "#b4d060", ambU: "#5e8058", ambD: "#3a4a20", ambI: .62, cloud: .75, fog: 1.4 },
  snow:   { sunEl: 19, sun: "#ffe2bc", sunI: 3.0, zen: "#3f74bc", hor: "#dbe8f6", fogC: "#b0c8e2", fogS: "#ffe6c4", ambU: "#90b2e6", ambD: "#7c8cb0", ambI: .72, cloud: .5 },
  jungle: { sunEl: 34, sun: "#ffeeb4", sunI: 3.1, zen: "#3a90b0", hor: "#cdebc8", fogC: "#8fc0a4", fogS: "#eef0b4", ambU: "#8cc8b4", ambD: "#48603a", ambI: .66, cloud: .5, fog: 1.35 },
  elf:    { sunEl: 17, sun: "#ffc4e0", sunI: 2.3, zen: "#2c2a70", hor: "#c49ae0", fogC: "#7c6cb4", fogS: "#eab4e4", ambU: "#7a80d0", ambD: "#40346c", ambI: .66, cloud: .5, stars: .5, lamp: 1.3, fog: 1.3 },
  desert: { sunEl: 25, sun: "#ffdca0", sunI: 3.1, zen: "#2f78c8", hor: "#f0d0a4", fogC: "#cfa880", fogS: "#ffe2a4", ambU: "#9cb4dc", ambD: "#a07848", ambI: .62, cloud: .35 },
};
const NUM = (v, d) => v == null ? d : v;

async function render(J) {
  DBGQ = !!J.debug; const t0 = performance.now(), W = J.w || 960, H = J.h || 672, SS = J.ss || 2, map = J.map || 0; const M = Object.assign({}, MOODS[J.mood || "gold"], J.light || {});
  const fov = (J.fov || 42) * Math.PI / 180, far = J.far || 2600, detR = J.detail || 620, objR = J.objects || 1300;
  // the terrain round the camera
  const at = J.eye || J.at, look0 = J.look || J.at, tm = new Map(), need = []; const tr = Math.ceil(far / TILE), ex = Math.floor((C0 - at[1]) / TILE), ey = Math.floor((C0 - at[0]) / TILE);
  for (let y = ey - tr; y <= ey + tr; y++) for (let x = ex - tr; x <= ex + tr; x++) { if (x < 0 || y < 0 || x > 63 || y > 63) continue; const cx = C0 - (y + .5) * TILE, cy = C0 - (x + .5) * TILE, d = Math.hypot(cx - at[0], cy - at[1]) - TILE * .7; if (d > far) continue; need.push(tiles.get(`${map}/${x}/${y}/${d < detR ? 1 : 0}`).then(t => { if (t) tm.set(x + "," + y, t); })); }
  await Promise.all(need); if (!tm.size && !J.nowhere) throw Error("no terrain there");
  // the camera: eye/look in world coordinates; a third number given as {"up":h} (or left out) is measured from the ground
  const zAt = (p, d) => { const g = ground(tm, p[0], p[1]); return p.length > 2 && typeof p[2] == "number" ? p[2] : (g == null ? 0 : g) + (p[2] && p[2].up != null ? p[2].up : d); };
  let eye, look; const rad = a => a * Math.PI / 180;
  if (J.at) { const c = [J.at[0], J.at[1], zAt(J.at, 6)], a = rad(J.yaw || 0), p = rad(NUM(J.pitch, 12)), D = J.dist || 80; look = c; eye = [c[0] + Math.cos(a) * Math.cos(p) * D, c[1] + Math.sin(a) * Math.cos(p) * D, c[2] + Math.sin(p) * D]; const g = ground(tm, eye[0], eye[1]); if (g != null && eye[2] < g + NUM(J.minUp, 2.2)) eye[2] = g + NUM(J.minUp, 2.2); }
  else { eye = [at[0], at[1], zAt(at, 3)]; look = [look0[0], look0[1], zAt(look0, 3)]; }
  const VM = lookAt(eye, look, [Math.sin(rad(J.roll || 0)) * .2, 0, 1]), near = J.near || .6, PM = persp(fov, W / H, near, far * 1.5);
  if (J.shift) { PM[8] = J.shift[0]; PM[9] = J.shift[1]; }            // (the horizon higher or lower in the picture, with nothing leaning)
  const VP = mmul(PM, VM), IVP = inv(VP); const fw = V.norm(V.sub(look, eye));
  // the objects
  const im = new Map(), iw = new Map(), seen = new Set(), wjobs = [], lamps = [], flames = [], water = []; const hide = new Set(J.hide || []), only = J.nodood;
  const clr = J.clear || 0, seg = V.sub(look, eye), sl = V.len(seg); const blocked = m => { const p = [m[12] - eye[0], m[13] - eye[1], 0], t = Math.max(0, Math.min(NUM(J.clearTo, .8), (p[0] * seg[0] + p[1] * seg[1]) / (sl * sl))); return Math.hypot(p[0] - seg[0] * t, p[1] - seg[1] * t) < clr; };
  const small = [];
  const addM = (fid, m, big) => { if (!fid || hide.has(fid)) return; if (clr && !big && blocked(m)) { small.push([fid, m]); return; } let l = im.get(fid); if (!l) im.set(fid, l = []); l.push(m); };
  const aw = (J.add || []).filter(e => e.wmo), addT = { wi: [], dood: [], wmo: aw.map((e, i) => [e.wmo, "add" + i, e.set || 0]), wm: new Float32Array(aw.flatMap(e => { const s = e.s || 1, a = rad(e.yaw || 0); return [Math.cos(a) * s, Math.sin(a) * s, 0, 0, -Math.sin(a) * s, Math.cos(a) * s, 0, 0, 0, 0, s, 0, e.at[0], e.at[1], zAt(e.at, 0), 1]; })) };   // (a ship or a zeppelin: {"wmo":id,"at":[x,y,z],"yaw":0})
  for (const t of [...tm.values(), addT]) {
    if (t.wi.length) water.push({ v: t.wv, i: t.wi, k: t.wk });
    t.dood.forEach(([f, u], i) => { if (seen.has("d" + u)) return; seen.add("d" + u); const m = t.dm.subarray(i * 16, i * 16 + 16); if (Math.hypot(m[12] - eye[0], m[13] - eye[1]) < objR) addM(f, m); });
    t.wmo.forEach(([f, u, s], i) => { if (seen.has("w" + u) || hide.has(f)) return; seen.add("w" + u); const m = t.wm.subarray(i * 16, i * 16 + 16); if (Math.hypot(m[12] - eye[0], m[13] - eye[1]) > far) return; wjobs.push(wmos.get(f).then(o => { if (!o) return; let l = iw.get(f); if (!l) iw.set(f, l = { o, m: [] }); l.m.push(m);
      if (o.wi.length) { const v = new Float32Array(o.wv.length); for (let q = 0; q < v.length; q += 3) { const r = xf(m, [o.wv[q], o.wv[q + 1], o.wv[q + 2]]); v[q] = r[0]; v[q + 1] = r[1]; v[q + 2] = r[2]; } water.push({ v, i: o.wi, k: o.wk }); }
      const sets = [o.sets[0], s ? o.sets[s] : null]; for (const q of sets) if (q) for (let d = q[0]; d < q[0] + q[1]; d++) { const mm = mmul(m, o.dm.subarray(d * 16, d * 16 + 16)); if (Math.hypot(mm[12] - eye[0], mm[13] - eye[1]) < objR * .7) addM(o.dood[d], mm); } })); }); }
  for (const e of J.add || []) { if (!e.m2) continue; const s = e.s || 1, a = rad(e.yaw || 0), z = zAt(e.at, 0); addM(e.m2, new Float32Array([Math.cos(a) * s, Math.sin(a) * s, 0, 0, -Math.sin(a) * s, Math.cos(a) * s, 0, 0, 0, 0, s, 0, e.at[0], e.at[1], z, 1])); }
  await Promise.all(wjobs); for (const [f, m] of small) { const o = await models.get(f); if (o && o.box[5] * Math.hypot(m[8], m[9], m[10]) + m[14] < Math.min(eye[2], ground(tm, m[12], m[13]) + 3)) addM(f, m, 1); }   // (what's low stays)
  if (NUM(J.grass, 1) > 0) { await geLoad(); strew(tm, eye, NUM(J.grassR, 85), NUM(J.grass, 1), addM); }
  const ms = []; await Promise.all([...im].map(async ([f, l]) => { const o = await models.get(f); if (o && o.bat.length) ms.push({ o, l, f }); }));
  let nInst = 0; for (const e of ms) { const r = Math.max(e.o.rad, 1), keep = e.l.filter(m => { const s = Math.hypot(m[0], m[1], m[2]) * r, d = Math.hypot(m[12] - eye[0], m[13] - eye[1], m[14] - eye[2]); return s / d > .0022 && d - s > near * 1.5; }); e.n = keep.length; const b = new Float32Array(keep.length * 16); keep.forEach((m, i) => b.set(m, i * 16)); gl.bindBuffer(gl.ARRAY_BUFFER, e.o.inst); gl.bufferData(gl.ARRAY_BUFFER, b, gl.STREAM_DRAW); nInst += e.n;
    if (e.o.em.length) for (const m of keep) for (const q of e.o.em) if (q[3] == 4 || q[3] == 1 || q[3] == 2) { const p = xf(m, q); const d = Math.hypot(p[0] - eye[0], p[1] - eye[1], p[2] - eye[2]); if (d < 500) flames.push({ p, d, r: Math.min(e.o.rad, 6), add: q[3] == 4 }); } }
  for (const e of iw.values()) { const b = new Float32Array(e.m.length * 16); e.m.forEach((m, i) => b.set(m, i * 16)); gl.bindBuffer(gl.ARRAY_BUFFER, e.o.inst); gl.bufferData(gl.ARRAY_BUFFER, b, gl.STREAM_DRAW); }
  // light
  const az = NUM(M.sunAz, null) != null ? rad(M.sunAz) : Math.atan2(fw[1], fw[0]) + rad(NUM(J.sunSide, 55)), el = rad(M.sunEl); const sd = [Math.cos(az) * Math.cos(el), Math.sin(az) * Math.cos(el), Math.sin(el)];
  const sc = (c, k) => V.mul(hx(c), k); const fk = NUM(M.fog, 1) * NUM(J.fogK, 1);
  const glowC = hx(M.lampC || "#ffa44a"), lampI = NUM(M.lamp, .55); flames.sort((a, b) => a.d - b.d); const spr = []; const LP = new Float32Array(96), LC = new Float32Array(72); let ln = 0;
  const lit0 = []; for (const f of flames) if (f.add && !lit0.some(q => Math.hypot(q[0] - f.p[0], q[1] - f.p[1], q[2] - f.p[2]) < 3)) { lit0.push(f.p); if (spr.length < 160) spr.push([...f.p, NUM(J.glow, 1) * Math.min(2.6, .8 + f.r * .3), glowC[0] * 1.5 * lampI, glowC[1] * 1.5 * lampI, glowC[2] * 1.5 * lampI, 1]); if (ln < 18) { LP.set([...f.p, 20], ln * 4); LC.set(V.mul(glowC, 1.5 * lampI), ln * 3); ln++; } }
  for (const l of J.lamps || []) { if (ln >= 24) break; const p = [l.at[0], l.at[1], zAt(l.at, 3)], c = hx(l.c || "#ffa44a"), k = NUM(l.i, 2); LP.set([...p, l.r || 25], ln * 4); LC.set(V.mul(c, k), ln * 3); ln++; if (l.s) spr.push([...p, l.s, c[0] * k, c[1] * k, c[2] * k, NUM(l.g, .6)]); }
  const gz = look[2]; const ctr = d => V.add(eye, V.mul(fw, d)); const SM = [[34, 20], [170, 120], [900, 700]].map(([r, d]) => { const k = J.shadowK || 1; r *= k; const c = ctr(d * k); let view = lookAt(V.add(c, V.mul(sd, 1500)), c, [0, 0, 1]); const st = 2 * r / SHN; view[12] = Math.round(view[12] / st) * st; view[13] = Math.round(view[13] / st) * st; return mmul(ortho(-r, r, -r, r, 200, 2900), view); });
  Object.assign(G, { uEye: eye, uSunDir: sd, uSun: sc(M.sun, M.sunI), uAmbUp: sc(M.ambU, M.ambI * 2.6), uAmbDn: sc(M.ambD, M.ambI * 2.3), uFogC: sc(M.fogC, NUM(M.fogI, 1) * .72), uFogS: sc(M.fogS, NUM(M.fogI, 1) * .85), uZen: sc(M.zen, NUM(M.skyI, 1) * .9), uHor: sc(M.hor, NUM(M.skyI, 1) * .72), uFog: [NUM(M.fogStart, 40), fk / NUM(M.fogEnd, 1500), NUM(M.fogPow, 1.25), NUM(M.fogMax, .97)], uFogH: [NUM(M.fogZ, gz - 6), NUM(M.fogLow, .0009) * fk, NUM(M.fogFall, .045), NUM(M.hazeSky, .16)],
    uTime: NUM(J.seed, 1), uNight: M.night || 0, uCloud: M.cloud, uStars: M.stars || 0, uAurora: M.aurora || 0, uShadow: NUM(M.shadow, 1), uS0: SM[0], uS1: SM[1], uS2: SM[2], uSh0: shad[0].d, uSh1: shad[1].d, uSh2: shad[2].d, uLP: null, uClip: 0, uClipZ: 0, uFar: detR });
  const lampsUp = () => { const u = cur.u; if (u.uLP) { gl.uniform4fv(u.uLP.l, LP); gl.uniform3fv(u.uLC.l, LC); gl.uniform1i(u.uLN.l, ln); } };
  const cutOf = b => b.bl == 1 ? .5 : b.bl >= 2 ? .02 : 0;
  DBG = J.debug ? "shadow" : false; gl.getError();
  // shadows
  for (let c = 0; c < 3; c++) { gl.bindFramebuffer(gl.FRAMEBUFFER, shad[c].f); gl.viewport(0, 0, SHN, SHN); gl.enable(gl.DEPTH_TEST); gl.depthMask(true); gl.clear(gl.DEPTH_BUFFER_BIT); gl.disable(gl.CULL_FACE); gl.disable(gl.BLEND); const sv = {}; for (const k in G) sv[k] = G[k]; for (const k of ["uSh0", "uSh1", "uSh2"]) delete G[k]; use("depth", { uVP: SM[c], uInst: 0, uCut: 0, uT: white });
    for (const t of tm.values()) { gl.bindVertexArray(t.vao); gl.drawElements(gl.TRIANGLES, t.rng[510] + t.rng[511], gl.UNSIGNED_INT, 0); } set("uInst", 1);
    for (const [f, e] of iw) { CURM = "wmo " + f; gl.bindVertexArray(e.o.vao); for (const b of e.o.bat) { if (b.bl > 1) continue; set("uCut", b.bl == 1 ? .5 : 0); set("uT", b.tex); gl.drawElementsInstanced(gl.TRIANGLES, b.n, gl.UNSIGNED_INT, b.s * 4, e.m.length); } }
    for (const e of ms) if (e.n) { CURM = "m2 " + e.f + " n " + e.n; gl.bindVertexArray(e.o.vao); for (const b of e.o.bat) { if (b.bl > 2) continue; set("uCut", b.bl ? .45 : 0); set("uT", b.tex); gl.drawElementsInstanced(gl.TRIANGLES, b.n, gl.UNSIGNED_INT, b.s * 4, e.n); } } Object.assign(G, sv); }
  if (DBG) DBG = "solid";
  // one pass over everything solid
  const w2 = Math.round(W * SS), h2 = Math.round(H * SS); const main = fbo(w2, h2, [gl.RGBA16F, gl.RGBA8], true), refl = fbo(w2 >> 1, h2 >> 1, [gl.RGBA16F, gl.RGBA8], true);
  function solids(vp, dst, detail) { gl.bindFramebuffer(gl.FRAMEBUFFER, dst.f); gl.viewport(0, 0, dst.w, dst.h); gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.depthMask(true); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); gl.disable(gl.BLEND); gl.disable(gl.CULL_FACE);
    use("terr", { uVP: vp }); lampsUp();
    for (const t of tm.values()) { gl.bindVertexArray(t.vao); set("uMap", t.mt || white); if (t.lay && detail) { set("uA", t.alpha); for (let k = 0; k < 256; k++) { const [s, n] = [t.rng[k * 2], t.rng[k * 2 + 1]]; if (!n) continue; const L = t.layers[k]; set("uNLay", L.length); set("uCh", [k % 16, k >> 4]); const ts = [1, 1, 1, 1], hs = [0, 0, 0, 0], ho = [1, 1, 1, 1]; for (let i = 0; i < 4; i++) { const q = L[i] && t.lay[L[i][0]]; set("uT" + i, q && q.d || white); set("uH" + i, q && q.h || white); if (q) { ts[i] = q.s; hs[i] = q.h ? q.hs : 0; ho[i] = q.h ? q.ho : 1; } } set("uTS", ts); set("uHS", hs); set("uHO", ho); gl.drawElements(gl.TRIANGLES, n, gl.UNSIGNED_INT, s * 4); } } else { set("uNLay", 0); gl.drawElements(gl.TRIANGLES, t.rng[510] + t.rng[511], gl.UNSIGNED_INT, 0); } }
    use("mesh", { uVP: vp, uTint: [1, 1, 1], uInt: NUM(M.indoor, 1) }); lampsUp();
    for (const e of iw.values()) { gl.bindVertexArray(e.o.vao); for (const b of e.o.bat) { if (b.bl > 1) continue; set("uCut", b.bl == 1 ? .5 : 0); set("uTrans", 0); set("uExt", b.ext); set("uAl", 1); set("uUnlit", 0); set("uGlow", b.fl & 16 ? 2.2 * lampI : 0); set("uT", b.tex); gl.drawElementsInstanced(gl.TRIANGLES, b.n, gl.UNSIGNED_INT, b.s * 4, e.m.length); } }
    for (const e of ms) if (e.n) { gl.bindVertexArray(e.o.vao); gl.vertexAttrib4f(3, .5, .5, .5, 1); for (const b of e.o.bat) { if (b.bl > 1) continue; set("uCut", b.bl ? .42 : 0); set("uTrans", b.bl && b.fl & 4 ? .8 : 0); set("uExt", 1); set("uAl", 1); set("uTint", b.col); set("uUnlit", b.fl & 1); set("uGlow", b.fl & 1 ? 1.1 + lampI * .5 : 0); set("uT", b.tex); gl.drawElementsInstanced(gl.TRIANGLES, b.n, gl.UNSIGNED_INT, b.s * 4, e.n); } } }
  function skyPass(vp, dst) { gl.bindFramebuffer(gl.FRAMEBUFFER, dst.f); gl.viewport(0, 0, dst.w, dst.h); gl.enable(gl.DEPTH_TEST); gl.depthMask(false); gl.disable(gl.BLEND); use("sky", { uIVP: inv(vp) }); gl.bindVertexArray(qvao); gl.drawArrays(gl.TRIANGLES, 0, 3); }
  function clear2(vp) { gl.enable(gl.BLEND); gl.depthMask(false); use("mesh", { uVP: vp, uTint: [1, 1, 1], uInt: NUM(M.indoor, 1) }); lampsUp(); gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ZERO, gl.ONE); gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.NONE]);
    for (const e of iw.values()) { gl.bindVertexArray(e.o.vao); for (const b of e.o.bat) { if (b.bl != 2) continue; set("uCut", .02); set("uTrans", 0); set("uExt", b.ext); set("uAl", 1); set("uUnlit", 0); set("uGlow", 0); set("uT", b.tex); gl.drawElementsInstanced(gl.TRIANGLES, b.n, gl.UNSIGNED_INT, b.s * 4, e.m.length); } }
    for (const e of ms) if (e.n) { gl.bindVertexArray(e.o.vao); gl.vertexAttrib4f(3, .5, .5, .5, 1); for (const b of e.o.bat) { if (b.bl != 2) continue; set("uCut", .02); set("uTrans", .4); set("uExt", 1); set("uAl", b.al); set("uTint", b.col); set("uUnlit", b.fl & 1); set("uGlow", b.fl & 1 ? 1 : 0); set("uT", b.tex); gl.drawElementsInstanced(gl.TRIANGLES, b.n, gl.UNSIGNED_INT, b.s * 4, e.n); } }
    gl.blendFunc(gl.ONE, gl.ONE); use("add", { uVP: vp }); for (const e of ms) if (e.n) { gl.bindVertexArray(e.o.vao); for (const b of e.o.bat) { if (b.bl != 3 && b.bl != 4) continue; set("uAl", b.al * NUM(J.addK, 1)); set("uTint", b.col); set("uT", b.tex); gl.drawElementsInstanced(gl.TRIANGLES, b.n, gl.UNSIGNED_INT, b.s * 4, e.n); } } }
  // the water's mirror: at the height of the water surface most in view
  let rz = null; { const votes = new Map(); for (const w of water) for (let q = 0; q < w.k.length; q++) { if (w.k[q] > 1) continue; const i = w.i[q * 6] * 3, p = [w.v[i], w.v[i + 1], w.v[i + 2]], d = V.sub(p, eye), l = V.len(d); if (l > 900 || V.dot(d, fw) < l * .45) continue; const z = Math.round(p[2] * 2) / 2; votes.set(z, (votes.get(z) || 0) + 1 / (30 + l) / (30 + l)); } let b = 0; for (const [z, n] of votes) if (n > b) { b = n; rz = z; } }
  if (rz != null && eye[2] > rz) { const R = new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, -1, 0, 0, 0, 2 * rz, 1]), rvp = mmul(VP, R); G.uClip = 1; G.uClipZ = rz - .15; solids(rvp, refl, false); G.uClip = 0; }
  solids(VP, main, true); skyPass(VP, main);
  if (DBG) { const e = gl.getError(); if (e) log("before water " + e); DBG = "water"; }
  // water
  const wbuf = []; if (water.length) { const cp = fbo(w2, h2, [gl.RGBA16F], true); gl.bindFramebuffer(gl.READ_FRAMEBUFFER, main.f); gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, cp.f); gl.readBuffer(gl.COLOR_ATTACHMENT0); gl.blitFramebuffer(0, 0, w2, h2, 0, 0, w2, h2, gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT, gl.NEAREST);
    gl.bindFramebuffer(gl.FRAMEBUFFER, main.f); gl.enable(gl.DEPTH_TEST); gl.depthMask(true); gl.disable(gl.BLEND); use("water", { uVP: VP, uRefl: refl.t[0], uDepth: cp.d, uCol: cp.t[0], uRes: [w2, h2], uNF: [near, far * 1.5], uWat: hx(M.water || "#0c3a4c"), uWatS: hx(M.shallow || "#2f8a8a"), uWave: NUM(M.wave, .3), uReflZ: rz == null ? -1e5 : rz, uFoam: NUM(M.foam, .7) });
    for (const w of water) { const n = w.k.length * 6, p = new Float32Array(n * 4); for (let q = 0; q < n; q++) { const i = w.i[q] * 3; p[q * 4] = w.v[i]; p[q * 4 + 1] = w.v[i + 1]; p[q * 4 + 2] = w.v[i + 2]; p[q * 4 + 3] = w.k[q / 6 | 0]; } const a = gl.createVertexArray(); gl.bindVertexArray(a); const b = vbuf(p, 0, 3, gl.FLOAT, false, 16, 0); gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 1, gl.FLOAT, false, 16, 12); gl.drawArrays(gl.TRIANGLES, 0, n); gl.deleteVertexArray(a); gl.deleteBuffer(b); } kill(cp); }
  if (DBG) { const e = gl.getError(); if (e) log("after water " + e); DBG = "clear"; }
  clear2(VP);
  if (DBG) { const e = gl.getError(); if (e) log("after clear " + e); }
  if (spr.length) { const dc = fbo(w2, h2, [], true); gl.bindFramebuffer(gl.READ_FRAMEBUFFER, main.f); gl.bindFramebuffer(gl.DRAW_FRAMEBUFFER, dc.f); gl.blitFramebuffer(0, 0, w2, h2, 0, 0, w2, h2, gl.DEPTH_BUFFER_BIT, gl.NEAREST); gl.bindFramebuffer(gl.FRAMEBUFFER, main.f); use("spr", { uVP: VP, uR: [VM[0], VM[4], VM[8]], uU: [VM[1], VM[5], VM[9]], uDepth: dc.d, uRes: [w2, h2], uNF: [near, far * 1.5] }); const a = gl.createVertexArray(); gl.bindVertexArray(a); const b = vbuf(new Float32Array(spr.flat()), 0, 4, gl.FLOAT, false, 32, 0); gl.vertexAttribDivisor(0, 1); gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 4, gl.FLOAT, false, 32, 16); gl.vertexAttribDivisor(1, 1); gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, spr.length); gl.deleteVertexArray(a); gl.deleteBuffer(b); kill(dc); }
  gl.bindFramebuffer(gl.FRAMEBUFFER, main.f); gl.drawBuffers([gl.COLOR_ATTACHMENT0, gl.COLOR_ATTACHMENT1]); gl.depthMask(true); gl.disable(gl.BLEND);
  if (J.debug) { const e = gl.getError(); if (e) log("after sprites " + e); DBG = false; }
  // the finish
  let stats = ""; if (J.stats) { const n = 32, q = fbo(n, n, [gl.RGBA32F]); quad("dst", q, { uD: main.d, uNF: [near, far * 1.5] }); const b = new Float32Array(n * n * 4); gl.readPixels(0, 0, n, n, gl.RGBA, gl.FLOAT, b); kill(q); let nr = 0, sk = 0, mid = 0; const D = V.len(V.sub(look, eye)); for (let i = 0; i < n * n; i++) { const d = b[i * 4]; if (d > far * 1.4) sk++; else if (d < D * .3) nr++; const x = i % n, y = i / n | 0; if (x > 10 && x < 22 && y > 8 && y < 24 && d < D * .55) mid++; } stats = JSON.stringify({ near: nr / n / n, sky: sk / n / n, block: mid / 165, eye, look }); }
  for (const k in G) delete G[k]; const q4w = w2 >> 2, q4h = h2 >> 2; const ao = fbo(w2 >> 1, h2 >> 1, [gl.RGBA8]), ao2 = fbo(w2 >> 1, h2 >> 1, [gl.RGBA8]), b1 = fbo(q4w, q4h, [gl.RGBA16F]), b2 = fbo(q4w, q4h, [gl.RGBA16F]), ry = fbo(q4w, q4h, [gl.RGBA16F]), cmp = fbo(w2, h2, [gl.RGBA8]), out = fbo(W, H, [gl.RGBA8]), ten = fbo(W, H, [gl.RGBA16F]), ten2 = fbo(W, H, [gl.RGBA16F]), ku = fbo(W, H, [gl.RGBA8]);
  quad("ssao", ao, { uD: main.d, uN: main.t[1], uRes: [w2, h2], uNF: [near, far * 1.5], uIP: inv(PM), uV: VM, uAO: NUM(J.ao, 1) }); quad("blur", ao2, { uC: ao.t[0], uDir: [.6 / ao.w, 0] }); quad("blur", ao, { uC: ao2.t[0], uDir: [0, .6 / ao.h] });
  quad("bright", b1, { uC: main.t[0], uThr: NUM(M.bloomAt, 1.1) }); for (const s of [1, 2.2, 4]) { quad("blur", b2, { uC: b1.t[0], uDir: [s / q4w, 0] }); quad("blur", b1, { uC: b2.t[0], uDir: [0, s / q4h] }); }
  const sp = mmul(VP, new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])), S = [eye[0] + sd[0] * 1e4, eye[1] + sd[1] * 1e4, eye[2] + sd[2] * 1e4], sw = sp[3] * S[0] + sp[7] * S[1] + sp[11] * S[2] + sp[15], sx = (sp[0] * S[0] + sp[4] * S[1] + sp[8] * S[2] + sp[12]) / sw * .5 + .5, sy = (sp[1] * S[0] + sp[5] * S[1] + sp[9] * S[2] + sp[13]) / sw * .5 + .5;
  quad("rays", ry, { uC: main.t[0], uD: main.d, uSP: [sx, sy], uOn: sw > 0 ? Math.max(0, 1 - Math.max(0, Math.hypot(sx - .5, sy - .5) - .5) * .8) : 0 }); 
  quad("comp", cmp, { uC: main.t[0], uAOt: ao.t[0], uB: b1.t[0], uR: ry.t[0], uBloom: NUM(M.bloom, .5), uRays: NUM(M.rays, .45), uRes: [w2, h2], uFocus: J.focus || [.5, .5, .6, .35], uExp: NUM(J.exp, NUM(M.exp, 1)), uSat: NUM(J.sat, NUM(M.sat, 1.12)), uCon: NUM(J.con, NUM(M.con, .16)), uVig: NUM(J.vig, .32), uTintS: M.tintS ? hx(M.tintS).map(v => v * .12) : [0, .004, .014], uTintH: M.tintH ? hx(M.tintH).map(v => v * .08) : [.016, .008, 0] });
  gl.bindTexture(gl.TEXTURE_2D, cmp.t[0]); quad("blur", out, { uC: cmp.t[0], uDir: [.09 / W, .09 / H] });
  const pr = NUM(J.paint, 4.5); quad("tens", ten, { uC: out.t[0], uRes: [W, H] }); quad("blur", ten2, { uC: ten.t[0], uDir: [.7 / W, 0] }); quad("blur", ten, { uC: ten2.t[0], uDir: [0, .7 / H] });
  if (pr > 0) quad("kuwa", ku, { uC: out.t[0], uE: ten.t[0], uRes: [W, H], uRad: pr }); cv.width = W; cv.height = H; quad("fin", null, { uC: out.t[0], uB: pr > 0 ? ku.t[0] : out.t[0], uRes: [W, H], uMixP: pr > 0 ? .85 : 0, uSharp: NUM(J.sharp, .55), uGrain: .012 });
  [main, refl, ao, ao2, b1, b2, ry, cmp, out, ten, ten2, ku].forEach(kill); gl.finish();
  const png = await new Promise(r => cv.toBlob(r, "image/png")); await models.trim(); await wmos.trim(); await tiles.trim(); await texs.trimT();
  const er = gl.getError(); log(`${J.name || ""} ${W}x${H} ${Math.round(performance.now() - t0)}ms tiles ${tm.size} models ${ms.length}/${nInst} wmo ${iw.size} water ${water.length} mirror ${rz} lamps ${ln} eye ${eye.map(v => v.toFixed(1))} look ${look.map(v => v.toFixed(1))}${er ? " GLERR " + er : ""}`);
  return { png, stats };
}
const PID = Math.random().toString(36).slice(2);
(async () => { log("page up: " + gl.getParameter(gl.VERSION)); const v0 = await (await fetch("/ver")).text(); for (;;) { let j = null; try { if (await (await fetch("/ver")).text() != v0) { location.reload(); return; } } catch (e) {} try { j = await (await fetch("/job/" + PID)).json(); } catch (e) { await new Promise(r => setTimeout(r, 1500)); continue; } if (!j) continue; try { const b = await render(j); await fetch("/result/" + j._id, { method: "POST", headers: { "Content-Type": "image/png", "X-Stats": b.stats }, body: b.png }); } catch (e) { log("fail " + e.stack); await fetch("/result/" + j._id, { method: "POST", headers: { "Content-Type": "text/plain" }, body: String(e.stack || e) }); } } })();
