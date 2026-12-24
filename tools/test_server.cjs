// Eigener Server mit Bots, hartem Abbruch und Neustart. Aufruf: node tools/test_server.cjs [bots=16] [seconds=20]
// Mit exe=<Pfad> läuft als Server die gebaute Windows-Version statt des Projekts.
// Mit ai=on bots=4: Gespräche mit dem echten Modell (braucht Ollama), ohne Mikrofon und Stimmen.
// Dazu voice=on: auch Spracherkennung und Stimmen, gemessen bis zum ersten hörbaren Satz.
const { spawn } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const run = path.join(root, 'build', 'qa', Date.now() + '-server-' + process.pid);
const args = Object.fromEntries(process.argv.slice(2).map(a => a.split('=')));
const bots = args.bots || '16', seconds = args.seconds || '20', port = args.port || '7801', live = args.ai === 'on', voice = live && args.voice === 'on';
const exe = process.platform === 'win32' ? 'godot_console.exe' : 'godot';
const logs = {};
fs.mkdirSync(run, {recursive: true});

function godot(name, list, home, packaged = '') {
  const data = path.join(run, home);
  fs.mkdirSync(data, {recursive: true});
  const child = spawn(packaged || exe, packaged ? ['--headless', ...list] : ['--headless', '--path', root, ...list], {cwd: root, windowsHide: true, env: {...process.env, APPDATA: data, XDG_DATA_HOME: data}});
  logs[name] = '';
  for (const stream of [child.stdout, child.stderr]) stream.on('data', d => { logs[name] += d; });
  child.done = new Promise(ok => child.on('close', ok));
  return child;
}
const wait = ms => new Promise(ok => setTimeout(ok, ms));
// Die Konsolen-EXE startet Godot als Kindprozess: genau diesen Baum beenden
function stop(child) {
  if (process.platform === 'win32') spawn('taskkill', ['/PID', String(child.pid), '/T', '/F'], {windowsHide: true});
  else child.kill('SIGKILL');
  return child.done;
}
async function server(name) {
  if (live && !voice) {
    const home = path.join(run, 'server', 'Godot', 'app_userdata', 'The Valley That Remembers');
    fs.mkdirSync(home, {recursive: true});
    fs.writeFileSync(path.join(home, 'ai.cfg'), '[stt]\nadapter="mock"\n[tts]\nadapter="mock"\n');
  }
  const child = godot(name, [...(args.exe ? [] : ['res://scenes/main3d.tscn']), '--', 'server', live ? 'ai=on' : 'ai=off', 'port=' + port, 'max=' + bots, 'world=qa', 'report=5'], 'server', args.exe ? path.resolve(args.exe) : '');
  for (let i = 0; i < 300 && !logs[name].includes('valley open'); i++) await wait(100);
  if (!logs[name].includes('valley open')) throw Error('Server did not start\n' + logs[name]);
  return child;
}
async function players(phase) {
  const child = godot(phase, ['res://tests/bots/server_bots.tscn', '--', 'phase=' + phase, 'port=' + port, 'bots=' + bots, 'seconds=' + seconds], 'bots');
  // Betreiber: ruft den Winter aus, sobald die Bots so weit sind
  const winter = setInterval(() => {
    if (!logs[phase].includes('WINTER PLEASE')) return;
    clearInterval(winter);
    fs.writeFileSync(path.join(run, 'server', 'Godot', 'app_userdata', 'The Valley That Remembers', 'server', 'qa.winter'), '');
  }, 200);
  const timer = setTimeout(() => stop(child), 150000);
  await child.done;
  clearInterval(winter);
  clearTimeout(timer);
}
(async () => {
  let running;
  try {
    running = await server('server1');
    await players(voice ? 'voice' : live ? 'talk' : 'play');
    if (!live) {
      await stop(running);  // mitten im Betrieb, ohne Abmelden
      running = await server('server2');
      await players('return');
    }
  } finally {
    if (running) await stop(running);
    for (const name in logs) fs.writeFileSync(path.join(run, name + '.log'), logs[name]);
  }
  let bad = 0;
  for (const name in logs) {
    for (const line of logs[name].split(/\r?\n/)) {
      if (/^(PASS|FAIL|RESULT|MEASURED|LOAD|  +\d+ ms)/.test(line)) console.log(line);
      if (/^FAIL|SCRIPT ERROR/.test(line)) bad++;
      if (/SCRIPT ERROR|^ERROR/.test(line)) console.log(name, line);
    }
  }
  for (const phase of live ? [voice ? 'voice' : 'talk'] : ['play', 'return']) if (!/^RESULT: 0 failure/m.test(logs[phase] || '')) bad++;
  console.log('Logs', path.relative(root, run), bad ? 'SERVER TEST FAILED' : 'SERVER TEST OK');
  process.exitCode = bad ? 1 : 0;
})().catch(error => { console.error(error); process.exitCode = 1; });
