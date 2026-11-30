import test from "node:test";
import assert from "node:assert/strict";
import { readdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

// Every table a migration creates must be granted to the runtime role in
// ops/grant-runtime-access.sql, and nothing else may be granted. Server tests
// run as a schema owner, so without this a new table without its grant entry
// would pass CI and fail in staging. (Release audit OPUS12-02; the
// real-PostgreSQL side is server/tests/runtime-role.test.ts.)

const root = join(dirname(fileURLToPath(import.meta.url)), "..");

function createdTables() {
  const dir = join(root, "server", "migrations");
  const tables = new Set();
  for (const name of readdirSync(dir).filter((file) => file.endsWith(".sql"))) {
    const sql = readFileSync(join(dir, name), "utf8");
    for (const match of sql.matchAll(
      /CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?("?)([A-Za-z_][A-Za-z0-9_]*)\1/gi,
    ))
      tables.add(match[2]);
  }
  return tables;
}

function grantedTables() {
  const sql = readFileSync(
    join(root, "ops", "grant-runtime-access.sql"),
    "utf8",
  );
  const grants = [
    ...sql.matchAll(
      /GRANT\s+SELECT,\s*INSERT,\s*UPDATE,\s*DELETE\s+ON\s+TABLE([\s\S]*?)TO\s+forma_runtime\s*;/gi,
    ),
  ];
  assert.equal(grants.length, 1, "one runtime DML grant statement");
  return new Set(
    grants[0][1]
      .split(",")
      .map((name) => name.trim().replaceAll('"', ""))
      .filter(Boolean),
  );
}

test("every table created by a migration has a runtime grant, and only those", () => {
  const created = createdTables();
  const granted = grantedTables();
  assert.ok(created.size >= 10, "the migration scan found the app tables");
  const missing = [...created].filter((table) => !granted.has(table));
  const extra = [...granted].filter((table) => !created.has(table));
  assert.deepEqual(missing, [], "tables without a runtime grant");
  assert.deepEqual(extra, [], "grants for tables no migration creates");
});

test("the migration ledger is never granted to the runtime role", () => {
  assert.equal(grantedTables().has("forma_schema_migrations"), false);
});
