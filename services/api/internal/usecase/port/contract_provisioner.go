package port

import (
	"context"

	"github.com/h-k741953/effort-tracker/services/api/internal/domain/workmonth"
)

// 本ファイルは利用者の契約の自動用意（docs/specs/engineer-contract-provisioning.md
// AC-6-1・AC-6-2）のポートと入出力を置く。契約は集約の外にあり、
// ContractRepository にはメソッドを足さない（2-5・6-1-b）。

// ProvisionedContract は、利用者の契約として用意する1件の値（AC-1）。
type ProvisionedContract struct {
	ContractID      workmonth.ContractID
	DisplayName     string
	EngineerID      string
	SettlementRange workmonth.SettlementRange
	Period          ContractPeriod // 利用者の契約では End は常に nil
}

// ContractProvisioner は、利用者の契約を、識別子の行が無いときだけ挿入する。
// ProvisionContract だけが使う（6-1-a）。
type ContractProvisioner interface {
	ProvisionIfAbsent(ctx context.Context, contract ProvisionedContract) error
}

// ProvisionContractInput は利用者の契約の用意（E-10）の入力 DTO。
// 契約の値を持つフィールドを足さない（6-2-d・2-2）。
type ProvisionContractInput struct {
	Actor Actor
}

// ProvisionContractOutputPort は利用者の契約の用意の出力ポート。戻り値を持たない。
type ProvisionContractOutputPort interface {
	Present()
	PresentError(err error)
}
