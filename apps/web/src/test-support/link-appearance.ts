// docs/specs/ui-shell-links-loading.md AC-2（2-2〜2-4）の判定。AC-5 の「2-1〜2-4」の行のとおり、
// 各部品の検査と app/_components/link-appearance.test.ts が同じ述語を使う。
// 期待するクラスは持たない（<Button variant="secondary"> を描いて取る）。

import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { Button } from "@/components/button";

/** class の文字列を語へ分ける。 */
export function classWords(className: string): string[] {
  return className.split(/\s+/).filter(Boolean);
}

/** <Button variant="secondary"> を描き、その button の class を返す。読めなければ投げる（空との比較を緑にしない）。 */
export function renderSecondaryButtonClass(): string {
  const html = renderToStaticMarkup(createElement(Button, { variant: "secondary" }));
  const className = /^<button [^>]*class="([^"]*)"/.exec(html)?.[1];
  if (className === undefined || classWords(className).length === 0) {
    throw new Error(`secondary の Button の class を読めない: ${html}`);
  }
  return className;
}

/** 2-4 の配置の語。バリアント（`:`）を持つ語は、どれも当たらない。 */
const PLACEMENT_WORD = /^(?:w-full|shrink-0|(?:self|justify-self|m|mx|my|mt|mr|mb|ml)-[^:]+)$/;

/** 2-3 がリンクに持たせない語。 */
const FORBIDDEN_WORDS: readonly string[] = ["underline", "text-primary"];

/**
 * リンクの class が AC-2 の 2-2〜2-4 に反する箇所を、理由つきの語の並びで返す。適合なら空。
 * - 不足: secondary の Button の語のうち、リンクに無いもの（2-2）
 * - 禁止: underline・text-primary（2-3）
 * - 配置でない: secondary の語を除いた残りのうち、配置の語でないもの（2-4）
 */
export function linkAppearanceViolations(linkClassName: string, secondaryClassName: string): string[] {
  const link = new Set(classWords(linkClassName));
  const secondary = new Set(classWords(secondaryClassName));
  return [
    ...[...secondary].filter((w) => !link.has(w)).map((w) => `2-2 不足: ${w}`),
    ...[...link].filter((w) => FORBIDDEN_WORDS.includes(w)).map((w) => `2-3 禁止: ${w}`),
    ...[...link].filter((w) => !secondary.has(w) && !PLACEMENT_WORD.test(w)).map((w) => `2-4 配置でない: ${w}`),
  ];
}
