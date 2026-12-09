package controller_test

import (
	"errors"
	"net/http"
	"strings"
	"testing"

	"github.com/google/go-cmp/cmp"

	"github.com/h-k741953/effort-tracker/services/api/internal/adapter/controller"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// 検証対象の受け入れ条件: docs/specs/engineer-contract-provisioning.md AC-6-4-a（controller）・
// AC-2-2（値を外から受け取らない）。契約 domain-api-http-contract.md AC-14-2〜14-5・14-9
// （検査の単位は同 AC-4-3）。

// TestHandleProvisionContract_MapsInput は、操作者ヘッダから port.ProvisionContractInput を
// 作って invoker をちょうど1回呼ぶことを検証する。ロールで結果が変わらない（Q-6 (a)・14-5）。
func TestHandleProvisionContract_MapsInput(t *testing.T) {
	for _, role := range []port.Role{port.RoleEngineer, port.RoleApprover} {
		t.Run(string(role), func(t *testing.T) {
			invoker := &invokerSpy[port.ProvisionContractInput]{}
			output := &errorPresenterSpy{}
			r := newRequest(http.MethodPost, "/contract-provisioning", nil, actorHeaders("abc", string(role)))

			controller.HandleProvisionContract(r, invoker, output)

			output.wantNoErr(t)
			want := port.ProvisionContractInput{Actor: port.Actor{ID: "abc", Role: role, Authenticated: true}}
			if diff := cmp.Diff(want, invoker.onlyCall(t)); diff != "" {
				t.Errorf("入力 DTO が不一致 (-want +got):\n%s（AC-6-4-a）", diff)
			}
		})
	}
}

// TestHandleProvisionContract_IgnoresBodyAndQuery は、本文・クエリを読まないこと
// （付いていても付いていないときと同じ入力 DTO。400 にしない。AC-6-4-a・2-2・契約 AC-14-2）を検証する。
func TestHandleProvisionContract_IgnoresBodyAndQuery(t *testing.T) {
	tests := []struct {
		name   string
		target string
		body   string
	}{
		{name: "契約の値を持つ JSON とクエリ", target: "/contract-provisioning?engineerId=other&displayName=x", body: `{"displayName":"x","engineerId":"other","contractId":"c-001"}`},
		{name: "不正な JSON", target: "/contract-provisioning", body: `{not json`},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			invoker := &invokerSpy[port.ProvisionContractInput]{}
			output := &errorPresenterSpy{}
			r := newRequest(http.MethodPost, tt.target, []byte(tt.body), actorHeaders("abc", string(port.RoleEngineer)))
			r.Header.Set("Content-Type", "text/plain")

			controller.HandleProvisionContract(r, invoker, output)

			output.wantNoErr(t)
			want := port.ProvisionContractInput{Actor: port.Actor{ID: "abc", Role: port.RoleEngineer, Authenticated: true}}
			if diff := cmp.Diff(want, invoker.onlyCall(t)); diff != "" {
				t.Errorf("本文・クエリで入力 DTO が変わった (-want +got):\n%s", diff)
			}
		})
	}
}

// TestHandleProvisionContract_Rejects は、操作者ヘッダの解釈（契約 AC-1-4・1-5）で弾く行を検証する。
// 弾いた要求では invoker が呼ばれない。
func TestHandleProvisionContract_Rejects(t *testing.T) {
	tests := []struct {
		name    string
		headers map[string]string
		body    string
		wantErr error
	}{
		{name: "14-3 両ヘッダ不在（ゲスト）", headers: nil, wantErr: port.ErrUnauthenticated},
		{name: "14-9 ゲストかつ不正な本文は 401 側", headers: nil, body: `{not json`, wantErr: port.ErrUnauthenticated},
		{name: "14-4 X-Actor-Id だけ", headers: map[string]string{headerActorID: "abc"}, wantErr: port.ErrInvalidRequest},
		{name: "14-4 X-Actor-Role だけ", headers: map[string]string{headerActorRole: string(port.RoleEngineer)}, wantErr: port.ErrInvalidRequest},
		{name: "14-4 ロール値が2値以外", headers: actorHeaders("abc", "Guest"), wantErr: port.ErrInvalidRequest},
		{name: "14-9 ロール値が不正かつ不正な本文は 400 側", headers: actorHeaders("abc", "Guest"), body: `{not json`, wantErr: port.ErrInvalidRequest},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			invoker := &invokerSpy[port.ProvisionContractInput]{}
			output := &errorPresenterSpy{}
			var body []byte
			if tt.body != "" {
				body = []byte(strings.TrimSpace(tt.body))
			}
			r := newRequest(http.MethodPost, "/contract-provisioning", body, tt.headers)

			controller.HandleProvisionContract(r, invoker, output)

			invoker.wantNoCall(t)
			if err := output.onlyErr(t); !errors.Is(err, tt.wantErr) {
				t.Errorf("PresentError のエラー = %v, want errors.Is(err, %v)", err, tt.wantErr)
			}
		})
	}
}
