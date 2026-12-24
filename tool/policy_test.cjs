// The editor screens text before sending it. Its rules must not refuse words
// that the service accepts, or the other way round.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const read = path => readFileSync(join(__dirname, '..', path), 'utf8');
const dart = read('lib/data/text_policy.dart'), edge = read('edge/social.js');

test('The app and the service use the same word and number rules', () => {
  const server = new Function(edge.replace(/export async function/g, 'async function') +
    ';return {ghNumeric,ghSlur,ghAddressed,ghReported,ghUnderage,ghSpelled};')();
  for (const [name, rule] of [['_numeric','ghNumeric'],['_slur','ghSlur'],['_addressed','ghAddressed'],['_reported','ghReported'],
    ['_underage','ghUnderage'],['_spelledOut','ghSpelled']]) {
    const start = dart.indexOf('final ' + name + ' = RegExp(');
    assert.ok(start >= 0, name);
    const block = dart.slice(start, dart.indexOf('\n);', start));
    const pattern = [...block.matchAll(/^ {2}r'(.*)',?$/gm)].map(m => m[1]).join('');
    assert.equal(new RegExp(pattern).source, server[rule].source, name);
  }
});
