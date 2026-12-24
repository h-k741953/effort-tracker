/** @vitest-environment jsdom */
import { afterEach, describe, expect, it, vi } from "vitest";
import { render, screen, cleanup } from "@testing-library/react";
import { Button, buttonClassName, type ButtonVariant } from "./button";

// docs/specs/design-system.md AC-6-2（検証手段は AC-10-5・AC-10-6）。

afterEach(() => {
  cleanup();
});

describe("Button - AC-6-2", () => {
  it("<button> を出力し、type の既定は 'button' である", () => {
    render(<Button>送信</Button>);
    const button = screen.getByRole("button", { name: "送信" });
    expect(button.tagName).toBe("BUTTON");
    expect(button.getAttribute("type")).toBe("button");
  });

  it("children をそのまま表示する", () => {
    render(<Button>保存する</Button>);
    expect(screen.getByText("保存する")).toBeTruthy();
  });

  it("button の標準属性（onClick 等）を透過する", () => {
    const onClick = vi.fn();
    render(<Button onClick={onClick}>押す</Button>);
    screen.getByRole("button", { name: "押す" }).click();
    expect(onClick).toHaveBeenCalledTimes(1);
  });

  // AC-10-5: variant は primary / secondary / danger の3値のみ。
  it("型: variant は primary / secondary / danger の3値のみである（AC-10-5）", () => {
    // @ts-expect-error variant は3値のリテラルユニオンのみ許可される
    const invalid = <Button variant="tertiary">x</Button>;
    void invalid;
  });
});

// docs/specs/ui-shell-links-loading.md AC-2 の 2-5・2-6（検証手段は AC-5）。
describe("buttonClassName と variant のホバー", () => {
  const VARIANTS: readonly ButtonVariant[] = ["primary", "secondary", "danger"];

  /** <Button variant={variant}> を描き、class の語を重複なく整列して返す。 */
  function renderedWords(variant: ButtonVariant): string[] {
    const { container, unmount } = render(<Button variant={variant}>x</Button>);
    const words = sortedWords(container.querySelector("button")?.className ?? "");
    unmount();
    expect(words.length).toBeGreaterThan(0);
    return words;
  }

  function sortedWords(className: string): string[] {
    return [...new Set(className.split(/\s+/).filter(Boolean))].sort();
  }

  it.each(VARIANTS)("2-5: buttonClassName(%s) の語の集合が、Button の class の語の集合と一致する", (variant) => {
    expect(sortedWords(buttonClassName(variant))).toEqual(renderedWords(variant));
  });

  it.each(["primary", "danger"] as const)("2-6: %s の hover のバリアントを持つ語は、既存の持ち上がりだけである", (variant) => {
    const hoverWords = renderedWords(variant).filter((word) =>
      word.split(":").slice(0, -1).some((v) => v.includes("hover")),
    );
    expect(hoverWords).toEqual(["motion-safe:hover:translate-y-(--et-btn-lift)"]);
  });
});
