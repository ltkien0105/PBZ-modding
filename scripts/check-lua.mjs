import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const require = createRequire(new URL('../tools/lua-check/package.json', import.meta.url));
const parser = require('luaparse');
const { lua, lauxlib, lualib, to_luastring } = require('fengari');
const sources = ['../mod/PBZInventoryEditor/Scripts/', '../others/PBZSkillTreeLab/Scripts/'];
for (const relative of sources) {
  const source = new URL(relative, import.meta.url);
  // The Skill Tree Lab is optional: checkouts without others/ still check the inventory mod.
  if (!existsSync(source)) { console.log(`Lua sources not present, skipped: ${relative}`); continue; }
  for (const name of readdirSync(source).filter(name => name.endsWith('.lua'))) {
    parser.parse(readFileSync(new URL(name, source), 'utf8'), { luaVersion: '5.3' });
    console.log(`Lua syntax passed: ${relative}${name}`);
  }
}
const testRoot = new URL('../tests/', import.meta.url);
for (const filename of readdirSync(testRoot).filter(name => name.endsWith('.test.lua')).sort()) {
  const test = new URL(filename, testRoot);
  parser.parse(readFileSync(test, 'utf8'), { luaVersion: '5.3' });
  const state = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(state);
  const result = lauxlib.luaL_dofile(state, to_luastring(fileURLToPath(test)));
  if (result !== lua.LUA_OK) {
    const message = lua.lua_tojsstring(state, -1);
    lua.lua_close(state);
    throw new Error(message);
  }
  lua.lua_close(state);
}
console.log('Executed real pure policy/view functions under Fengari (Lua 5.3). UE4SS runtime validation still required.');
