/** @vitest-environment jsdom */
import { afterEach, describe, expect, it, vi } from "vitest";
import { act, cleanup, render, waitFor } from "@testing-library/react";
import type { Viewer } from "@/lib/viewer";
import { CONTRACTS_PATH, CONTRACT_A, contractsBody, installFakeFetch, jsonResponse } from "@/test-support/work-month-list";
import { AppShell } from "./app-shell";

// docs/specs/ui-shell-links-loading.md AC-1（1-1〜1-8）。AC-5 の表の「1-1〜1-7」「1-8」。
// jsdom は配置を計算しないため、クラスの有無と要素の組み立てまでを読む（限界 5-1）。
// AppShell は本物の SiteHeader・AppSideNav で描く。next/navigation だけを vi.mock し、fetch は手書きの Fake。

vi.mock("next/navigation", () => ({
  useRouter: () => ({ refresh: vi.fn(), push: vi.fn(), replace: vi.fn() }),
}));

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

const ENGINEER: Viewer = { kind: "signed-in", role: "Engineer" };

/** 描いて、技術者のサイドバーの契約取得が済むまで待つ。 */
async function renderShell(): Promise<HTMLElement> {
  const fake = installFakeFetch({ [CONTRACTS_PATH]: () => jsonResponse(contractsBody([CONTRACT_A])) });
  const { container } = render(
    <AppShell viewer={ENGINEER} theme="light" current="help">
      <p>本文</p>
    </AppShell>,
  );
  await waitFor(() => expect(fake.count(CONTRACTS_PATH)).toBe(1));
  await act(async () => {
    await new Promise((resolve) => setTimeout(resolve, 0));
  });
  return container;
}

function found(element: Element | null | undefined, what: string): Element {
  expect(element ?? null, `${what} が無い`).not.toBeNull();
  return element as Element;
}

/**
 * 「AC-1 の組み立て」の (A)〜(D) を、条文の構造で引く。
 * (A) は AppShell の最も外側の要素で、子はヘッダーと (B)。(B) はメニューと本文を並べる。
 * (C) は <nav> を包み <main> を含まない。(D) は <main>。
 */
function parts(container: HTMLElement) {
  expect(
    [...container.children].map((el) => el.tagName),
    "AppShell の最も外側の要素は1つ（(A)）",
  ).toHaveLength(1);
  const a = found(container.firstElementChild, "(A)");
  expect(a.children, "(A) の子はヘッダーと (B) の2つ").toHaveLength(2);
  const header = found(a.children[0], "(A) の1つ目の子（ヘッダー）");
  expect(header.tagName, "(A) の1つ目の子はヘッダー").toBe("HEADER");
  const b = found(a.children[1], "(B)");
  const nav = found(container.querySelector("nav"), "<nav>");
  const d = found(container.querySelector("main"), "(D) <main>");
  const c = found(nav.parentElement, "(C)");
  expect(c.parentElement === b, "(C)（<nav> を包む要素）は (B) の子").toBe(true);
  expect(d.parentElement === b, "(D) <main> は (B) の子").toBe(true);
  expect(c.contains(d), "(C) は <main> を含まない").toBe(false);
  return { a, b, c, d, header, nav };
}

/** required のうち、element の class の語（空白区切りの集合）に無いもの。 */
function missingWords(element: Element, required: readonly string[]): string[] {
  return required.filter((word) => !element.classList.contains(word));
}

const RING_WORDS = ["focus-visible:ring-2", "focus-visible:ring-inset", "focus-visible:ring-focus-ring"];

const ASSEMBLY = {
  a: ["flex", "flex-col", "h-dvh", "print:h-auto"],
  b: ["flex", "flex-1", "min-h-0"],
  c: ["relative", "grid", "shrink-0", "overflow-y-auto", "print:overflow-visible"],
  // 前半の5語は、条文の「既存のクラス」。
  d: ["flex", "flex-1", "flex-col", "gap-4", "p-6", "relative", "min-w-0", "overflow-y-auto", "print:overflow-visible"],
} as const;

describe("AC-1 の組み立て（1-1〜1-5）", () => {
  it("(A)〜(D) を条文の構造で引ける", async () => {
    parts(await renderShell());
  });

  it.each([
    ["(A) 最も外側の要素", "a"],
    ["(B) メニューと本文を並べる要素", "b"],
    ["(C) <nav> を包む要素", "c"],
    ["(D) <main>", "d"],
  ] as const)("%s は、組み立て表のクラスをすべて持つ", async (name, key) => {
    const element = parts(await renderShell())[key];
    expect(missingWords(element, ASSEMBLY[key]), `${name} に足りないクラス`).toEqual([]);
  });

  it("overflow-y-auto を持つ要素はちょうど2つで、一方が <main>、他方は <nav> を含み <main> を含まない。<header> はどちらの中にも無い", async () => {
    const container = await renderShell();
    const main = found(container.querySelector("main"), "<main>");
    const nav = found(container.querySelector("nav"), "<nav>");
    const header = found(container.querySelector("header"), "<header>");
    // 母集団は描画した全要素（手で並べない）。
    const scrollers = [...document.body.querySelectorAll("*")].filter((el) => el.classList.contains("overflow-y-auto"));
    expect(
      scrollers.map((el) => el.tagName),
      "overflow-y-auto を持つ要素はちょうど2つ",
    ).toHaveLength(2);
    expect(scrollers.filter((el) => el === main), "一方が <main>").toHaveLength(1);
    const other = found(
      scrollers.find((el) => el !== main),
      "<main> でない方のスクロールする要素",
    );
    expect(other.contains(nav), "他方は <nav> を含む").toBe(true);
    expect(other.contains(main), "他方は <main> を含まない").toBe(false);
    expect(
      scrollers.filter((el) => el.contains(header)),
      "<header> はどちらの中にも無い",
    ).toEqual([]);
  });
});

/** クラスの語からバリアントを除く。`[...]`・`(...)` の中のコロンは区切りにしない。 */
function withoutVariants(word: string): string {
  let depth = 0;
  let start = 0;
  for (let i = 0; i < word.length; i++) {
    const ch = word[i];
    if (ch === "[" || ch === "(") depth++;
    else if (ch === "]" || ch === ")") depth--;
    else if (ch === ":" && depth === 0) start = i + 1;
  }
  return word.slice(start);
}

/** AC-5「1-1〜1-7」の行が挙げる接頭辞。 */
const FIXED_BASE_PREFIXES = [
  // 変形
  "transform",
  "translate-",
  "scale-",
  "rotate-",
  "skew-",
  // フィルタ
  "filter",
  "blur",
  "brightness-",
  "contrast-",
  "drop-shadow",
  "grayscale",
  "hue-rotate-",
  "invert",
  "saturate-",
  "sepia",
  "backdrop-",
  // ほか
  "perspective-",
  "contain-",
  "will-change-",
];

/** position: fixed の基準を変える指定の語か（1-6）。 */
function changesFixedBase(word: string): boolean {
  const body = withoutVariants(word).replace(/^-/, "");
  return FIXED_BASE_PREFIXES.some((prefix) => body.startsWith(prefix));
}

describe("position: fixed の基準を変える指定が無い（1-6）", () => {
  it("<main> と、AppShell の中のその祖先の class に、違反の語が無い", async () => {
    const container = await renderShell();
    const { a, d } = parts(container);
    const chain: Element[] = [];
    for (let el: Element | null = d; el !== null && el !== container; el = el.parentElement) chain.push(el);
    // 空の走査で緑にしない。
    expect(chain.includes(d), "走査の対象に <main> がある").toBe(true);
    expect(chain.includes(a), "走査の対象に (A) がある").toBe(true);
    expect(
      chain.flatMap((el) => [...el.classList].filter(changesFixedBase).map((word) => `${el.tagName}: ${word}`)),
    ).toEqual([]);
  });

  it.each([
    "will-change-transform",
    "-translate-y-1",
    "drop-shadow-md",
    "print:will-change-transform",
    "md:hover:-translate-y-1",
    "[&:hover]:scale-95",
  ])("陽性対照: %s は違反と読む", (word) => {
    expect(changesFixedBase(word)).toBe(true);
  });

  it.each([
    "transform",
    "translate-x-1",
    "scale-95",
    "rotate-3",
    "skew-x-1",
    "filter",
    "blur",
    "brightness-50",
    "contrast-50",
    "drop-shadow",
    "grayscale",
    "hue-rotate-15",
    "invert",
    "saturate-50",
    "sepia",
    "backdrop-blur",
    "perspective-near",
    "contain-paint",
    "will-change-scroll",
  ])("陽性対照（接頭辞ごと）: %s は違反と読む", (word) => {
    expect(changesFixedBase(word)).toBe(true);
  });

  it("適合側の対照: 組み立て表とリングのクラスは違反と読まない", () => {
    const words = [...Object.values(ASSEMBLY).flat(), ...RING_WORDS];
    expect(words.filter(changesFixedBase)).toEqual([]);
  });
});

describe("本文にフォーカスを当ててスクロールできる（1-7）", () => {
  it('<main> の tabindex が "0"', async () => {
    const container = await renderShell();
    const main = found(container.querySelector("main"), "<main>");
    expect(main.getAttribute("tabindex")).toBe("0");
  });

  it("<main> はフォーカス時のリングの3語を持つ", async () => {
    const container = await renderShell();
    const main = found(container.querySelector("main"), "<main>");
    expect(missingWords(main, RING_WORDS), "<main> に足りないリングのクラス").toEqual([]);
  });
});

describe("印刷では固定を解く（1-8）", () => {
  it.each([
    ["(A) 最も外側の要素", "a", "print:h-auto"],
    ["(C) <nav> を包む要素", "c", "print:overflow-visible"],
    ["(D) <main>", "d", "print:overflow-visible"],
  ] as const)("%s に print: の指定がある", async (name, key, word) => {
    const element = parts(await renderShell())[key];
    expect(missingWords(element, [word]), `${name} に足りないクラス`).toEqual([]);
  });
});
