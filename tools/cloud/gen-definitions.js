// Turns the published @rbxts/types package into Luau definitions, so luau-lsp can check scripts
// against the real Roblox API. Usage: node gen-definitions.js <types include folder>/ <output folder>
const ts = require("typescript"),
  fs = require("fs");
const [, , I, OUT] = process.argv;
const K = ts.SyntaxKind,
  parse = (f) => ts.createSourceFile(f, fs.readFileSync(I + f, "utf8"), 9, true);
const en = parse("generated/enums.d.ts"),
  no = parse("generated/None.d.ts"),
  ro = parse("roblox.d.ts");
const enums = {};
en.forEachChild((n) => {
  if (n.kind == K.ModuleDeclaration)
    n.body.forEachChild((m) => {
      if (m.kind == K.ModuleDeclaration) {
        const o = (enums[m.name.text] = {});
        m.body.forEachChild((i) => {
          if (i.kind == K.InterfaceDeclaration) {
            let v;
            i.members.forEach((p) => {
              if (p.name?.text == "Value") v = +p.type.getText();
            });
            o[i.name.text] = v;
          }
        });
      }
    });
});
const ifs = {};
for (const f of [ro, no])
  f.forEachChild((n) => {
    if (n.kind == K.InterfaceDeclaration) {
      const o = (ifs[n.name.text] ??= { ext: null, m: [] });
      const e = n.heritageClauses?.[0]?.types[0];
      if (e) o.ext = e.expression.text;
      o.m.push(...n.members);
    }
  });
ifs.Instance ??= { m: [] };
ro.forEachChild((n) => {
  if (
    n.kind == K.TypeAliasDeclaration &&
    n.name.text.endsWith("Constructor") &&
    n.type.kind == K.ConstructorType
  )
    ifs[n.name.text] = { m: [Object.assign(Object.create(n.type), { kind: K.ConstructSignature })] };
});
const skip = new Set([
  "RBXScriptSignal",
  "RBXScriptConnection",
  "Services",
  "CreatableInstances",
  "Instances",
]);
let cls = new Set(
  Object.keys(ifs).filter((k) => !skip.has(k) && !k.endsWith("Constructor") && /^[A-Z]/.test(k)),
);
cls.delete("EnumItem");
cls.delete("Enum");
function T(t) {
  if (!t) return "any";
  switch (t.kind) {
    case K.StringKeyword:
      return "string";
    case K.NumberKeyword:
      return "number";
    case K.BooleanKeyword:
      return "boolean";
    case K.VoidKeyword:
      return "nil";
    case K.UndefinedKeyword:
      return "nil";
    case K.ThisType:
      return "any";
    case K.ParenthesizedType:
      return T(t.type);
    case K.ArrayType:
      return "{" + T(t.elementType) + "}";
    case K.TypeOperator:
      return T(t.type);
    case K.LiteralType: {
      const x = t.getText();
      return x[0] == '"' ? "string" : /^\d/.test(x) ? "number" : /true|false/.test(x) ? "boolean" : "nil";
    }
    case K.UnionType: {
      let a = [...new Set(t.types.map(T))];
      if (a.includes("any")) return "any";
      const o = a.includes("nil");
      a = a.filter((x) => x != "nil");
      if (!a.length) return "nil";
      const s = a.length > 1 ? "(" + a.join(" | ") + ")" : a[0];
      return o ? (s.includes("->") ? "(" + s + ")?" : s + "?") : s;
    }
    case K.FunctionType:
      return "(" + P(t.parameters) + ") -> " + R(t.type);
    case K.TypeReference: {
      const n = t.typeName.getText();
      if (n.startsWith("Enum.")) {
        const e = n.split(".")[1];
        return enums[e] ? "Enum" + e : "any";
      }
      if (n == "Array" || n == "ReadonlyArray") return "{" + T(t.typeArguments?.[0]) + "}";
      if (n == "RBXScriptSignal") {
        const f = t.typeArguments?.[0];
        if (f?.kind == K.FunctionType) return "RBXScriptSignal<" + "(" + S(f.parameters) + ")" + ">";
        return "RBXScriptSignal<...any>";
      }
      if (n == "RBXScriptConnection") return n;
      if (n == "EnumItem") return "EnumItem";
      if (cls.has(n)) return n;
      return "any";
    }
    default:
      return "any";
  }
}
const id = (n) => (/^(end|function|local|repeat|until|then|and|or|not|in|nil|do)$/.test(n) ? n + "_" : n);
function S(ps) {
  return ps.map((p) => (p.dotDotDotToken ? "...any" : opt(p))).join(", ");
}
function opt(p) {
  let s = T(p.type);
  if ((p.questionToken || p.initializer) && !s.endsWith("?") && s != "any")
    s = s.includes("->") ? `(${s})?` : s + "?";
  return s;
}
function P(ps, d) {
  return ps
    .filter((p) => p.name.getText() != "this")
    .map((p) => (p.dotDotDotToken ? (d ? "...: any" : "...any") : id(p.name.getText()) + ": " + opt(p)))
    .join(", ");
}
function R(t) {
  const s = T(t);
  return s == "nil" ? "()" : s;
}
const api = { classes: {}, enums, creatable: [], services: [] };
let out = "";
const key = (k) => /^[A-Za-z_]\w*$/.test(k);
for (const f of [no])
  f.forEachChild((n) => {
    if (n.kind == K.InterfaceDeclaration) {
      if (n.name.text == "CreatableInstances") api.creatable = n.members.map((m) => m.name.text);
      if (n.name.text == "Services") api.services = n.members.map((m) => m.name.text);
    }
  });
out += "--#METADATA#" + JSON.stringify({ CREATABLE_INSTANCES: api.creatable, SERVICES: api.services }) + "\n";
out += `declare extern type EnumItem with\n Name: string\n Value: number\n EnumType: any\n function IsA(self, n: string): boolean\nend\ndeclare extern type RBXScriptConnection with\n Connected: boolean\n function Disconnect(self): ()\nend\nexport type RBXScriptSignal<T...> = {\n Wait: (self: RBXScriptSignal<T...>) -> T...,\n Connect: (self: RBXScriptSignal<T...>, callback: (T...) -> ()) -> RBXScriptConnection,\n Once: (self: RBXScriptSignal<T...>, callback: (T...) -> ()) -> RBXScriptConnection }\n`;
for (const e in enums) out += `declare extern type Enum${e} extends EnumItem with\nend\n`;
out +=
  "declare Enum: {\n" +
  Object.keys(enums)
    .map(
      (e) =>
        ` ${e}: { ${Object.keys(enums[e])
          .filter((k) => key(k) && k == id(k))
          .map((k) => `${k}: Enum${e}`)
          .join(", ")} },`,
    )
    .join("\n") +
  "\n}\n";
const binop = {
  Vector3: ["+Vector3", "-Vector3", "*Vector3|number", "/Vector3|number", "u"],
  Vector2: ["+Vector2", "-Vector2", "*Vector2|number", "/Vector2|number", "u"],
  UDim2: ["+UDim2", "-UDim2"],
  UDim: ["+UDim", "-UDim"],
};
const mm = { "+": "__add", "-": "__sub", "*": "__mul", "/": "__div" };
const done = new Set();
function emit(n) {
  if (done.has(n)) return;
  done.add(n);
  const c = ifs[n];
  if (c.ext && cls.has(c.ext)) emit(c.ext);
  const M = {},
    A = (api.classes[n] = {
      super: c.ext && cls.has(c.ext) ? c.ext : null,
      props: {},
      methods: [],
      events: [],
    });
  let b = "";
  for (const m of c.m) {
    const k = m.name?.getText().replace(/["']/g, "");
    if (!k || !key(k) || k.startsWith("_nominal")) continue;
    if (m.kind == K.MethodSignature) {
      (M[k] ??= []).push(m);
      if (!A.methods.includes(k)) A.methods.push(k);
    } else if (m.kind == K.PropertySignature) {
      const s = T(m.type);
      if (s.startsWith("RBXScriptSignal")) A.events.push(k);
      else
        A.props[k] = {
          t: m.type?.getText() ?? "any",
          ro: !!m.modifiers?.some((x) => x.kind == K.ReadonlyKeyword),
        };
      if (k == id(k)) b += ` ${k}: ${s}${m.questionToken ? "?" : ""}\n`;
    }
  }
  if (n == "CFrame")
    b +=
      " function __mul(self, o: CFrame): CFrame\n function __mul(self, o: Vector3): Vector3\n function __add(self, o: Vector3): CFrame\n function __sub(self, o: Vector3): CFrame\n";
  for (const o of binop[n] ?? [])
    b +=
      o == "u"
        ? ` function __unm(self): ${n}\n`
        : ` function ${mm[o[0]]}(self, o: ${o.slice(1).replace("|", " | ")}): ${n}\n`;
  for (const k in M) {
    if (k != id(k)) continue;
    const v = M[k];
    if (k == "WaitForChild" || k == "FindFirstChild") {
      b += ` function ${k}(self, name: string, x: any?): ${k[0] == "F" ? "Instance?" : "Instance"}\n`;
      continue;
    }
    if (v.length == 1)
      b += ` function ${k}(self${P(v[0].parameters, 1) ? ", " + P(v[0].parameters, 1) : ""}): ${R(v[0].type)}\n`;
    else
      b += ` function ${k}(self, ...: any): ${[...new Set(v.map((x) => R(x.type)))].length == 1 ? R(v[0].type) : "any"}\n`;
  }
  if (n == "UserInputService" || n == "Workspace") {
  }
  out += `declare extern type ${n}${A.super ? " extends " + A.super : ""} with\n${b}end\n`;
}
for (const n of cls) emit(n);
for (const n in ifs) {
  if (!n.endsWith("Constructor")) continue;
  const c = n.slice(0, -11);
  if (!cls.has(c) && c != "Instance") continue;
  const g = {};
  for (const m of ifs[n].m) {
    if (m.kind == K.ConstructSignature) (g.new ??= []).push(`(${P(m.parameters)}) -> ${c}`);
    else if (m.kind == K.PropertySignature && m.name)
      if (m.type?.kind == K.FunctionType || m.type?.kind == K.IntersectionType)
        (g[m.name.getText()] ??= []).push(m.type.kind == K.FunctionType ? T(m.type) : `(...any) -> ${c}`);
      else (g[m.name.getText()] ??= []).push(T(m.type));
    else if (m.kind == K.MethodSignature)
      (g[m.name.getText()] ??= []).push(`(${P(m.parameters)}) -> ${R(m.type)}`);
  }
  if (c == "Instance") g.new = ["(className: string, parent: Instance?) -> Instance"];
  out += `declare ${c}: {\n${Object.entries(g)
    .filter(([k]) => key(k))
    .map(([k, v]) => ` ${k}: ${v.length > 1 ? v.map((x) => `(${x})`).join(" & ") : v[0]},`)
    .join("\n")}\n}\n`;
}
out += `declare game: DataModel
declare workspace: Workspace
declare script: any
declare function require(x: any): any
declare function warn(...: any): ()
declare function tick(): number
declare function time(): number
declare extern type _task with end
declare task: { spawn: (f: any, ...any) -> thread, defer: (f: any, ...any) -> thread, delay: (n: number, f: any, ...any) -> thread, wait: (n: number?) -> number, cancel: (t: thread) -> () }
`.replace("declare extern type _task with end\n", "");
fs.writeFileSync(OUT + "/roblox.d.luau", out);
console.log(Object.keys(api.classes).length, Object.keys(enums).length, out.length);
