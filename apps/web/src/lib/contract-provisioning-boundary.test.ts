import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import ts from "typescript";
import { describe, expect, it } from "vitest";
import { definePopulation } from "../test-support/source-population";
// docs/specs/engineer-contract-provisioning.md AC-7 のファイル走査 7-i〜7-n
// （E-10 をブラウザから呼べる口にしないこと。AC-2-6・7-8。Q-3 (ii)）。
//
// 検査の形（走査の対象・照合する字面・陽性対照）は仕様工程の定めである（同 7-i〜7-n の前文）。
// bff-wiring.md AC-1 の 1-a〜1-c・6-h の走査の書き方に倣う。
//
// - 母集団（走査の対象）は手書きで列挙せず、ファイルの走査で得る（src/ 配下の .ts / .tsx から、
//   テスト（*.test.ts / *.test.tsx）と src/test-support/ を除く。bff-wiring.md 1-a と同じ）。
// - 不在の主張には陽性対照（合成入力に同じ判定を当てる 7-k・7-l・7-n）を添える。
// - 「E-10 の値」は、引用符（" ' `）で囲まれた E-10 の字面（lambda-client の endpoint の値）。
//   構文として読み、コメントの中の語は数えない。
//
// 名指すファイル（7-9・7-i・7-m のとおりテストが名指してよい）:
//   サインインの戻りの処理のファイル … src/lib/auth-callback-handler.ts
//   サインインの戻りの route.ts      … src/app/api/auth/callback/route.ts
// 実装の移動に取り残されて緑のまま残らないことは 7-m (i) が確かめる（名指したファイルを
// import するファイルがちょうど1つ、それが名指した route.ts であること）。

const srcDir = path.join(fileURLToPath(new URL(".", import.meta.url)), "..");

const LAMBDA_CLIENT = "lib/lambda-client.ts";
const CALLBACK_HANDLER = "lib/auth-callback-handler.ts";
const CALLBACK_ROUTE = "app/api/auth/callback/route.ts";
const HTTP_METHODS = ["GET", "POST", "PUT", "PATCH", "DELETE", "HEAD", "OPTIONS"] as const;

interface SourceFile {
  /** src からの相対パス（区切りは `/`）。 */
  readonly file: string;
  readonly text: string;
}

const POPULATION = definePopulation({
  extensions: [".ts", ".tsx"],
  excludesFile: (file) => /\.test\.tsx?$/.test(file) || file.startsWith(`test-support${path.sep}`),
  skipsDirectory: (relative) => relative === "test-support",
});

function toSlash(relative: string): string {
  return relative.split(path.sep).join("/");
}

function readPopulation(): SourceFile[] {
  const walked = POPULATION.walk(srcDir);
  // 走査と数え直しが過不足なく一致すること（片方だけ狭める変異を落とす）。
  expect(walked).toEqual(POPULATION.scan(srcDir));
  return walked.map((relative) => ({
    file: toSlash(relative),
    text: readFileSync(path.join(srcDir, relative), "utf8"),
  }));
}

function parse(text: string): ts.SourceFile {
  return ts.createSourceFile("source.tsx", text, ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX);
}

/** 引用符で囲まれた E-10 の字面（文字列リテラル・置換なしのテンプレートリテラル）を持つか。 */
function hasE10Value(text: string): boolean {
  let found = false;
  const visit = (node: ts.Node): void => {
    if (
      (ts.isStringLiteral(node) || ts.isNoSubstitutionTemplateLiteral(node)) &&
      node.text === "E-10"
    ) {
      found = true;
    }
    ts.forEachChild(node, visit);
  };
  visit(parse(text));
  return found;
}

/** import / 再輸出 / 引数が文字列リテラルの動的 import() / import 型の指定子を構文として読む。 */
function moduleSpecifiers(text: string): string[] {
  const specifiers: string[] = [];
  const visit = (node: ts.Node): void => {
    if (
      (ts.isImportDeclaration(node) || ts.isExportDeclaration(node)) &&
      node.moduleSpecifier !== undefined &&
      ts.isStringLiteral(node.moduleSpecifier)
    ) {
      specifiers.push(node.moduleSpecifier.text);
    } else if (
      ts.isCallExpression(node) &&
      node.expression.kind === ts.SyntaxKind.ImportKeyword &&
      node.arguments.length > 0 &&
      ts.isStringLiteralLike(node.arguments[0])
    ) {
      specifiers.push(node.arguments[0].text);
    } else if (
      ts.isImportTypeNode(node) &&
      ts.isLiteralTypeNode(node.argument) &&
      ts.isStringLiteral(node.argument.literal)
    ) {
      specifiers.push(node.argument.literal.text);
    }
    ts.forEachChild(node, visit);
  };
  visit(parse(text));
  return specifiers;
}

/** 指定子の末尾の区切り（拡張子を除く）。 */
function lastSegment(specifier: string): string {
  const tail = specifier.split("/").pop() ?? "";
  return tail.replace(/\.(tsx?|jsx?|mjs|mts|cjs|cts)$/, "");
}

function baseNameWithoutExtension(file: string): string {
  return lastSegment(file);
}

/** route.ts がエクスポートする HTTP メソッド（宣言・変数・`export { … }`）。 */
function exportedHttpMethods(text: string): string[] {
  const names = new Set<string>();
  const isMethod = (name: string): boolean => (HTTP_METHODS as readonly string[]).includes(name);
  for (const statement of parse(text).statements) {
    const exported =
      ts.canHaveModifiers(statement) &&
      ts.getModifiers(statement)?.some((m) => m.kind === ts.SyntaxKind.ExportKeyword) === true;
    if (exported && ts.isFunctionDeclaration(statement) && statement.name !== undefined) {
      if (isMethod(statement.name.text)) names.add(statement.name.text);
    } else if (exported && ts.isVariableStatement(statement)) {
      for (const declaration of statement.declarationList.declarations) {
        if (ts.isIdentifier(declaration.name) && isMethod(declaration.name.text)) {
          names.add(declaration.name.text);
        }
      }
    } else if (
      ts.isExportDeclaration(statement) &&
      statement.exportClause !== undefined &&
      ts.isNamedExports(statement.exportClause)
    ) {
      for (const element of statement.exportClause.elements) {
        if (isMethod(element.name.text)) names.add(element.name.text);
      }
    }
  }
  return [...names].sort();
}

// --- 判定（実データと合成入力に同じ関数を当てる） -------------------------------

/** 7-i: E-10 の値を持つファイルが、lambda-client とサインインの戻りの処理のファイルのちょうど2つであること。 */
function placementViolations(population: readonly SourceFile[]): string[] {
  const holders = population.filter(({ text }) => hasE10Value(text)).map(({ file }) => file).sort();
  const expected = [CALLBACK_HANDLER, LAMBDA_CLIENT].sort();
  const problems: string[] = [];
  for (const file of holders) {
    if (!expected.includes(file)) problems.push(`許可外のファイルが E-10 の値を持つ: ${file}`);
  }
  for (const file of expected) {
    if (!holders.includes(file)) problems.push(`E-10 の値を持つべきファイルが持たない: ${file}`);
  }
  return problems;
}

function isRouteUnderApi(file: string): boolean {
  return file.startsWith("app/api/") && file.endsWith("/route.ts");
}

/** 7-j・7-l: `contract-provisioning` の区切りをディレクトリの位置に持つ route.ts。 */
function provisioningRouteViolations(routeFiles: readonly string[]): string[] {
  return routeFiles.filter((file) =>
    file.replace(/^app\/api\//, "").split("/").slice(0, -1).includes("contract-provisioning"),
  );
}

/** 7-m: サインインの戻りの処理のファイルへ届く経路の判定。 */
function importViolations(population: readonly SourceFile[]): string[] {
  const problems: string[] = [];
  const handlerName = baseNameWithoutExtension(CALLBACK_HANDLER);

  // (i) 名指したファイルを import するファイルがちょうど1つで、それがサインインの戻りの route.ts。
  const importers = population
    .filter(({ file }) => file !== CALLBACK_HANDLER)
    .filter(({ text }) => moduleSpecifiers(text).some((s) => lastSegment(s) === handlerName))
    .map(({ file }) => file)
    .sort();
  if (importers.length !== 1) {
    problems.push(`(i) サインインの戻りの処理のファイルを import するファイルが ${importers.length} 件: ${importers.join(", ")}`);
  } else if (importers[0] !== CALLBACK_ROUTE) {
    problems.push(`(i) import するファイルがサインインの戻りの route.ts でない: ${importers[0]}`);
  }

  // (ii) どのファイルも、末尾の区切りが route の指定子を持たない。
  for (const { file, text } of population) {
    if (moduleSpecifiers(text).some((s) => lastSegment(s) === "route")) {
      problems.push(`(ii) route を import している: ${file}`);
    }
  }

  // (iii) サインインの戻りの route.ts がエクスポートする HTTP メソッドの関数がちょうど1つ。
  const callbackRoute = population.find(({ file }) => file === CALLBACK_ROUTE);
  if (callbackRoute === undefined) {
    problems.push(`(iii) ${CALLBACK_ROUTE} が母集団にない`);
  } else {
    const methods = exportedHttpMethods(callbackRoute.text);
    if (methods.length !== 1) {
      problems.push(`(iii) ${CALLBACK_ROUTE} がエクスポートする HTTP メソッドが ${methods.length} 個: ${methods.join(", ")}`);
    }
  }
  return problems;
}

// --- 実データ（7-i・7-j・7-m） ---------------------------------------------------

describe("7-i: E-10 の値を持つファイル（母集団を走査して集める）", () => {
  it("lambda-client とサインインの戻りの処理のファイルの、ちょうど2つである", () => {
    const population = readPopulation();
    expect(population.length).toBeGreaterThan(0);

    const holders = population.filter(({ text }) => hasE10Value(text)).map(({ file }) => file).sort();

    expect(holders).toEqual([CALLBACK_HANDLER, LAMBDA_CLIENT].sort());
    expect(placementViolations(population)).toEqual([]);
  });
});

describe("7-j: E-10 のための route.ts を足さない", () => {
  it("route.ts が1件以上列挙され、どれもディレクトリの位置に contract-provisioning の区切りを持たない", () => {
    const routeFiles = readPopulation().map(({ file }) => file).filter(isRouteUnderApi);

    expect(routeFiles.length).toBeGreaterThanOrEqual(1);
    expect(routeFiles).toContain(CALLBACK_ROUTE);
    expect(provisioningRouteViolations(routeFiles)).toEqual([]);
  });
});

describe("7-m: サインインの戻りの処理のファイルへ届く経路", () => {
  it("(i)〜(iii) をすべて満たす（import するのはサインインの戻りの route.ts だけ・route を import しない・メソッドは1つ）", () => {
    expect(importViolations(readPopulation())).toEqual([]);
  });

  it("(iii) 動的 import で読んだサインインの戻りの route.ts がエクスポートする HTTP メソッドの関数が、ちょうど1つ（bff-wiring.md 6-h と同じ読み方）", async () => {
    const loaded = (await import(
      /* @vite-ignore */ pathToFileURL(path.join(srcDir, CALLBACK_ROUTE)).href
    )) as Record<string, unknown>;

    const methods = HTTP_METHODS.filter((method) => typeof loaded[method] === "function");

    expect(methods).toEqual(["GET"]);
  });
});

// --- 陽性対照（7-k・7-l・7-n） ---------------------------------------------------

describe("7-k（陽性対照）: 7-i の判定を合成入力へ当てる", () => {
  const valid: SourceFile[] = [
    { file: LAMBDA_CLIENT, text: 'export type R = { endpoint: "E-10" };' },
    { file: CALLBACK_HANDLER, text: 'export const call = { endpoint: "E-10" };' },
    { file: "lib/auth-handlers.ts", text: "export const x = 1;" },
    { file: "lib/work-month-handlers.ts", text: "export const y = 1;" },
  ];

  it("対: 許可された2つだけが E-10 の値を持つ合成入力は違反にならない（常に違反を返す判定を緑にしない）", () => {
    expect(placementViolations(valid)).toEqual([]);
  });

  it.each([
    {
      name: "(i) 許可外の src/lib/ のファイル（work-month-handlers.ts の位置）が E-10 の値を持つ",
      replace: { file: "lib/work-month-handlers.ts", text: "export const y = 'E-10';" },
    },
    {
      name: "(ii) src/app/api/ 配下の route.ts の位置が E-10 の値を持つ",
      add: { file: "app/api/work-months/own/route.ts", text: 'export const z = `E-10`;' },
    },
    {
      name: "(iii) サインインの開始・ロール切替を置くファイル（auth-handlers.ts の位置）が E-10 の値を持つ",
      replace: { file: "lib/auth-handlers.ts", text: 'export const role = { endpoint: "E-10" };' },
    },
  ])("$name → 違反として検出される", ({ replace, add }) => {
    const population = valid
      .map((entry) => (replace !== undefined && entry.file === replace.file ? replace : entry))
      .concat(add === undefined ? [] : [add]);

    expect(placementViolations(population).length).toBeGreaterThan(0);
  });

  it("許可された2つの片方でも E-10 の値を持たなければ違反として検出される（0件・片方だけを一致とみなさない）", () => {
    const withoutHandler = valid.map((entry) =>
      entry.file === CALLBACK_HANDLER ? { ...entry, text: "export const call = 1;" } : entry,
    );

    expect(placementViolations(withoutHandler).length).toBeGreaterThan(0);
  });

  it("コメントの中の語は数えない（引用符つきの E-10 がコメントにあるだけのファイルは持たないとみなす）", () => {
    expect(hasE10Value('// "E-10" を呼ぶ\nexport const a = 1;')).toBe(false);
    expect(hasE10Value('export const a = "E-10";')).toBe(true);
  });
});

describe("7-l（陽性対照）: 7-j の判定を合成入力へ当てる", () => {
  it("src/app/api/contract-provisioning/route.ts の位置にある route.ts は違反として検出される", () => {
    expect(
      provisioningRouteViolations([
        "app/api/auth/callback/route.ts",
        "app/api/contract-provisioning/route.ts",
      ]),
    ).toEqual(["app/api/contract-provisioning/route.ts"]);
  });

  it("対: contract-provisioning を持たない route.ts だけの合成入力は違反にならない", () => {
    expect(
      provisioningRouteViolations(["app/api/auth/callback/route.ts", "app/api/contracts/route.ts"]),
    ).toEqual([]);
  });
});

describe("7-n（陽性対照）: 7-m の判定を合成入力へ当てる", () => {
  const CALLBACK_ROUTE_TEXT =
    'import { handleSignInCallback } from "@/lib/auth-callback-handler";\nexport async function GET(r: Request) { return handleSignInCallback(r); }';
  const valid: SourceFile[] = [
    { file: CALLBACK_HANDLER, text: "export const handleSignInCallback = 1;" },
    { file: "lib/auth-handlers.ts", text: "export const handleRoleSwitch = 1;" },
    { file: "lib/foo.ts", text: "export const foo = 1;" },
    { file: CALLBACK_ROUTE, text: CALLBACK_ROUTE_TEXT },
    { file: "app/api/auth/role/route.ts", text: "export async function POST() {}" },
  ];

  const replace = (file: string, text: string): SourceFile[] =>
    valid.map((entry) => (entry.file === file ? { file, text } : entry));

  it("対: サインインの戻りの route.ts だけがサインインの戻りの処理のファイルを import し、メソッドが1つの合成入力は違反にならない", () => {
    expect(importViolations(valid)).toEqual([]);
  });

  const roleImport = (specifier: string): SourceFile[] =>
    replace("app/api/auth/role/route.ts", `import { x } from "${specifier}";\nexport async function POST() {}`);

  it.each([
    { name: "(i) ロール切替の route.ts がサインインの戻りの処理のファイルを import する", population: roleImport("@/lib/auth-callback-handler") },
    {
      name: "(ii) 新しい名前の route.ts が同じファイルを import する",
      population: [
        ...valid,
        { file: "app/api/auth/other/route.ts", text: 'import { x } from "@/lib/auth-callback-handler";\nexport async function GET() {}' },
      ],
    },
    {
      name: "(iii) src/lib/ の別のファイルが同じファイルを export … from で再輸出する",
      population: replace("lib/auth-handlers.ts", 'export { handleSignInCallback } from "./auth-callback-handler";'),
    },
    {
      name: "(iv-1) 同じファイルを動的 import() で読む",
      population: replace("lib/foo.ts", 'export const load = () => import("./auth-callback-handler");'),
    },
    {
      name: "(iv-2) 同じファイルを import type で読む",
      population: replace("lib/foo.ts", 'import type { X } from "./auth-callback-handler";\nexport type Y = X;'),
    },
    { name: "(v-1) 指定子が @/lib/…", population: roleImport("@/lib/auth-callback-handler") },
    { name: "(v-2) 指定子が相対（../…）", population: roleImport("../../../../lib/auth-callback-handler") },
    { name: "(v-3) 指定子が拡張子つき", population: roleImport("@/lib/auth-callback-handler.ts") },
    {
      name: "(i') import するのは1件だけだが、それがサインインの戻りの route.ts ではない（role/route.ts だけが import する）",
      population: replace(CALLBACK_ROUTE, "export async function GET() {}").map((entry) =>
        entry.file === "app/api/auth/role/route.ts"
          ? { ...entry, text: 'import { x } from "@/lib/auth-callback-handler";\nexport async function POST() {}' }
          : entry,
      ),
    },
    {
      name: "(vi) どのファイルもサインインの戻りの処理のファイルを import しない（0件）",
      population: replace(CALLBACK_ROUTE, "export async function GET() {}"),
    },
    {
      name: "(vii) src/lib/ のファイルが src/app/api/ 配下の route.ts を import する",
      population: replace("lib/foo.ts", 'import { GET } from "@/app/api/auth/callback/route";\nexport const g = GET;'),
    },
    {
      name: "(viii) サインインの戻りの route.ts が HTTP メソッドの関数を2つエクスポートする",
      population: replace(CALLBACK_ROUTE, `${CALLBACK_ROUTE_TEXT}\nexport async function POST(r: Request) { return handleSignInCallback(r); }`),
    },
  ])("$name → 違反として検出される", ({ population }) => {
    expect(importViolations(population).length).toBeGreaterThan(0);
  });
});
