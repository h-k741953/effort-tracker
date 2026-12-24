// docs/specs/web-screens-implementation-design.md W-1。値は props で受ける。ログイン画面からは使わない。
// 固定の組み立ては docs/specs/ui-shell-links-loading.md AC-1。

import type { ReactNode } from "react";
import type { SideNavCurrent, WorkMonthLocation } from "@/lib/side-nav-items";
import type { Theme } from "@/lib/theme-cookie";
import type { Viewer } from "@/lib/viewer";
import { AppSideNav } from "./app-side-nav";
import { SiteHeader } from "./site-header";

export function AppShell({
  viewer,
  theme,
  current,
  children,
}: {
  viewer: Viewer;
  theme: Theme;
  current: SideNavCurrent | WorkMonthLocation;
  children: ReactNode;
}) {
  return (
    <div className="flex h-dvh flex-col print:h-auto">
      <SiteHeader viewer={viewer} theme={theme} screen="app" />
      {/* min-h-0: 無いと中身の高さまで伸び、下の2つがスクロールしない（AC-1 の組み立て (B)） */}
      <div className="flex min-h-0 flex-1">
        {/* grid: 項目があふれてもメニューの地が途切れない（AC-1 の組み立て (C)） */}
        <div className="relative grid shrink-0 overflow-y-auto print:overflow-visible">
          <AppSideNav viewer={viewer} current={current} />
        </div>
        {/* relative: sr-only の要素が文書全体をスクロールさせるのを防ぐ（AC-1 の組み立て (D)） */}
        <main
          tabIndex={0}
          className="relative flex min-w-0 flex-1 flex-col gap-4 overflow-y-auto p-6 focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-focus-ring print:overflow-visible"
        >
          {children}
        </main>
      </div>
    </div>
  );
}
