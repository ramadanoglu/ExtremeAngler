// Runs the Lua unit tests in .tools/tests/*_test.lua with the fengari Lua VM.
// Data.lua and Logic.lua are loaded like WoW loads them: as chunks called with
// ("ExtremeAngler", ns). Test files define global functions named test_*.
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");

const root = path.resolve(__dirname, "..");
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);

function run(code, name) {
  if (lauxlib.luaL_loadbuffer(L, to_luastring(code), null, to_luastring(name)) !== lua.LUA_OK ||
      lua.lua_pcall(L, 0, lua.LUA_MULTRET, 0) !== lua.LUA_OK) {
    console.error(lua.lua_tojsstring(L, -1));
    process.exit(1);
  }
}

run("ns = {}", "init");
for (const mod of ["Data", "Logic"]) {
  const file = path.join(root, "ExtremeAngler", mod + ".lua");
  if (!fs.existsSync(file)) continue;
  const src = fs.readFileSync(file, "utf8");
  run(`local chunk = assert((loadstring or load)(${JSON.stringify(src)}, "@${mod}.lua")); chunk("ExtremeAngler", ns)`, mod);
}
// Every addon module's source, for tests that load one with stubs: load_module("Map")
run("__src = {}", "src");
for (const f of fs.readdirSync(path.join(root, "ExtremeAngler")).filter(f => f.endsWith(".lua"))) {
  run(`__src[${JSON.stringify(f.slice(0, -4))}] = ${JSON.stringify(fs.readFileSync(path.join(root, "ExtremeAngler", f), "utf8"))}`, "src");
}
run(`function load_module(name) assert((loadstring or load)(__src[name], "@" .. name .. ".lua"))("ExtremeAngler", ns) end`, "loader");
run(`Logic = ns.Logic
function eq(a, b, msg)
  if a ~= b then error((msg and msg .. ": " or "") .. "expected " .. tostring(b) .. ", got " .. tostring(a), 2) end
end`, "helpers");

let failed = 0, passed = 0;
for (const f of fs.readdirSync(path.join(__dirname, "tests")).filter(f => f.endsWith("_test.lua")).sort()) {
  run(fs.readFileSync(path.join(__dirname, "tests", f), "utf8"), f);
}
run(`__names = {} for k, v in pairs(_G) do if type(k) == "string" and k:match("^test_") and type(v) == "function" then __names[#__names + 1] = k end end table.sort(__names)`, "collect");
lua.lua_getglobal(L, to_luastring("__names"));
const n = lua.lua_rawlen(L, -1);
const names = [];
for (let i = 1; i <= n; i++) { lua.lua_rawgeti(L, -1, i); names.push(lua.lua_tojsstring(L, -1)); lua.lua_pop(L, 1); }
lua.lua_pop(L, 1);
for (const name of names) {
  lua.lua_getglobal(L, to_luastring(name));
  if (lua.lua_pcall(L, 0, 0, 0) === lua.LUA_OK) { passed++; console.log("ok   " + name); }
  else { failed++; console.log("FAIL " + name + ": " + lua.lua_tojsstring(L, -1)); lua.lua_pop(L, 1); }
}
console.log(`${passed} passed, ${failed} failed`);
process.exit(failed || !names.length ? 1 : 0);
