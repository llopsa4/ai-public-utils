// Parity codec (GP2): turns TypeScript values into JSON the Godot side can read without losing a bit, and diffs
// encoded trees for scene traces. Shared by record.ts (golden calls) and trace.ts (scene traces).
//
// Encoding rules (the C# twin is godot/tests/Codec.cs):
// - integers (safe, not -0) stay JSON numbers; every other number is {"$f": "<little-endian IEEE-754 hex>"},
//   because Godot's JSON parser misreads some decimals by one bit (GP1);
// - strings, booleans and null as they are; an `undefined` object property is left out (as JSON.stringify does),
//   an `undefined` anywhere else is {"$u": 1};
// - functions are {"$fn": "<name>"} (a call with one cannot be replayed and is counted as skipped);
// - Map is {"$map": [[k, v], ...]}, Set is {"$set": [...]}, a typed array {"$ta": "<type>", "v": [...]};
// - with `refs`, an object met a second time is {"$ref": [<path from the root>]}, so aliasing survives
//   (`stepPerson(s, p)` where `p` is `s.people[3]` gives {"$ref": [0, "people", 3]}).

export type Enc = null | boolean | number | string | Enc[] | { [k: string]: Enc };
export type Path = (string | number)[];

const buf = Buffer.alloc(8);
export function hex(x: number): string {
  buf.writeDoubleLE(x);
  return buf.toString('hex');
}

export function num(x: number): Enc {
  return Number.isSafeInteger(x) && !Object.is(x, -0) ? x : { $f: hex(x) };
}

/** Encodes `root` (an array: the call's arguments, or arguments plus result). */
export function encode(root: unknown, refs: boolean): Enc {
  const seen = new Map<object, Path>();
  const stack = new Set<object>();
  const walk = (v: unknown, path: Path): Enc => {
    switch (typeof v) {
      case 'number': return num(v);
      case 'string': case 'boolean': return v;
      case 'undefined': return { $u: 1 };
      case 'function': return { $fn: v.name || 'anonymous' };
      case 'bigint': return { $big: v.toString() };
      case 'symbol': return { $u: 1 };
    }
    if (v === null) return null;
    const o = v as object;
    if (refs) {
      const at = seen.get(o);
      if (at) return { $ref: at };
      seen.set(o, path);
    } else if (stack.has(o)) {
      throw new Error(`cycle at ${path.join('.')}`);
    }
    stack.add(o);
    try {
      if (Array.isArray(o)) return o.map((x, i) => walk(x, [...path, i]));
      if (ArrayBuffer.isView(o)) return { $ta: o.constructor.name, v: Array.from(o as unknown as ArrayLike<number>, num) };
      if (o instanceof Map) return { $map: [...o].map(([k, x], i) => [walk(k, [...path, '$map', i, 0]), walk(x, [...path, '$map', i, 1])]) };
      if (o instanceof Set) return { $set: [...o].map((x, i) => walk(x, [...path, '$set', i])) };
      const out: { [k: string]: Enc } = {};
      const proto = Object.getPrototypeOf(o);
      if (proto !== Object.prototype && proto !== null) out.$class = proto.constructor?.name ?? '?';
      for (const [k, x] of Object.entries(o)) {
        if (x === undefined) continue;
        out[k] = walk(x, [...path, k]);
      }
      return out;
    } finally {
      stack.delete(o);
    }
  };
  return walk(root, []);
}

export const isTag = (v: Enc): v is { [k: string]: Enc } =>
  v !== null && typeof v === 'object' && !Array.isArray(v) && Object.keys(v).some((k) => k.startsWith('$') && k !== '$class');

/** A trace patch: [path, value] sets, [path] deletes an object key. */
export type Op = [Path, Enc] | [Path];

/** The ops that turn `a` into `b`: objects key by key, same-length arrays item by item, anything else replaced. */
export function diff(a: Enc, b: Enc, path: Path = [], ops: Op[] = []): Op[] {
  if (a === b) return ops;
  if (Array.isArray(a) && Array.isArray(b)) {
    if (a.length !== b.length) ops.push([path, b]);
    else for (let i = 0; i < a.length; i++) diff(a[i], b[i], [...path, i], ops);
    return ops;
  }
  const obj = (v: Enc): v is { [k: string]: Enc } => v !== null && typeof v === 'object' && !Array.isArray(v);
  if (obj(a) && obj(b) && !isTag(a) && !isTag(b)) {
    for (const k of Object.keys(b)) {
      if (!(k in a)) ops.push([[...path, k], b[k]]);
      else diff(a[k], b[k], [...path, k], ops);
    }
    for (const k of Object.keys(a)) if (!(k in b)) ops.push([[...path, k]]);
    return ops;
  }
  if (JSON.stringify(a) !== JSON.stringify(b)) ops.push([path, b]);
  return ops;
}

/** Applies ops in place (the root itself is replaced when an op's path is empty) and returns the root. */
export function patch(root: Enc, ops: Op[]): Enc {
  for (const op of ops) {
    const [path] = op;
    if (path.length === 0) {
      root = op.length === 2 ? structuredClone(op[1]) : null;
      continue;
    }
    let at = root as Record<string | number, Enc>;
    for (let i = 0; i < path.length - 1; i++) at = at[path[i]] as Record<string | number, Enc>;
    const last = path[path.length - 1];
    if (op.length === 2) at[last] = structuredClone(op[1]);
    else delete at[last];
  }
  return root;
}

/** The first path where two encoded trees differ, or null when they are the same. */
export function firstMismatch(a: Enc, b: Enc, path: Path = []): string | null {
  const ops = diff(a, b, path);
  if (ops.length === 0) return null;
  const [p] = ops[0];
  return p.join('.') || '(root)';
}
