package gateway_test

import (
	"context"
	"errors"
	"strings"
	"testing"

	"github.com/google/go-cmp/cmp"

	"github.com/h-k741953/effort-tracker/services/api/internal/adapter/gateway"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// 検証対象の受け入れ条件: docs/specs/engineer-contract-provisioning.md
// AC-6-3（6-3-a〜6-3-e）と検査 6-a・6-b（検査の単位は AC-4-2）。
// SQL 実行インターフェースは手書きの Fake で、渡した文と引数を記録して見る。実 DB を起動しない。

// provisionDB は gateway.DB の Fake。Exec・Begin・Query の呼び出しを数え、
// Exec が返すエラーを注入できる。
type provisionDB struct {
	execCalls  []execCall
	execErr    error
	beginCalls int
	queryCalls int
}

func (db *provisionDB) Query(_ context.Context, _ string, _ ...any) (gateway.Rows, error) {
	db.queryCalls++
	return nil, errors.New("provisionDB: Query は呼ばれない想定")
}

func (db *provisionDB) Exec(_ context.Context, query string, args ...any) error {
	db.execCalls = append(db.execCalls, execCall{query: query, args: args})
	return db.execErr
}

func (db *provisionDB) Begin(_ context.Context) (gateway.Tx, error) {
	db.beginCalls++
	return nil, errors.New("provisionDB: Begin は呼ばれない想定")
}

// 1-a の入力（識別子は NIST/FIPS 180-2 付録 B.1 の SHA-256("abc")）。
func provisionedContractFor1a(t *testing.T) port.ProvisionedContract {
	t.Helper()
	return port.ProvisionedContract{
		ContractID:      mustContractID(t, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"),
		DisplayName:     "お試し契約",
		EngineerID:      "abc",
		SettlementRange: mustSettlementRange(t, 140, 0, 180, 0),
		Period:          port.ContractPeriod{Start: mustYearMonth(t, 2026, 10), End: nil},
	}
}

// 6-3-a: *ContractProvisioner が port.ContractProvisioner を満たす。
var _ port.ContractProvisioner = (*gateway.ContractProvisioner)(nil)

// TestContractProvisioner_ProvisionIfAbsent_Statement は 6-a（Exec ちょうど1回・11 個の引数・
// Begin/Query を呼ばない・ON CONFLICT … DO NOTHING で DO UPDATE を用いない）を検証する。
func TestContractProvisioner_ProvisionIfAbsent_Statement(t *testing.T) {
	db := &provisionDB{}
	err := gateway.NewContractProvisioner(db).ProvisionIfAbsent(context.Background(), provisionedContractFor1a(t))
	if err != nil {
		t.Fatalf("ProvisionIfAbsent が失敗: %v", err)
	}

	if len(db.execCalls) != 1 {
		t.Fatalf("Exec の呼び出し回数 = %d, want 1（6-3-b）", len(db.execCalls))
	}
	if db.beginCalls != 0 {
		t.Errorf("Begin の呼び出し回数 = %d, want 0（6-3-b。1文で済む）", db.beginCalls)
	}
	if db.queryCalls != 0 {
		t.Errorf("Query の呼び出し回数 = %d, want 0（6-3-b・6-1-c。既にある行を読み出さない）", db.queryCalls)
	}

	// 6-3-d: 識別子・契約表示名・技術者識別子・下限の時・分・上限の時・分・開始の年・月・終了の年・月。
	// 終了の年・月は nil（SQL の NULL）。
	want := []any{
		"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
		"お試し契約",
		"abc",
		140, 0, 180, 0,
		2026, 10,
		nil, nil,
	}
	if diff := cmp.Diff(want, db.execCalls[0].args); diff != "" {
		t.Errorf("Exec の引数の差分 (-want +got):\n%s（6-3-d）", diff)
	}

	// 6-3-c: 挿入であり、識別子の衝突で何もしない。DO UPDATE を用いない。
	upper := strings.ToUpper(db.execCalls[0].query)
	if !strings.Contains(upper, "INSERT") {
		t.Errorf("文が INSERT を含まない: %q（6-3-c）", db.execCalls[0].query)
	}
	if !strings.Contains(upper, "ON CONFLICT") {
		t.Errorf("文が ON CONFLICT を含まない: %q（6-3-c）", db.execCalls[0].query)
	}
	if !strings.Contains(upper, "DO NOTHING") {
		t.Errorf("文が DO NOTHING を含まない: %q（6-3-c）", db.execCalls[0].query)
	}
	if strings.Contains(upper, "DO UPDATE") {
		t.Errorf("文が DO UPDATE を含む: %q（6-3-c。既にある行を書き換えない）", db.execCalls[0].query)
	}
}

// TestContractProvisioner_ProvisionIfAbsent_ExecError は 6-b・6-3-e（Exec のエラーがそのまま返る）を検証する。
func TestContractProvisioner_ProvisionIfAbsent_ExecError(t *testing.T) {
	sentinel := errors.New("テスト用の永続化エラー")
	db := &provisionDB{execErr: sentinel}

	err := gateway.NewContractProvisioner(db).ProvisionIfAbsent(context.Background(), provisionedContractFor1a(t))
	if !errors.Is(err, sentinel) {
		t.Fatalf("エラー = %v, want errors.Is(err, 番兵)（6-b）", err)
	}
	if err != sentinel {
		t.Errorf("エラーが番兵そのものでない（変換・包みがある）: %v（6-3-e）", err)
	}
}
