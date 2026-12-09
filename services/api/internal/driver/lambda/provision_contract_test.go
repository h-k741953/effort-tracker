package lambda_test

// 検証対象: docs/specs/engineer-contract-provisioning.md AC-6-5（6-5-a〜6-5-d）と
// 検査 6-c〜6-e（検査の単位は AC-4-3。httptest で組み立てた http.Handler を叩く）。
// 契約 domain-api-http-contract.md AC-14（14-1〜14-9）。
//
// SQL 実行インターフェースは doubles_test.go の fakeDB（手書き Fake）、Clock は
// 2026-10-29 を返す fakeClock。期待値は仕様の 1-a の値（識別子は NIST/FIPS 180-2
// 付録 B.1 の SHA-256("abc")）から導き、実装を走らせて得た値を書き写していない。

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/google/go-cmp/cmp"

	"github.com/h-k741953/effort-tracker/services/api/internal/driver/lambda"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// want1aArgs は 6-3-d の 11 個の引数（1-a の入力）。
func want1aArgs() []any {
	return []any{
		"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
		"お試し契約",
		"abc",
		140, 0, 180, 0,
		2026, 10,
		nil, nil,
	}
}

func newProvisionHandler(t *testing.T, db *fakeDB) (http.Handler, *fakeClock) {
	t.Helper()
	clock := &fakeClock{today: mustDate(t, 2026, 10, 29)}
	return lambda.NewHandler(db, clock), clock
}

func servePOST(handler http.Handler, target, body string, headers map[string]string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(http.MethodPost, target, strings.NewReader(body))
	for name, value := range headers {
		req.Header.Set(name, value)
	}
	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, req)
	return rec
}

func assertOnlyExec1a(t *testing.T, db *fakeDB) {
	t.Helper()
	if len(db.execLog) != 1 {
		t.Fatalf("Exec の呼び出し回数 = %d, want 1", len(db.execLog))
	}
	if diff := cmp.Diff(want1aArgs(), db.execLog[0].args); diff != "" {
		t.Errorf("Exec の引数の差分 (-want +got):\n%s（6-3-d）", diff)
	}
	if len(db.queryLog) != 0 {
		t.Errorf("Query が呼ばれた（回数 = %d, want 0）", len(db.queryLog))
	}
	if db.tx.commitCount != 0 || len(db.tx.execCalls) != 0 {
		t.Errorf("トランザクションを使った（Begin しない＝6-3-b）")
	}
}

// TestProvisionContract_6c は 6-c（200・本文 {}・Exec が 1-a の値で1回）を、
// Engineer と Approver の両方で検証する（1-b・14-5。ロールで変わらない）。
func TestProvisionContract_6c(t *testing.T) {
	for _, role := range []string{"Engineer", "Approver"} {
		t.Run(role, func(t *testing.T) {
			db := newFakeDB()
			handler, clock := newProvisionHandler(t, db)

			rec := servePOST(handler, "/contract-provisioning", "", map[string]string{"X-Actor-Id": "abc", "X-Actor-Role": role})

			assertResponse(t, rec, wantResponse{status: http.StatusOK, bodyJSON: `{}`})
			assertOnlyExec1a(t, db)
			if clock.calls == 0 {
				t.Errorf("NewHandler が受け取った port.Clock を E-10 へ渡していない（6-5-d）")
			}
		})
	}
}

// TestProvisionContract_6d は 6-d（本文・クエリに別の値を付けても 6-c と同じ。2-2）を検証する。
func TestProvisionContract_6d(t *testing.T) {
	tests := []struct {
		name string
		body string
		ct   string
	}{
		{name: "契約の値を持つ JSON", body: `{"displayName":"x","engineerId":"other","contractId":"c-001"}`, ct: "application/json"},
		{name: "不正な JSON（400 にしない。契約 AC-14-2）", body: `{not json`, ct: "application/json"},
		{name: "Content-Type が application/json でない（契約 AC-14-2）", body: `{"engineerId":"other"}`, ct: "text/plain"},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			db := newFakeDB()
			handler, _ := newProvisionHandler(t, db)

			rec := servePOST(handler, "/contract-provisioning?engineerId=other&displayName=x", tt.body,
				map[string]string{"X-Actor-Id": "abc", "X-Actor-Role": "Engineer", "Content-Type": tt.ct})

			assertResponse(t, rec, wantResponse{status: http.StatusOK, bodyJSON: `{}`})
			assertOnlyExec1a(t, db)
		})
	}
}

// TestProvisionContract_6e は 6-e（POST 以外は 404 NOT_FOUND。Exec が呼ばれない）を検証する。
func TestProvisionContract_6e(t *testing.T) {
	for _, method := range []string{http.MethodGet, http.MethodPut, http.MethodDelete} {
		t.Run(method, func(t *testing.T) {
			db := newFakeDB()
			handler, _ := newProvisionHandler(t, db)

			rec := serve(handler, method, "/contract-provisioning", map[string]string{"X-Actor-Id": "abc", "X-Actor-Role": "Engineer"})

			assertResponse(t, rec, wantResponse{status: http.StatusNotFound, errorCode: "NOT_FOUND"})
			if db.callCount() != 0 {
				t.Errorf("SQL 実行 Fake が呼ばれた（回数 = %d, want 0）", db.callCount())
			}
		})
	}
}

// TestProvisionContract_Rejected は契約 AC-14-3・14-4（401・400）を検証する。用意しない（Exec 0 回）。
func TestProvisionContract_Rejected(t *testing.T) {
	tests := []struct {
		name     string
		headers  map[string]string
		wantCode string
		status   int
	}{
		{name: "14-3 ゲスト（両ヘッダ不在）", headers: nil, wantCode: "UNAUTHENTICATED", status: http.StatusUnauthorized},
		{name: "14-4 X-Actor-Id だけ", headers: map[string]string{"X-Actor-Id": "abc"}, wantCode: "INVALID_REQUEST", status: http.StatusBadRequest},
		{name: "14-4 ロール値が2値以外", headers: map[string]string{"X-Actor-Id": "abc", "X-Actor-Role": "Guest"}, wantCode: "INVALID_REQUEST", status: http.StatusBadRequest},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			db := newFakeDB()
			handler, _ := newProvisionHandler(t, db)

			rec := servePOST(handler, "/contract-provisioning", "", tt.headers)

			assertResponse(t, rec, wantResponse{status: tt.status, errorCode: tt.wantCode})
			if db.callCount() != 0 {
				t.Errorf("弾いたのに SQL 実行 Fake が呼ばれた（回数 = %d, want 0）", db.callCount())
			}
		})
	}
}

// failingExecDB は Exec が常に失敗する gateway.DB（fakeDB を包む）。
type failingExecDB struct {
	*fakeDB
	err error
}

func (db failingExecDB) Exec(ctx context.Context, query string, args ...any) error {
	_ = db.fakeDB.Exec(ctx, query, args...)
	return db.err
}

// TestProvisionContract_PersistenceFailure は契約 AC-14-7（永続化の失敗は 500 INTERNAL_ERROR）と
// 6-2-a ⑤（エラーをそのまま PresentError へ渡す）の結線を検証する。
func TestProvisionContract_PersistenceFailure(t *testing.T) {
	db := failingExecDB{fakeDB: newFakeDB(), err: errors.New("テスト用の永続化エラー")}
	clock := &fakeClock{today: mustDate(t, 2026, 10, 29)}
	handler := lambda.NewHandler(db, clock)

	rec := servePOST(handler, "/contract-provisioning", "", map[string]string{"X-Actor-Id": "abc", "X-Actor-Role": "Engineer"})

	assertResponse(t, rec, wantResponse{status: http.StatusInternalServerError, errorCode: "INTERNAL_ERROR"})
	if strings.Contains(rec.Body.String(), "テスト用の永続化エラー") {
		t.Errorf("原因が応答に含まれている: %s（契約 AC-14-7）", rec.Body.String())
	}
}

// TestBuildProvisionContractInvoker は 6-5-c（組み立ての型と結線）を検証する。
// BuildProvisionContractInvoker が返す関数で作った invoker を NewProvisionContractHandler へ
// 渡して叩くと、gateway と interactor が結線されている（Exec が 1-a の値で1回）。
func TestBuildProvisionContractInvoker(t *testing.T) {
	db := newFakeDB()
	clock := &fakeClock{today: mustDate(t, 2026, 10, 29)}
	var build func(port.ProvisionContractOutputPort) lambda.ProvisionContractInvoker = lambda.BuildProvisionContractInvoker(db, clock)
	handler := lambda.NewProvisionContractHandler(build)

	rec := servePOST(handler, "/contract-provisioning", "", map[string]string{"X-Actor-Id": "abc", "X-Actor-Role": "Engineer"})

	assertResponse(t, rec, wantResponse{status: http.StatusOK, bodyJSON: `{}`})
	assertOnlyExec1a(t, db)
}

// provisionInvokerSpy は lambda.ProvisionContractInvoker の手書き spy。
// Present も PresentError も呼ばない（呼び出し側が何も出さないときの扱いを見る）。
type provisionInvokerSpy struct{ calls []port.ProvisionContractInput }

func (s *provisionInvokerSpy) Execute(_ context.Context, input port.ProvisionContractInput) {
	s.calls = append(s.calls, input)
}

// TestNewProvisionContractHandler_PerRequestPresenter は 6-5-c（リクエストごとに presenter を生成する）を検証する。
// buildInvoker はリクエストごとに別の出力ポートを受け取る。
func TestNewProvisionContractHandler_PerRequestPresenter(t *testing.T) {
	var outputs []port.ProvisionContractOutputPort
	spy := &provisionInvokerSpy{}
	handler := lambda.NewProvisionContractHandler(func(output port.ProvisionContractOutputPort) lambda.ProvisionContractInvoker {
		outputs = append(outputs, output)
		return spy
	})

	headers := map[string]string{"X-Actor-Id": "abc", "X-Actor-Role": "Engineer"}
	servePOST(handler, "/contract-provisioning", "", headers)
	servePOST(handler, "/contract-provisioning", "", headers)

	if len(outputs) != 2 {
		t.Fatalf("buildInvoker の呼び出し回数 = %d, want 2", len(outputs))
	}
	if outputs[0] == outputs[1] {
		t.Errorf("2つのリクエストで同じ出力ポート（presenter）が使われた（リクエストごとに生成する＝6-5-c）")
	}
	want := []port.ProvisionContractInput{
		{Actor: port.Actor{ID: "abc", Role: port.RoleEngineer, Authenticated: true}},
		{Actor: port.Actor{ID: "abc", Role: port.RoleEngineer, Authenticated: true}},
	}
	if diff := cmp.Diff(want, spy.calls); diff != "" {
		t.Errorf("invoker が受け取った入力の差分 (-want +got):\n%s", diff)
	}
}
