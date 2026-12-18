#!/usr/bin/env node
/**
 * Runs ChemBuddy's automated verification suites and writes a brief Markdown + JSON report.
 * Usage:
 *   node tool/run_all_tests.mjs [--require-backend] [--json-out path] [--md-out path]
 */

import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const repoRoot = path.resolve(__dirname, '..');

const args = process.argv.slice(2);
const requireBackend = args.includes('--require-backend');
const mdOutArg = readFlag('--md-out');
const jsonOutArg = readFlag('--json-out');

const reportDir = path.join(repoRoot, 'build', 'test-reports');
const mdOutPath = mdOutArg
  ? path.resolve(repoRoot, mdOutArg)
  : path.join(reportDir, 'latest-report.md');
const jsonOutPath = jsonOutArg
  ? path.resolve(repoRoot, jsonOutArg)
  : path.join(reportDir, 'latest-report.json');

function readFlag(flag) {
  const index = args.indexOf(flag);
  return index >= 0 && index + 1 < args.length ? args[index + 1] : null;
}

function resolveBinary(name, fallbacks = []) {
  const isWin = process.platform === 'win32';
  const probe = spawnSync(isWin ? 'where.exe' : 'which', [name], {
    encoding: 'utf8',
    windowsHide: true,
  });
  if (probe.status === 0 && probe.stdout.trim()) {
    const lines = probe.stdout
      .trim()
      .split(/\r?\n/)
      .map((line) => line.trim())
      .filter(Boolean);
    if (isWin) {
      const preferred = lines.find((line) => /\.(bat|cmd|exe)$/i.test(line));
      return preferred ?? lines[0];
    }
    return lines[0];
  }
  for (const candidate of fallbacks) {
    if (candidate && fs.existsSync(candidate)) {
      return candidate;
    }
  }
  return null;
}

function quoteWinArg(arg) {
  if (/^[A-Za-z0-9_./:=+-]+$/.test(arg)) return arg;
  return `"${arg.replace(/"/g, '\\"')}"`;
}

function runCommand(command, cmdArgs, options = {}) {
  const isWin = process.platform === 'win32';
  const needsShell = isWin && /\.(bat|cmd)$/i.test(command);
  const start = Date.now();
  const result = needsShell
    ? spawnSync(
        `${quoteWinArg(command)} ${cmdArgs.map(quoteWinArg).join(' ')}`,
        [],
        {
          cwd: repoRoot,
          encoding: 'utf8',
          shell: true,
          maxBuffer: 64 * 1024 * 1024,
          windowsHide: true,
          ...options,
        },
      )
    : spawnSync(command, cmdArgs, {
        cwd: repoRoot,
        encoding: 'utf8',
        maxBuffer: 64 * 1024 * 1024,
        windowsHide: true,
        ...options,
      });
  const durationMs = Date.now() - start;
  return {
    status: result.status ?? 1,
    stdout: result.stdout ?? '',
    stderr: result.stderr ?? '',
    error: result.error ? String(result.error) : null,
    durationMs,
  };
}

function formatDuration(ms) {
  if (ms < 1000) return `${ms}ms`;
  const seconds = ms / 1000;
  if (seconds < 60) return `${seconds.toFixed(1)}s`;
  const mins = Math.floor(seconds / 60);
  const rem = (seconds % 60).toFixed(0).padStart(2, '0');
  return `${mins}m ${rem}s`;
}

function parseFlutterJsonEvents(stdout) {
  const testsById = new Map();
  let passed = 0;
  let failed = 0;
  let skipped = 0;
  const failures = [];

  for (const rawLine of stdout.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line.startsWith('{')) continue;
    let event;
    try {
      event = JSON.parse(line);
    } catch {
      continue;
    }
    if (event.type === 'testStart' && event.test) {
      testsById.set(event.test.id, event.test);
    } else if (event.type === 'testDone') {
      if (event.hidden) continue;
      if (event.skipped) {
        skipped++;
      } else if (event.result === 'success') {
        passed++;
      } else {
        failed++;
        const meta = testsById.get(event.testID);
        failures.push(meta?.name ?? `Test #${event.testID}`);
      }
    }
  }
  return {
    passed,
    failed,
    skipped,
    total: passed + failed + skipped,
    failures,
  };
}

function parseNodeTapCounts(stdout) {
  const matchField = (key) => {
    const match = stdout.match(new RegExp(`^# ${key} (\\d+)`, 'm'));
    return match ? Number.parseInt(match[1], 10) : null;
  };
  const tests = matchField('tests');
  const pass = matchField('pass');
  const fail = matchField('fail');
  const skipped = matchField('skipped') ?? 0;
  if (tests === null || pass === null || fail === null) return null;
  return { total: tests, passed: pass, failed: fail, skipped };
}

const flutterBin = resolveBinary(process.platform === 'win32' ? 'flutter.bat' : 'flutter', [
  path.join(os.homedir(), 'flutter', 'bin', process.platform === 'win32' ? 'flutter.bat' : 'flutter'),
  'C:\\flutter\\bin\\flutter.bat',
  'C:\\src\\flutter\\bin\\flutter.bat',
]);

const denoBin = resolveBinary('deno', [
  path.join(os.homedir(), '.deno', 'bin', process.platform === 'win32' ? 'deno.exe' : 'deno'),
]);

const npmBin = resolveBinary(process.platform === 'win32' ? 'npm.cmd' : 'npm', [
  path.join(path.dirname(process.execPath), process.platform === 'win32' ? 'npm.cmd' : 'npm'),
]);

const results = [];

function recordResult(entry) {
  results.push(entry);
  const badge =
    entry.status === 'PASS'
      ? '[PASS]'
      : entry.status === 'SKIP'
        ? '[SKIP]'
        : '[FAIL]';
  console.log(`${badge} ${entry.name} (${formatDuration(entry.durationMs)}) — ${entry.summary}`);
}

console.log('Running ChemBuddy automated verification suite...\n');

// 1. Flutter Analyze
if (!flutterBin) {
  recordResult({
    name: 'Flutter Analyze',
    status: 'FAIL',
    durationMs: 0,
    summary: 'Flutter binary not found',
    details: 'Set FLUTTER_BIN or add Flutter to PATH.',
  });
} else {
  const res = runCommand(flutterBin, ['analyze']);
  const passed = res.status === 0;
  const outputTail = `${res.stdout}\n${res.stderr}`
    .trim()
    .split(/\r?\n/)
    .slice(-10)
    .join('\n');
  recordResult({
    name: 'Flutter Analyze',
    status: passed ? 'PASS' : 'FAIL',
    durationMs: res.durationMs,
    summary: passed ? '0 issues found' : 'Analyzer reported issues',
    details: outputTail,
  });
}

// 2. Flutter Test Suite
if (!flutterBin) {
  recordResult({
    name: 'Flutter Test Suite',
    status: 'FAIL',
    durationMs: 0,
    summary: 'Flutter binary not found',
  });
} else {
  const res = runCommand(flutterBin, ['test', '--concurrency=1', '--reporter', 'json']);
  const counts = parseFlutterJsonEvents(res.stdout);
  const passed = res.status === 0 && counts.failed === 0 && counts.total > 0;
  recordResult({
    name: 'Flutter Test Suite',
    status: passed ? 'PASS' : 'FAIL',
    durationMs: res.durationMs,
    passed: counts.passed,
    failed: counts.failed,
    skipped: counts.skipped,
    total: counts.total,
    summary: `${counts.passed}/${counts.total} passed${counts.skipped ? `, ${counts.skipped} skipped` : ''}${counts.failed ? `, ${counts.failed} failed` : ''}`,
    details: counts.failures.length
      ? `Failing tests:\n- ${counts.failures.join('\n- ')}`
      : (passed ? '' : res.stderr.trim().split(/\r?\n/).slice(-10).join('\n')),
  });
}

// 3. Node Sketcher & Bridge Tests
{
  const res = runCommand(process.execPath, [
    '--test',
    'tool/sketcher_bridge.test.cjs',
    'tool/sketcher_intelligence.test.cjs',
  ]);
  const counts = parseNodeTapCounts(res.stdout);
  const passed = res.status === 0;
  recordResult({
    name: 'Sketcher & Bridge Tests (Node)',
    status: passed ? 'PASS' : 'FAIL',
    durationMs: res.durationMs,
    passed: counts?.passed ?? null,
    failed: counts?.failed ?? null,
    skipped: counts?.skipped ?? 0,
    total: counts?.total ?? null,
    summary: counts
      ? `${counts.passed}/${counts.total} passed${counts.failed ? `, ${counts.failed} failed` : ''}`
      : (passed ? 'Passed' : 'Failed'),
    details: passed ? '' : `${res.stdout}\n${res.stderr}`.trim().split(/\r?\n/).slice(-15).join('\n'),
  });
}

// 4. Node Gemini & Scope Policy Tests
{
  const res = runCommand(process.execPath, [
    '--experimental-strip-types',
    '--test',
    'tool/gemini_key_health.test.mjs',
    'tool/ask_chembuddy_key_pool.test.cjs',
    'tool/gemini_cooldown.test.mjs',
    'tool/gemini_rotation.test.mjs',
    'tool/chemistry_scope.test.mjs',
    'tool/ask_chemistry_gate.test.mjs',
  ]);
  const counts = parseNodeTapCounts(res.stdout);
  const passed = res.status === 0;
  recordResult({
    name: 'Gemini Key, Failover & Scope Tests (Node)',
    status: passed ? 'PASS' : 'FAIL',
    durationMs: res.durationMs,
    passed: counts?.passed ?? null,
    failed: counts?.failed ?? null,
    skipped: counts?.skipped ?? 0,
    total: counts?.total ?? null,
    summary: counts
      ? `${counts.passed}/${counts.total} passed${counts.failed ? `, ${counts.failed} failed` : ''}`
      : (passed ? 'Passed' : 'Failed'),
    details: passed ? '' : `${res.stdout}\n${res.stderr}`.trim().split(/\r?\n/).slice(-15).join('\n'),
  });
}

// 5. Deno Edge Function Type-Check & Access Tests
if (!denoBin) {
  recordResult({
    name: 'Supabase Edge Functions (Deno)',
    status: requireBackend ? 'FAIL' : 'SKIP',
    durationMs: 0,
    summary: requireBackend ? 'Deno not installed' : 'Skipped (deno not installed locally)',
  });
} else {
  const checkRes = runCommand(denoBin, [
    'check',
    'supabase/functions/ask-gemini-orchestrator/index.ts',
    'supabase/functions/ingest-document/index.ts',
    'supabase/functions/ask-chembuddy/index.ts',
    'supabase/functions/generate-flashcards/index.ts',
    'supabase/functions/generate-quiz/index.ts',
    'supabase/functions/predict-important-questions/index.ts',
    'supabase/functions/predict-reaction/index.ts',
    'supabase/functions/explain-reaction/index.ts',
  ]);
  const testRes =
    checkRes.status === 0
      ? runCommand(denoBin, ['test', '--allow-env', 'supabase/functions/_shared/access_test.ts'])
      : null;
  const passed = checkRes.status === 0 && testRes?.status === 0;
  recordResult({
    name: 'Supabase Edge Functions (Deno)',
    status: passed ? 'PASS' : 'FAIL',
    durationMs: checkRes.durationMs + (testRes?.durationMs ?? 0),
    summary: passed
      ? '8 Edge Functions type-checked; access_test.ts passed'
      : 'Deno check or access_test.ts failed',
    details: passed
      ? ''
      : `${checkRes.stderr}\n${testRes?.stdout ?? ''}\n${testRes?.stderr ?? ''}`.trim(),
  });
}

// 6. Database Permissions Tests
const dbNodeModules = path.join(repoRoot, 'tool', 'database_tests', 'node_modules');
if (!npmBin || !fs.existsSync(dbNodeModules)) {
  recordResult({
    name: 'Database Permission Tests',
    status: requireBackend ? 'FAIL' : 'SKIP',
    durationMs: 0,
    summary: requireBackend
      ? 'Database test dependencies missing'
      : 'Skipped (run npm ci --prefix tool/database_tests to enable)',
  });
} else {
  const res = runCommand(npmBin, ['test', '--prefix', 'tool/database_tests']);
  const passed = res.status === 0;
  recordResult({
    name: 'Database Permission Tests',
    status: passed ? 'PASS' : 'FAIL',
    durationMs: res.durationMs,
    summary: passed ? 'Passed' : 'Failed',
    details: passed ? '' : `${res.stdout}\n${res.stderr}`.trim().split(/\r?\n/).slice(-15).join('\n'),
  });
}

const gitSha = runCommand('git', ['rev-parse', '--short', 'HEAD']).stdout.trim() || 'unknown';
const gitBranch = runCommand('git', ['rev-parse', '--abbrev-ref', 'HEAD']).stdout.trim() || 'unknown';
const totalDurationMs = results.reduce((sum, item) => sum + item.durationMs, 0);
const hasFailures = results.some((item) => item.status === 'FAIL');
const overall = hasFailures ? 'FAIL' : 'PASS';

const reportPayload = {
  generatedAt: new Date().toISOString(),
  branch: gitBranch,
  commit: gitSha,
  overall,
  totalDurationMs,
  suites: results,
};

const mdLines = [
  '# ChemBuddy Automated Test Report',
  '',
  `- **Status:** ${overall === 'PASS' ? 'PASS' : 'FAIL'}`,
  `- **Commit:** \`${gitSha}\` on \`${gitBranch}\``,
  `- **Generated:** ${reportPayload.generatedAt}`,
  `- **Total Duration:** ${formatDuration(totalDurationMs)}`,
  '',
  '| Suite | Status | Duration | Summary |',
  '| :--- | :--- | :--- | :--- |',
  ...results.map(
    (r) => `| ${r.name} | **${r.status}** | ${formatDuration(r.durationMs)} | ${r.summary} |`,
  ),
];

const failedDetails = results.filter((r) => r.status === 'FAIL' && r.details);
if (failedDetails.length > 0) {
  mdLines.push('', '## Failure Details');
  for (const item of failedDetails) {
    mdLines.push('', `### ${item.name}`, '```text', item.details, '```');
  }
}

const markdown = `${mdLines.join('\n')}\n`;

fs.mkdirSync(path.dirname(mdOutPath), { recursive: true });
fs.mkdirSync(path.dirname(jsonOutPath), { recursive: true });
fs.writeFileSync(mdOutPath, markdown, 'utf8');
fs.writeFileSync(jsonOutPath, JSON.stringify(reportPayload, null, 2), 'utf8');

if (process.env.GITHUB_STEP_SUMMARY) {
  fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, `${markdown}\n`, 'utf8');
}

console.log(`\nBrief Markdown report: ${path.relative(repoRoot, mdOutPath)}`);
console.log(`JSON report: ${path.relative(repoRoot, jsonOutPath)}`);
console.log(`Overall: ${overall} in ${formatDuration(totalDurationMs)}`);

process.exit(hasFailures ? 1 : 0);
