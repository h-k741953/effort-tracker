// サインインの戻りの処理（docs/specs/bff-auth-termination.md AC-11-2 (ii)）。
//
// 専用のファイルに置く（docs/specs/engineer-contract-provisioning.md AC-7-9）。
// サインインの開始・ロール切替・業務の Route Handler の処理をここへ定義しない。
// このファイルを import してよいのは、サインインの戻りの route.ts だけである（7-m）。
//
// 検証済みの ID トークンを得た後に、ドメイン API の E-10（利用者の契約の用意）を
// lambda-client 経由で1回だけ呼ぶ（7-1・7-3・7-6）。結果は応答へ影響させない（7-4）。
import type { Environment } from "./auth-config";
import {
  loadAuthConfig,
  loadPublicOrigin,
  loadRoleCookieSigningKey,
} from "./auth-config";
import {
  SESSION_MAX_AGE_SECONDS,
  misconfiguredResponse,
  redirectResponse,
  unauthenticatedResponse,
} from "./auth-handlers";
import { exchangeAuthorizationCode, resolveRedirectUri } from "./cognito-oidc";
import type { PublicKeyResolver } from "./jwt-verifier";
import { createCognitoPublicKeyResolver, verifyToken } from "./jwt-verifier";
import type { LambdaClient } from "./lambda-client";
import { ROLE_COOKIE_NAME, resolveEffectiveRole } from "./role-cookie";
import {
  OAUTH_CODE_VERIFIER_COOKIE_NAME,
  OAUTH_STATE_COOKIE_NAME,
  SESSION_COOKIE_NAME,
  expireCookie,
  parseCookieHeader,
  serializeCookie,
} from "./session-cookie";

/** サインイン後の戻り先（画面は login-ui.md の担当。ここでは入口へ戻すだけ）。 */
const SIGN_IN_LANDING_PATH = "/";

/**
 * E-10 を呼ぶ（7-2・7-4・7-5）。操作者の識別子は検証したトークンの sub、ロールは
 * ロール Cookie を bff-wiring.md AC-4-2 と同じ確定にかけた結果である。署名鍵が
 * 未設定・空なら呼ばない（Engineer へ落として呼ばない）。結果は見ず、例外も外へ出さない。
 */
async function provisionContract(
  lambdaClient: LambdaClient,
  sub: string,
  cookieHeader: string | null,
  environment: Environment | undefined,
): Promise<void> {
  try {
    const signingKey = loadRoleCookieSigningKey(environment);
    if (!signingKey.ok) {
      return;
    }
    const role = resolveEffectiveRole({
      cookieValue: parseCookieHeader(cookieHeader).get(ROLE_COOKIE_NAME),
      signingKey: signingKey.value,
    });
    await lambdaClient.call({ endpoint: "E-10", actor: { id: sub, role } });
  } catch {
    // 7-4: 用意の失敗でサインインの戻りの応答を変えない。次のサインインで再び試す（1-11）。
  }
}

/**
 * (ii) サインインの戻り（AC-11-2 (ii)）。認可コードを**サーバー側で**トークンへ
 * 交換し、AC-2 の検証を通してから検証済みセッションの Cookie を確立する。
 * 検証に失敗したら AC-3-4 に従う（401・Cookie の破棄・理由を載せない）。
 * 検証に成功した後にだけ E-10 を呼ぶ（7-1）。
 */
export async function handleSignInCallback(
  request: Request,
  options: {
    now: Date;
    environment?: Environment;
    publicKeyResolver?: PublicKeyResolver;
    lambdaClient: LambdaClient;
  },
): Promise<Response> {
  const config = loadAuthConfig(options.environment);
  if (!config.ok) {
    return misconfiguredResponse();
  }
  // AC-7-6: 戻り先は構成側から受け取った公開オリジンだけから決める。
  const publicOrigin = loadPublicOrigin(options.environment);
  if (!publicOrigin.ok) {
    return misconfiguredResponse();
  }

  const requestUrl = new URL(request.url);
  const code = requestUrl.searchParams.get("code");
  const state = requestUrl.searchParams.get("state");
  const cookieHeader = request.headers.get("cookie");
  const cookies = parseCookieHeader(cookieHeader);
  const expectedState = cookies.get(OAUTH_STATE_COOKIE_NAME);
  const codeVerifier = cookies.get(OAUTH_CODE_VERIFIER_COOKIE_NAME);

  // AC-12-3 / AC-12-4: 欠落・不一致・空はすべて拒否側に含める。空の state
  // 同士が一致してしまう／空の検証値が undefined 判定を抜けることのないよう、
  // 明示的に長さ 0 も拒否する。
  if (
    typeof code !== "string" ||
    code.length === 0 ||
    typeof state !== "string" ||
    state.length === 0 ||
    expectedState === undefined ||
    expectedState.length === 0 ||
    state !== expectedState ||
    codeVerifier === undefined ||
    codeVerifier.length === 0
  ) {
    return unauthenticatedResponse();
  }

  const exchanged = await exchangeAuthorizationCode({
    config: config.value,
    code,
    redirectUri: resolveRedirectUri(publicOrigin.value),
    codeVerifier,
  });
  if (!exchanged.ok) {
    return unauthenticatedResponse();
  }

  // AC-1-1: 検証は BFF でのみ行う。ブラウザ側の申告を採用しない。
  const verified = await verifyToken({
    token: exchanged.idToken,
    now: options.now,
    issuer: config.value.issuer,
    clientId: config.value.clientId,
    publicKeyResolver:
      options.publicKeyResolver ?? createCognitoPublicKeyResolver(),
  });
  if (!verified.ok) {
    return unauthenticatedResponse();
  }

  // 7-1・7-6: 検証の後に、応答を返す前に、ちょうど1回呼ぶ。再試行しない。
  await provisionContract(
    options.lambdaClient,
    verified.sub,
    cookieHeader,
    options.environment,
  );

  // AC-4-2: トークンを URL へ載せない。運ぶのは Cookie（AC-5-8）だけである。
  return redirectResponse(SIGN_IN_LANDING_PATH, [
    serializeCookie(SESSION_COOKIE_NAME, exchanged.idToken, {
      maxAgeSeconds: SESSION_MAX_AGE_SECONDS,
    }),
    expireCookie(OAUTH_STATE_COOKIE_NAME),
    expireCookie(OAUTH_CODE_VERIFIER_COOKIE_NAME),
  ]);
}
