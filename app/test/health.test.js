const test = require('node:test');
const assert = require('node:assert');
const http = require('node:http');

// Boot the app on a random port for the duration of the test file.
process.env.PORT = 0;
const app = require('../src/index.js');

test('module loads without throwing', () => {
  assert.ok(app);
});
