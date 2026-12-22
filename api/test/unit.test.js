const test = require('node:test');
const assert = require('node:assert/strict');
const { z } = require('zod');
const { positionAt, toSummary } = require('../src/lib/tasks');
const { validate, HttpError } = require('../src/lib/errors');

// Stands in for a PostgreSQL client: returns the given rows for the SELECT
const clientWith = (rows) => ({ query: async () => ({ rows }) });
const at = (rows, index) =>
  positionAt(clientWith(rows), { table: 'tasks', scopeColumn: 'column_id', scopeId: 1, index });

test('first card in an empty column', async () => {
  assert.equal((await at([], 0)).position, 1024);
});

test('card dropped between two others gets the midpoint', async () => {
  const rows = [{ id: 1, position: 1024 }, { id: 2, position: 2048 }];
  assert.equal((await at(rows, 1)).position, 1536);
});

test('card dropped at either end', async () => {
  const rows = [{ id: 1, position: 1024 }];
  assert.equal((await at(rows, 0)).position, 0);
  assert.equal((await at(rows, 1)).position, 2048);
});

test('column is renumbered when the gap runs out', async () => {
  const rows = [{ id: 1, position: 1 }, { id: 2, position: 1 }];
  assert.deepEqual(await at(rows, 1), { position: 2048, rebalanced: true });
});

test('task key combines project key and number', () => {
  assert.equal(toSummary({ project_key: 'WEB', number: 7 }).key, 'WEB-7');
});

test('invalid input becomes a 400 error with field details', () => {
  const schema = z.object({ name: z.string().min(2, 'Too short') });
  assert.throws(() => validate(schema, { name: 'a' }), (err) =>
    err instanceof HttpError && err.status === 400 && err.details.name === 'Too short');
});
