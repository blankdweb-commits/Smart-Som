// Tokenizer-based balance checker for SQL migration drafts.
// Handles: single-quoted strings ('' escape, E'...' backslash escapes),
// double-quoted identifiers ("" escape), dollar-quoted bodies ($tag$...$tag$,
// nested via recursion), -- line comments and /* */ block comments (nested).
// Checks parentheses/brackets and quote balance per statement (semicolon at
// depth 0) and per dollar-quoted body. Returns the FIRST imbalance as
// { ok:false, line, message } with a 1-based line in the original text.
/* global console */

const IDENT_CHAR = /[A-Za-z0-9_$]/;

function scanSegment(text, startLine, depth) {
  const stack = []; // {ch, line}
  const bodies = []; // {content, startLine}
  let i = 0;
  let line = startLine;
  const fail = (atLine, message) => ({ ok: false, line: atLine, message });
  while (i < text.length) {
    const ch = text[i];
    if (ch === '\n') { line++; i++; continue; }
    // line comment
    if (ch === '-' && text[i + 1] === '-') {
      while (i < text.length && text[i] !== '\n') i++;
      continue;
    }
    // block comment (nested, PostgreSQL allows nesting)
    if (ch === '/' && text[i + 1] === '*') {
      const openLine = line;
      let nest = 1;
      i += 2;
      while (i < text.length && nest > 0) {
        if (text[i] === '\n') { line++; i++; continue; }
        if (text[i] === '/' && text[i + 1] === '*') { nest++; i += 2; continue; }
        if (text[i] === '*' && text[i + 1] === '/') { nest--; i += 2; continue; }
        i++;
      }
      if (nest > 0) return fail(openLine, 'unterminated /* comment');
      continue;
    }
    // dollar-quoted body
    if (ch === '$' && (i === 0 || !IDENT_CHAR.test(text[i - 1]))) {
      const m = text.slice(i).match(/^\$([A-Za-z_][A-Za-z0-9_]*)?\$/);
      if (m) {
        const tag = m[0];
        const openLine = line;
        const bodyStart = i + tag.length;
        const closeIdx = text.indexOf(tag, bodyStart);
        if (closeIdx < 0) return fail(openLine, 'unterminated dollar-quoted body ' + tag);
        const content = text.slice(bodyStart, closeIdx);
        // Only code bodies (preceded by AS or DO) are balance-checked
        // recursively. Data dollar-strings ($q$...$q$ literals) are opaque:
        // apostrophes/parens inside them are literal text, not SQL.
        const before = text.slice(Math.max(0, i - 16), i);
        const prevWord = (before.match(/([A-Za-z_][A-Za-z0-9_]*)\s*$/) || [])[1] || '';
        if (/^(AS|DO)$/i.test(prevWord)) bodies.push({ content, startLine: openLine });
        line += (content.match(/\n/g) || []).length;
        i = closeIdx + tag.length;
        continue;
      }
    }
    // single-quoted string (with E'...' detection)
    if (ch === "'") {
      const openLine = line;
      const prev = i > 0 ? text[i - 1] : '';
      const prev2 = i > 1 ? text[i - 2] : '';
      const isEscape = (prev === 'e' || prev === 'E') && (prev2 === '' || !IDENT_CHAR.test(prev2));
      i++;
      let closed = false;
      while (i < text.length) {
        const c = text[i];
        if (c === '\n') { line++; i++; continue; }
        if (isEscape && c === '\\') { i += 2; continue; }
        if (c === "'") {
          if (text[i + 1] === "'") { i += 2; continue; }
          i++;
          closed = true;
          break;
        }
        i++;
      }
      if (!closed) return fail(openLine, 'unterminated single-quoted string');
      continue;
    }
    // double-quoted identifier
    if (ch === '"') {
      const openLine = line;
      i++;
      let closed = false;
      while (i < text.length) {
        const c = text[i];
        if (c === '\n') { line++; i++; continue; }
        if (c === '"') {
          if (text[i + 1] === '"') { i += 2; continue; }
          i++;
          closed = true;
          break;
        }
        i++;
      }
      if (!closed) return fail(openLine, 'unterminated double-quoted identifier');
      continue;
    }
    if (ch === '(' || ch === '[') { stack.push({ ch, line }); i++; continue; }
    if (ch === ')' || ch === ']') {
      const want = ch === ')' ? '(' : '[';
      const top = stack[stack.length - 1];
      if (!top || top.ch !== want) return fail(line, 'mismatched closing ' + ch + (top ? ' (opened at line ' + top.line + ')' : ' (nothing open)'));
      stack.pop();
      i++;
      continue;
    }
    if (ch === ';' && stack.length > 0) {
      return fail(line, 'statement semicolon inside unclosed ' + stack[stack.length - 1].ch + ' (opened at line ' + stack[stack.length - 1].line + ')');
    }
    i++;
  }
  if (stack.length > 0) {
    const top = stack[stack.length - 1];
    return fail(top.line, 'unclosed ' + top.ch + ' opened here (never closed)');
  }
  if (depth < 6) {
    for (const body of bodies) {
      const inner = scanSegment(body.content, body.startLine, depth + 1);
      if (!inner.ok) return inner;
    }
  }
  return { ok: true };
}

export function checkSqlBalance(text) {
  return scanSegment(String(text), 1, 0);
}
