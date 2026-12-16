import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
// docs/specs/engineer-contract-provisioning.md AC-7 の検査 7-a〜7-e・7-h（サインインの戻りが
// E-10 を呼ぶ振る舞い）と、7-6（応答の前に E-10 を待つ・再試行しない）。
// 7-f（拒否の経路では呼ばない）・7-g（従来の構成欠落では呼ばない）は、入力を共有する既存の検査
// （auth-handlers.test.ts の 12-c〜12-g、auth-handlers-misconfigured.test.ts の 7-a・7-d）に置く。
//
// - サインインの戻りの処理のファイル（7-9）は `./auth-callback-handler`。ファイル名は本仕様が
//   固定せず、テストが名指す（7-9「ファイル名は本仕様で固定しない（テストが名指してよい）」）。
//   サインインの開始・ロール切替（`./auth-handlers`）とは別のファイルである。
// - lambda-client は手書きの Fake で受け（7-3）、外部へ通信しない。トークンエンドポイントも
//   手書きの Fake（globalThis.fetch の差し替え）。時刻・鍵・トークンは test-support の固定値。
// - 呼ばない側と呼ぶ側を対で検査する（7-a の「ちょうど1回」が対）。
import type { Environment } from "./auth-config";
import { handleSignInCallback } from "./auth-callback-handler";
import type { DomainApiRequest, LambdaClient, LambdaClientResult } from "./lambda-client";
import { ROLE_COOKIE_NAME } from "./role-cookie";
import {
  OAUTH_CODE_VERIFIER_COOKIE_NAME,
  OAUTH_STATE_COOKIE_NAME,
  SESSION_COOKIE_NAME,
} from "./session-cookie";
import {
  ENVIRONMENT,
  NOW,
  SUB,
  buildIdToken,
  environmentWithEmpty,
  environmentWithout,
  fakePublicKeySource,
  signedRoleCookieValue,
  tamperedRoleCookieValue,
} from "../test-support/bff-wiring";
import { fakeClient } from "../test-support/bff-wiring-handlers";

const STATE = "dummy-state-0123456789";
const CODE_VERIFIER = "dummy-code-verifier-0123456789abcdefghij";
const AUTHORIZATION_CODE = "dummy-authorization-code-0001";

// --- トークンエンドポイントの手書き Fake（成功して正当な ID トークンを返す） ----------

const originalFetch = globalThis.fetch;

beforeEach(() => {
  globalThis.fetch = (async () =>
    new Response(JSON.stringify({ id_token: buildIdToken() }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    })) as unknown as typeof fetch;
});

afterEach(() => {
  globalThis.fetch = originalFetch;
});

// --- 入力と応答の読み取り ----------------------------------------------------

/** 成功する戻り（state・一時 Cookie・認可コードがそろう。12-c の受理側と同じ）。 */
function successfulCallback(roleCookieValue?: string): Request {
  const url = new URL("https://public.example.test/api/auth/callback");
  url.searchParams.set("code", AUTHORIZATION_CODE);
  url.searchParams.set("state", STATE);
  const cookies = [
    `${OAUTH_STATE_COOKIE_NAME}=${STATE}`,
    `${OAUTH_CODE_VERIFIER_COOKIE_NAME}=${CODE_VERIFIER}`,
  ];
  if (roleCookieValue !== undefined) {
    cookies.push(`${ROLE_COOKIE_NAME}=${roleCookieValue}`);
  }
  return new Request(url.toString(), { method: "GET", headers: { Cookie: cookies.join("; ") } });
}

function run(
  lambdaClient: LambdaClient,
  options: { roleCookieValue?: string; environment?: Environment } = {},
): Promise<Response> {
  return handleSignInCallback(successfulCallback(options.roleCookieValue), {
    now: NOW,
    environment: options.environment ?? ENVIRONMENT,
    publicKeyResolver: fakePublicKeySource,
    lambdaClient,
  });
}

/** 「応答が同じ」の単位: ステータス・Location・Set-Cookie の集まり（7-4）。 */
function summary(response: Response): {
  status: number;
  location: string | null;
  setCookies: string[];
} {
  return {
    status: response.status,
    location: response.headers.get("Location"),
    setCookies: [...response.headers.getSetCookie()].sort(),
  };
}

function throwingClient(): { client: LambdaClient; calls: DomainApiRequest[] } {
  const calls: DomainApiRequest[] = [];
  return {
    calls,
    client: {
      async call(request) {
        calls.push(request);
        throw new Error("lambda-client の例外（テスト用）");
      },
    },
  };
}

// --- 7-a --------------------------------------------------------------------

describe("7-a: 成功する戻り（ロール Cookie なし・署名鍵あり）", () => {
  it("E-10 がちょうど1回、検証したトークンの sub と Engineer で呼ばれる", async () => {
    const { client, calls } = fakeClient();

    await run(client);

    expect(calls).toEqual([{ endpoint: "E-10", actor: { id: SUB, role: "Engineer" } }]);
  });

  it("応答は従来どおり（302・セッション Cookie・一時 Cookie の破棄）で、トークンをドメイン API へ渡さない（7-7）", async () => {
    const { client, calls } = fakeClient();
    const idToken = buildIdToken();

    const response = await run(client);

    expect(response.status).toBe(302);
    expect(response.headers.get("Location")).toBe("/");
    const setCookies = response.headers.getSetCookie();
    expect(setCookies.some((c) => c.startsWith(`${SESSION_COOKIE_NAME}=${idToken}`))).toBe(true);
    for (const name of [OAUTH_STATE_COOKIE_NAME, OAUTH_CODE_VERIFIER_COOKIE_NAME]) {
      expect(setCookies.some((c) => c.startsWith(`${name}=;`) && /Max-Age=0/i.test(c))).toBe(true);
    }
    expect(calls).toHaveLength(1);
    expect(JSON.stringify(calls)).not.toContain(idToken);
  });
});

// --- 7-b・7-c ----------------------------------------------------------------

describe("7-b・7-c: ロール Cookie の確定（bff-wiring.md AC-4-2 と同じ）", () => {
  it("7-b: 正当に署名された Approver のロール Cookie では、role: Approver で1回呼ばれる（呼ばないことにならない）", async () => {
    const { client, calls } = fakeClient();

    await run(client, { roleCookieValue: signedRoleCookieValue("Approver") });

    expect(calls).toEqual([{ endpoint: "E-10", actor: { id: SUB, role: "Approver" } }]);
  });

  it("7-c: Approver を主張する改竄されたロール Cookie では、role: Engineer で1回呼ばれる", async () => {
    const { client, calls } = fakeClient();

    await run(client, { roleCookieValue: tamperedRoleCookieValue("Approver") });

    expect(calls).toEqual([{ endpoint: "E-10", actor: { id: SUB, role: "Engineer" } }]);
  });
});

// --- 7-d ----------------------------------------------------------------------

describe("7-d: ロール Cookie の署名鍵が未設定／空のときは E-10 を呼ばない（Engineer へ落として呼ばない）", () => {
  const cases: Array<{ name: string; environment: () => Environment }> = [
    { name: "未設定", environment: () => environmentWithout("ROLE_COOKIE_SIGNING_KEY") },
    { name: "空", environment: () => environmentWithEmpty("ROLE_COOKIE_SIGNING_KEY") },
  ];

  it.each(cases)("$name: Fake が呼ばれず、応答は 7-a の応答と同じで 5xx でない", async ({ environment }) => {
    const baseline = await run(fakeClient().client);
    const { client, calls } = fakeClient();

    const response = await run(client, { environment: environment() });

    expect(calls).toHaveLength(0);
    expect(summary(response)).toEqual(summary(baseline));
    expect(response.status).toBeLessThan(500);
  });
});

// --- 7-e・7-h ----------------------------------------------------------------

describe("7-e・7-h: lambda-client の結果を問わず応答が変わらない", () => {
  const results: Array<{ name: string; make: () => { client: LambdaClient; calls: DomainApiRequest[] } }> = [
    { name: "(i) 成功（200・{}）", make: () => fakeClient({ kind: "success", status: 200, body: {} }) },
    {
      name: "(ii) 契約のエラー（500・INTERNAL_ERROR）",
      make: () => fakeClient({ kind: "contract-error", status: 500, code: "INTERNAL_ERROR" }),
    },
    {
      name: "(iii) 契約外（rateLimited: false）",
      make: () => fakeClient({ kind: "unexpected", rateLimited: false } as LambdaClientResult),
    },
    {
      name: "(iv) 契約外（rateLimited: true）",
      make: () => fakeClient({ kind: "unexpected", rateLimited: true, retryAfter: "30" } as LambdaClientResult),
    },
    { name: "(v) 例外を投げる", make: throwingClient },
  ];

  it.each(results)("7-e $name: 応答が (i) と同じで、5xx・401・429 にならず、Fake はちょうど1回呼ばれる", async ({ make }) => {
    const baseline = await run(fakeClient({ kind: "success", status: 200, body: {} }).client);
    const { client, calls } = make();

    const response = await run(client);

    expect(calls).toHaveLength(1);
    expect(summary(response)).toEqual(summary(baseline));
    expect(response.status).toBe(302);
    expect([401, 429]).not.toContain(response.status);
  });

  it.each(results.slice(1))("7-h $name: 本文・ヘッダ・Location に INTERNAL_ERROR・E-10・contract-provisioning が現れない", async ({ make }) => {
    const { client } = make();

    const response = await run(client);

    const text = [
      await response.text(),
      ...[...response.headers].map(([name, value]) => `${name}: ${value}`),
      response.headers.get("Location") ?? "",
    ].join("\n");
    for (const word of ["INTERNAL_ERROR", "E-10", "contract-provisioning"]) {
      expect(text).not.toContain(word);
    }
  });
});

// --- 7-6 ----------------------------------------------------------------------

describe("7-6: E-10 の応答を待ってから応答を返す（応答の後に呼ぶ形にしない）", () => {
  // 偽タイマーはこの describe の中だけで使い、他のテストへ漏らさない。
  afterEach(() => {
    vi.useRealTimers();
  });

  it("lambda-client の呼び出しが終わるまで、サインインの戻りの応答は返らない", async () => {
    // setTimeout / clearTimeout だけを偽にする。E-10 の呼び出し後に BFF 側が独自のタイマー
    // （lambda-client より短い時間切れなど）で応答を返す違反を、実時間の sleep なしで見抜くため。
    vi.useFakeTimers({ toFake: ["setTimeout", "clearTimeout"] });
    let release: (result: LambdaClientResult) => void = () => {};
    const pending = new Promise<LambdaClientResult>((resolve) => {
      release = resolve;
    });
    let called = 0;
    const client: LambdaClient = {
      call() {
        called += 1;
        return pending;
      },
    };

    let settled = false;
    const responsePromise = run(client).then((response) => {
      settled = true;
      return response;
    });
    // 戻りの処理が E-10 の呼び出しまで進むのを、固定の時間ではなく条件（呼び出しの到達）で待つ。
    await vi.waitFor(() => {
      expect(called).toBe(1);
    });
    // 仕掛かりのタイマーを全部満了させても、E-10 が未完了のうちは応答が返らない。
    await vi.runAllTimersAsync();
    expect(settled).toBe(false);

    release({ kind: "success", status: 200, body: {} });
    const response = await responsePromise;

    expect(response.status).toBe(302);
  });
});
