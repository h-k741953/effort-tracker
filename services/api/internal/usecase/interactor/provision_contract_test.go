package interactor_test

import (
	"context"
	"errors"
	"strings"
	"testing"

	"github.com/google/go-cmp/cmp"

	"github.com/h-k741953/effort-tracker/services/api/internal/domain/workmonth"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/interactor"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// 検証対象の受け入れ条件:
//   - docs/specs/engineer-contract-provisioning.md AC-1 の期待値表 1-a〜1-h
//     （検査の単位は AC-4-1。interactor を手書きの Fake で検査する）
//   - 同 AC-6-1（ポート）・AC-6-2（interactor の責務順序・依存）

// provisionCmpOpts は ProvisionedContract の比較用。値オブジェクトは非公開フィールドを持つ。
var provisionCmpOpts = cmp.AllowUnexported(
	workmonth.ContractID{}, workmonth.YearMonth{}, workmonth.SettlementRange{}, workmonth.WorkingHours{},
)

// fakeContractProvisioner は port.ContractProvisioner の手書き Fake。
// 渡された値を calls へ記録する。
type fakeContractProvisioner struct {
	calls []port.ProvisionedContract
	err   error
}

func (f *fakeContractProvisioner) ProvisionIfAbsent(_ context.Context, contract port.ProvisionedContract) error {
	f.calls = append(f.calls, contract)
	return f.err
}

// spyProvisionContractOutputPort は port.ProvisionContractOutputPort の spy。
type spyProvisionContractOutputPort struct {
	presentCount int
	errs         []error
}

func (s *spyProvisionContractOutputPort) Present()               { s.presentCount++ }
func (s *spyProvisionContractOutputPort) PresentError(err error) { s.errs = append(s.errs, err) }

func authedActor(id string, role port.Role) port.Actor {
	return port.Actor{ID: id, Role: role, Authenticated: true}
}

// wantProvisioned は AC-1 の固定値（お試し契約・140:00〜180:00・終了なし）から
// 期待する ProvisionedContract を組み立てる。識別子と開始年月と技術者識別子だけが変わる。
func wantProvisioned(t *testing.T, contractID, engineerID string, startYear, startMonth int) port.ProvisionedContract {
	t.Helper()
	return port.ProvisionedContract{
		ContractID:  mustContractID(t, contractID),
		DisplayName: "お試し契約",
		EngineerID:  engineerID,
		SettlementRange: func() workmonth.SettlementRange {
			return mustSettlementRange(t, 140, 180)
		}(),
		Period: port.ContractPeriod{Start: mustYearMonth(t, startYear, startMonth), End: nil},
	}
}

// 1-a の識別子の出所: NIST が公開する SHA-256 の例（入力 "abc"。
// FIPS 180-2 付録 B.1 の "One-Block Message"）の出力値である。
// 一致しないときに期待値を書き換えて合わせない（求め方を誤っている。変える前に停止して人間へ上げる）。
const sha256OfAbc = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

func runProvision(t *testing.T, actor port.Actor, today workmonth.Date, provisioner *fakeContractProvisioner) *spyProvisionContractOutputPort {
	t.Helper()
	output := &spyProvisionContractOutputPort{}
	interactor.NewProvisionContract(provisioner, fakeClock{today: today}, output).
		Execute(context.Background(), port.ProvisionContractInput{Actor: actor})
	return output
}

// TestProvisionContract_Values は 1-a・1-b（ロールで値も呼び出しの有無も変わらない）を検証する。
func TestProvisionContract_Values(t *testing.T) {
	for _, role := range []port.Role{port.RoleEngineer, port.RoleApprover} {
		t.Run("1-a/1-b "+string(role), func(t *testing.T) {
			provisioner := &fakeContractProvisioner{}
			output := runProvision(t, authedActor("abc", role), mustDate(t, 2026, 10, 29), provisioner)

			if len(provisioner.calls) != 1 {
				t.Fatalf("ProvisionIfAbsent の呼び出し回数 = %d, want 1", len(provisioner.calls))
			}
			want := wantProvisioned(t, sha256OfAbc, "abc", 2026, 10)
			if diff := cmp.Diff(want, provisioner.calls[0], provisionCmpOpts); diff != "" {
				t.Errorf("ProvisionIfAbsent が受け取った値の差分 (-want +got):\n%s", diff)
			}
			if provisioner.calls[0].Period.End != nil {
				t.Errorf("契約期間の終了 = %v, want nil（終了未定）", *provisioner.calls[0].Period.End)
			}
			if output.presentCount != 1 || len(output.errs) != 0 {
				t.Errorf("Present = %d 回, PresentError = %v, want Present 1 回・エラーなし", output.presentCount, output.errs)
			}
		})
	}
}

// TestProvisionContract_StartMonthBoundary は 1-c（月末と月初）・1-d（年の境界）を検証する。
func TestProvisionContract_StartMonthBoundary(t *testing.T) {
	tests := []struct {
		name                string
		year, month, day    int
		wantYear, wantMonth int
	}{
		{name: "1-c 月末 2026-10-31", year: 2026, month: 10, day: 31, wantYear: 2026, wantMonth: 10},
		{name: "1-c 月初 2026-11-01", year: 2026, month: 11, day: 1, wantYear: 2026, wantMonth: 11},
		{name: "1-d 年末 2026-12-31", year: 2026, month: 12, day: 31, wantYear: 2026, wantMonth: 12},
		{name: "1-d 年初 2027-01-01", year: 2027, month: 1, day: 1, wantYear: 2027, wantMonth: 1},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			provisioner := &fakeContractProvisioner{}
			runProvision(t, authedActor("abc", port.RoleEngineer), mustDate(t, tt.year, tt.month, tt.day), provisioner)

			if len(provisioner.calls) != 1 {
				t.Fatalf("ProvisionIfAbsent の呼び出し回数 = %d, want 1", len(provisioner.calls))
			}
			want := mustYearMonth(t, tt.wantYear, tt.wantMonth)
			if diff := cmp.Diff(want, provisioner.calls[0].Period.Start, provisionCmpOpts); diff != "" {
				t.Errorf("契約期間の開始の差分 (-want +got):\n%s", diff)
			}
		})
	}
}

// TestProvisionContract_ContractID は 1-e（ID が違えば識別子が違い、同じなら同じ）と
// 1-f（UUID の形の ID は 64 文字の 0-9a-f になり、ID の字面を含まない）を検証する。
func TestProvisionContract_ContractID(t *testing.T) {
	idOf := func(t *testing.T, actorID string) string {
		t.Helper()
		provisioner := &fakeContractProvisioner{}
		runProvision(t, authedActor(actorID, port.RoleEngineer), mustDate(t, 2026, 10, 29), provisioner)
		if len(provisioner.calls) != 1 {
			t.Fatalf("ProvisionIfAbsent の呼び出し回数 = %d, want 1（ID=%q）", len(provisioner.calls), actorID)
		}
		return provisioner.calls[0].ContractID.String()
	}

	t.Run("1-e 異なる ID は異なる識別子", func(t *testing.T) {
		if a, b := idOf(t, "abc"), idOf(t, "abd"); a == b {
			t.Errorf("abc と abd の識別子が同じ: %q", a)
		}
	})
	t.Run("1-e 同じ ID は同じ識別子", func(t *testing.T) {
		if a, b := idOf(t, "abc"), idOf(t, "abc"); a != b {
			t.Errorf("同じ ID の識別子が異なる: %q と %q", a, b)
		}
	})
	t.Run("1-f UUID の形", func(t *testing.T) {
		const sub = "0a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d" // 架空の値
		got := idOf(t, sub)
		if len(got) != 64 {
			t.Errorf("識別子の長さ = %d, want 64（%q）", len(got), got)
		}
		for _, r := range got {
			if !(r >= '0' && r <= '9' || r >= 'a' && r <= 'f') {
				t.Errorf("識別子に 0-9a-f 以外の文字 %q がある（%q）", r, got)
				break
			}
		}
		if strings.Contains(got, sub) {
			t.Errorf("識別子が ID の字面 %q を含む: %q", sub, got)
		}
	})
}

// TestProvisionContract_Guest は 1-g（ゲストは ErrUnauthenticated。ProvisionIfAbsent を呼ばない）を検証する。
func TestProvisionContract_Guest(t *testing.T) {
	provisioner := &fakeContractProvisioner{}
	output := runProvision(t, guestActor(), mustDate(t, 2026, 10, 29), provisioner)

	if len(provisioner.calls) != 0 {
		t.Errorf("ゲストなのに ProvisionIfAbsent が呼ばれた（回数 = %d, want 0）", len(provisioner.calls))
	}
	if output.presentCount != 0 {
		t.Errorf("Present が呼ばれた（回数 = %d, want 0）", output.presentCount)
	}
	if len(output.errs) != 1 || !errors.Is(output.errs[0], port.ErrUnauthenticated) {
		t.Errorf("PresentError = %v, want 1 回・errors.Is(err, port.ErrUnauthenticated)", output.errs)
	}
}

// TestProvisionContract_ProvisionerError は 1-h（エラーはそのまま PresentError へ。Present は呼ばれない）を検証する。
func TestProvisionContract_ProvisionerError(t *testing.T) {
	sentinel := errors.New("テスト用の番兵")
	provisioner := &fakeContractProvisioner{err: sentinel}
	output := runProvision(t, authedActor("abc", port.RoleEngineer), mustDate(t, 2026, 10, 29), provisioner)

	if len(provisioner.calls) != 1 {
		t.Errorf("ProvisionIfAbsent の呼び出し回数 = %d, want 1", len(provisioner.calls))
	}
	if output.presentCount != 0 {
		t.Errorf("Present が呼ばれた（回数 = %d, want 0）", output.presentCount)
	}
	if len(output.errs) != 1 || !errors.Is(output.errs[0], sentinel) {
		t.Errorf("PresentError = %v, want 1 回・errors.Is(err, 番兵)", output.errs)
	}
	// AC-6-2-a ⑤: 包まない・番兵へ置き換えない（同一であること）。
	if len(output.errs) == 1 && output.errs[0] != sentinel {
		t.Errorf("PresentError のエラーが番兵そのものでない: %v", output.errs[0])
	}
}
