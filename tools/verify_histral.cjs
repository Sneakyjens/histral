// Offline-Prüfung mit eigenem Benutzerordner pro Lauf. Keine zusätzlichen Pakete.
const { spawnSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const groups = {
  rooms: 'rooms room_memory fieldwork firewood residents well_talk well_outcome landscape pacts branches terrain_walk situation economy flow3d',
  dialogue: 'claim_language understanding dialogue_flow trade promise quest valley_story session',
  ui: 'guide pause audio flow3d travel',
  all: 'daybook conversation_queue online ui_line audio claim_language understanding combat combat3d dialogue_flow ecology economy fauna flow3d guide model_paths nature_coupling pause menu_view jump gait poses promise quest rooms room_memory fieldwork firewood residents well_talk well_outcome landscape pacts branches rules session situation stt terrain_walk trade travel tts valley_story wolf_bridge world skills projects road pack revive winter'
};
const group = process.argv[2] || 'rooms';
if (!Object.hasOwn(groups, group)) throw Error('Expected rooms, dialogue, ui or all');
const run = path.join(root, 'build', 'qa', Date.now() + '-' + group + '-' + process.pid);
fs.mkdirSync(run, {recursive: true});
console.log('Logs', path.relative(root, run));
const cases = groups[group].split(' ');
for (const name of cases) {
  const res = spawnSync(process.platform === 'win32' ? 'godot_console.exe' : 'godot',
    ['--headless', '--path', root, '--quit-after', '2200', 'res://tests/' + name + '_test.tscn'],
    {cwd:root, windowsHide:true, encoding:'utf8', timeout:90000, env:{...process.env, APPDATA:run, XDG_DATA_HOME:run}});
  const log = [res.stdout, res.stderr, res.error?.message].join('\n');
  fs.writeFileSync(path.join(run, name + '.log'), log);
  const end = name === 'model_paths' ? /^PASS\s+whisper server found/m : /^RESULT: 0 failure/m;
  const bad = log.split(/\r?\n/).filter(s => /^FAIL\b|SCRIPT ERROR|ERROR:|leaked at exit|resources still in use/.test(s));
  if (res.status !== 0 || !end.test(log) || bad.length) {
    console.error('FAIL', name, res.status, res.error?.message || bad.slice(0, 4).join('\n'));
    process.exitCode = 1;
    if (res.error?.code === 'ENOENT') break;
  } else console.log('PASS', name);
}
if (!process.exitCode) console.log('RESULT', group, 'OK', cases.length);
