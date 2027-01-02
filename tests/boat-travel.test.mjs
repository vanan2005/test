import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { LuauState } from 'luau-web';
import { luauparser } from 'luau-parser';

const main = fs.readFileSync(new URL('../andepzai.lua', import.meta.url), 'utf8');
for (const name of ['andepzai.lua', 'andepzai_scan.lua']) {
    luauparser.parse(fs.readFileSync(new URL(`../${name}`, import.meta.url), 'utf8'));
    console.log(`[PARSE][OK] ${name}`);
}
const begin = main.indexOf('-- AZ_BOAT_TRAVEL_BEGIN');
const end = main.indexOf('-- AZ_BOAT_TRAVEL_END', begin);
if (begin < 0 || end < 0) throw new Error('BoatTravel source markers missing');
const controller = main.slice(begin, end);
const extract = (start, next) => {
    const first = main.indexOf(start);
    const last = main.indexOf(next, first + start.length);
    if (first < 0 || last < 0) throw new Error(`Missing feature source: ${start}`);
    return main.slice(first, last).trim();
};
const features = [
    extract('Leviathan.HostBoat = function()', 'Leviathan.FreeSeat = function('),
    extract('Leviathan.FreeSeat = function(', 'Leviathan.HostHarpoon = function('),
    extract('Leviathan.MultiLeviathan = function(', 'Leviathan.Players = function('),
    extract('Leviathan.FindHostBoat = function()', 'Leviathan.FindDrives = function()'),
    extract('Leviathan.FindDrives = function()', 'Leviathan.FindReady = function()'),
].join('\n');
const tests = fs.readFileSync(new URL('boat-travel.spec.luau', import.meta.url), 'utf8');
const source = tests.replace('-- INSERT_BOAT_TRAVEL_FACTORY', controller)
    .replace('-- INSERT_LEVIATHAN_FEATURES', features);
const combatSpec = fs.readFileSync(new URL('sea-combat.spec.luau', import.meta.url), 'utf8');
const combatSource = combatSpec.replace('-- INSERT_SEA_COMBAT_FACTORY', main.slice(
    main.indexOf('-- AZ_SEA_COMBAT_BEGIN'),
    main.indexOf('-- AZ_SEA_COMBAT_END')
));
const state = await LuauState.createAsync({ print: (...args) => console.log(...args) });
try {
    for (const signature of ['fn33 = function(', 'fn22 = function(', 'local function fn68(',
        'Leviathan.FindLeviathan = function(', 'Leviathan.HostHarpoon = function(',
        'Leviathan.LeviathanTarget = function(', 'Leviathan.LeviathanFight = function(',
        'fn19 = function(', 'fn20 = function(', 'fn21 = function(']) {
        const first = main.indexOf(signature);
        const lineStart = main.lastIndexOf('\n', first) + 1;
        const indent = main.slice(lineStart, first);
        const terminal = `\n${indent}end`;
        const last = main.indexOf(terminal, first);
        if (first < 0 || last < 0) throw new Error(`Missing function source: ${signature}`);
        state.loadstring(main.slice(first, last + terminal.length), signature, true);
        console.log(`[LUAU COMPILE][OK] ${signature}`);
    }
    const combatBegin = main.indexOf('-- AZ_SEA_COMBAT_BEGIN');
    const combatEnd = main.indexOf('-- AZ_SEA_COMBAT_END', combatBegin);
    if (combatBegin < 0 || combatEnd < 0) throw new Error('SeaCombat source markers missing');
    state.loadstring(main.slice(combatBegin, combatEnd), 'SeaCombat factory', true);
    console.log('[LUAU COMPILE][OK] SeaCombat factory');
    const run = state.loadstring(source, fileURLToPath(new URL('boat-travel.spec.luau', import.meta.url)), true);
    const result = await run();
    if (!Array.isArray(result) || !(result[0] > 0)) throw new Error('No tests executed');
    console.log(`[MOCK LUAU][OK] ${result[0]} regression cases; Roblox client/server not exercised`);
    const runCombat = state.loadstring(combatSource, fileURLToPath(new URL('sea-combat.spec.luau', import.meta.url)), true);
    const combatResult = await runCombat();
    if (!Array.isArray(combatResult) || !(combatResult[0] > 0)) throw new Error('No SeaCombat tests executed');
    console.log(`[MOCK LUAU][OK] ${combatResult[0]} SeaCombat cases; Roblox client/server not exercised`);
} finally {
    state.destroy();
}
