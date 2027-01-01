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
const state = await LuauState.createAsync({ print: (...args) => console.log(...args) });
try {
    for (const signature of ['fn33 = function(', 'fn22 = function(', 'Leviathan.FindLeviathan = function(',
        'Leviathan.HostHarpoon = function(']) {
        const first = main.indexOf(signature);
        const lineStart = main.lastIndexOf('\n', first) + 1;
        const indent = main.slice(lineStart, first);
        const terminal = `\n${indent}end`;
        const last = main.indexOf(terminal, first);
        if (first < 0 || last < 0) throw new Error(`Missing function source: ${signature}`);
        state.loadstring(main.slice(first, last + terminal.length), signature, true);
        console.log(`[LUAU COMPILE][OK] ${signature}`);
    }
    const run = state.loadstring(source, fileURLToPath(new URL('boat-travel.spec.luau', import.meta.url)), true);
    const result = await run();
    if (!Array.isArray(result) || !(result[0] > 0)) throw new Error('No tests executed');
    console.log(`[MOCK LUAU][OK] ${result[0]} regression cases; Roblox client/server not exercised`);
} finally {
    state.destroy();
}
