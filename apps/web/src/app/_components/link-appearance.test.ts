// docs/specs/ui-shell-links-loading.md AC-2（2-3・2-4・2-5）。AC-5 の「2-4 の述語・2-3 の取りこぼし・2-5 の書き写し」の行。
// (i) 述語の判別力、(ii) app/_components/ 直下の実装に underline が無い、
// (iii) 押下の縮みの語を持つ実装が components/button.tsx だけ（クラスを書き写さない）。
// (ii)(iii) は構文木で文字列・テンプレートだけを読む（コメントは数えない）。

import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import ts from "typescript";
import { describe, expect, it } from "vitest";
import { classWords, linkAppearanceViolations, renderSecondaryButtonClass } from "@/test-support/link-appearance";
import { DEEP_FIXTURE_DIR, definePopulation, withFixture, type Population } from "@/test-support/source-population";

const srcDir = fileURLToPath(new URL("../../", import.meta.url));
const componentsDir = path.join(srcDir, "app", "_components");

const UNDERLINE = "underline";
const PRESS_WORD = "motion-safe:active:scale-(--et-press)";

/** (ii) の母集団: root 直下の実装 *.tsx。 */
const DIRECT_TSX = definePopulation({
  extensions: [".tsx"],
  excludesFile: (file) => /\.test\.tsx?$/.test(file) || file.includes(path.sep),
  skipsDirectory: () => true,
});

/** (iii) の母集団: src 配下の実装 *.ts / *.tsx（テストと test-support/ を除く）。 */
const IMPLEMENTATION = definePopulation({
  extensions: [".ts", ".tsx"],
  excludesFile: (file) => /\.test\.tsx?$/.test(file) || file.startsWith(`test-support${path.sep}`),
  skipsDirectory: (relative, name) => relative === "test-support" || name === "node_modules",
});

/** 文字列リテラルと、テンプレート（置換の無い形、置換のある形の head・middle・tail）の中身に、word が1語としてあるか。 */
function hasWordInStrings(text: string, word: string): boolean {
  const source = ts.createSourceFile("source.tsx", text, ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX);
  let found = false;
  const visit = (node: ts.Node): void => {
    if (
      (ts.isStringLiteral(node) ||
        ts.isNoSubstitutionTemplateLiteral(node) ||
        ts.isTemplateHead(node) ||
        ts.isTemplateMiddle(node) ||
        ts.isTemplateTail(node)) &&
      classWords(node.text).includes(word)
    ) {
      found = true;
    }
    ts.forEachChild(node, visit);
  };
  visit(source);
  return found;
}

/** 母集団のうち、word を持つファイル。母集団が0件、または数え直しと食い違えば失敗。 */
function filesWithWord(population: Population, root: string, word: string): string[] {
  const files = population.walk(root);
  expect(files.length, `${root} の走査が0件である。`).toBeGreaterThan(0);
  expect(files).toEqual(population.scan(root));
  return files.filter((file) => hasWordInStrings(readFileSync(path.join(root, file), "utf8"), word));
}

describe("(i) 2-4 の述語", () => {
  const secondary = renderSecondaryButtonClass();

  it("secondary の語だけの class は適合", () => {
    expect(linkAppearanceViolations(secondary, secondary)).toEqual([]);
  });

  it.each([
    "w-full",
    "shrink-0",
    "self-start",
    "justify-self-end",
    "m-1",
    "mx-auto",
    "my-1",
    "mt-2",
    "mr-2",
    "mb-2",
    "ml-2",
  ])("配置の語 %s を足した class は適合", (word) => {
    expect(linkAppearanceViolations(`${secondary} ${word}`, secondary)).toEqual([]);
  });

  it.each([
    "text-foreground",
    "px-4",
    "border-primary",
    "font-bold",
    "hover:bg-surface",
    "hover:w-full",
    "md:mt-2",
  ])("%s を足した class は、その語が違反", (word) => {
    expect(linkAppearanceViolations(`${secondary} ${word}`, secondary)).toEqual([`2-4 配置でない: ${word}`]);
  });

  it.each(["underline", "text-primary"])("%s を足した class は、2-3 と 2-4 の違反", (word) => {
    expect(linkAppearanceViolations(`${secondary} ${word}`, secondary)).toEqual([
      `2-3 禁止: ${word}`,
      `2-4 配置でない: ${word}`,
    ]);
  });

  it("secondary の語が1つでも欠けた class は、その語が不足", () => {
    for (const missing of classWords(secondary)) {
      const rest = classWords(secondary).filter((w) => w !== missing);
      expect(linkAppearanceViolations(rest.join(" "), secondary)).toEqual([`2-2 不足: ${missing}`]);
    }
  });
});

describe("(ii) 2-3: app/_components/ 直下の実装に underline の語が無い", () => {
  it("文字列・テンプレートの中に underline を持つファイルが無い", () => {
    expect(filesWithWord(DIRECT_TSX, componentsDir, UNDERLINE)).toEqual([]);
  });

  it("陽性対照: 走査は、直下の実装 *.tsx の違反を拾い、下の階層と検査ファイルは読まない", () => {
    const violation = 'export const c = "text-sm underline";';
    withFixture(
      {
        "bad.tsx": violation,
        "good.tsx": "// underline\nexport const c = 1;",
        "bad.test.tsx": violation,
        [path.join("nested", "deep.tsx")]: violation,
      },
      (root) => expect(filesWithWord(DIRECT_TSX, root, UNDERLINE)).toEqual(["bad.tsx"]),
    );
  });
});

describe("(iii) 2-5: ボタンのクラスを書き写さない", () => {
  it(`文字列・テンプレートの中に ${PRESS_WORD} を持つ実装は components/button.tsx だけ`, () => {
    expect(filesWithWord(IMPLEMENTATION, srcDir, PRESS_WORD)).toEqual([path.join("components", "button.tsx")]);
  });

  it("陽性対照: 走査は、深い階層の .ts / .tsx の書き写しを拾い、test-support/ と検査ファイルは読まない", () => {
    const copy = `export const c = "px-3 ${PRESS_WORD}";`;
    withFixture(
      {
        [path.join(DEEP_FIXTURE_DIR, "copy.ts")]: copy,
        [path.join(DEEP_FIXTURE_DIR, "copy.tsx")]: copy,
        [path.join("test-support", "helper.ts")]: copy,
        "x.test.ts": copy,
        "comment.ts": `// ${PRESS_WORD}\nexport const c = 1;`,
      },
      (root) =>
        expect(filesWithWord(IMPLEMENTATION, root, PRESS_WORD)).toEqual([
          path.join(DEEP_FIXTURE_DIR, "copy.ts"),
          path.join(DEEP_FIXTURE_DIR, "copy.tsx"),
        ]),
    );
  });
});

describe("(ii)(iii) の読み方の対照", () => {
  it.each([UNDERLINE, PRESS_WORD])("%s を、文字列とテンプレートのどの形でも読む", (word) => {
    for (const text of [
      `const c = "a ${word}";`,
      `const c = '${word} a';`,
      `const e = <a className="a ${word}" />;`,
      `const c = \`a ${word}\`;`,
      `const c = \`${word} \${x}\`;`,
      `const c = \`\${x} ${word} \${y}\`;`,
      `const c = \`\${x} ${word}\`;`,
    ]) {
      expect(hasWordInStrings(text, word), text).toBe(true);
    }
  });

  it.each([UNDERLINE, PRESS_WORD])("%s がコメントや JSX の本文にあるだけなら読まない", (word) => {
    for (const text of [
      `// "${word}"\nconst c = 1;`,
      `/* \`${word}\` */\nconst c = 1;`,
      `const e = <p>{/* "${word}" */}</p>;`,
      `const e = <p>${word}</p>;`,
    ]) {
      expect(hasWordInStrings(text, word), text).toBe(false);
    }
  });
});
