package interactor

import (
	"context"
	"crypto/sha256"
	"encoding/hex"

	"github.com/h-k741953/effort-tracker/services/api/internal/domain/workmonth"
	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// provisionedContractDisplayName は利用者の契約の契約表示名（1-8）。
const provisionedContractDisplayName = "お試し契約"

// ProvisionContract は利用者の契約の自動用意のユースケース
// （docs/specs/engineer-contract-provisioning.md AC-6-2）。
type ProvisionContract struct {
	provisioner port.ContractProvisioner
	clock       port.Clock
	output      port.ProvisionContractOutputPort
}

// NewProvisionContract は ProvisionContract を組み立てる。依存は3つだけ（6-2-c）。
func NewProvisionContract(
	provisioner port.ContractProvisioner,
	clock port.Clock,
	output port.ProvisionContractOutputPort,
) *ProvisionContract {
	return &ProvisionContract{provisioner: provisioner, clock: clock, output: output}
}

// Execute は未認証を弾き（ロールは判定しない＝Q-6 (a)）、値を構築して、識別子の行が
// 無いときだけ挿入させる。ポートのエラーはそのまま出力ポートへ渡す（6-2-a⑤）。
func (i *ProvisionContract) Execute(ctx context.Context, input port.ProvisionContractInput) {
	if !input.Actor.Authenticated {
		i.output.PresentError(port.ErrUnauthenticated)
		return
	}

	contract, err := buildProvisionedContract(input.Actor.ID, i.clock.Today())
	if err != nil {
		i.output.PresentError(err)
		return
	}

	if err := i.provisioner.ProvisionIfAbsent(ctx, contract); err != nil {
		i.output.PresentError(err)
		return
	}
	i.output.Present()
}

// buildProvisionedContract は 1-2・1-6〜1-8・1-13 の値を構築する。
func buildProvisionedContract(engineerID string, today workmonth.Date) (port.ProvisionedContract, error) {
	// 1-13: sub のバイト列の SHA-256 を小文字の16進で表した64文字。
	sum := sha256.Sum256([]byte(engineerID))
	contractID, err := workmonth.NewContractID(hex.EncodeToString(sum[:]))
	if err != nil {
		return port.ProvisionedContract{}, err
	}

	lower, err := workmonth.NewWorkingHours(140, 0)
	if err != nil {
		return port.ProvisionedContract{}, err
	}
	upper, err := workmonth.NewWorkingHours(180, 0)
	if err != nil {
		return port.ProvisionedContract{}, err
	}
	settlementRange, err := workmonth.NewSettlementRange(lower, upper)
	if err != nil {
		return port.ProvisionedContract{}, err
	}

	start, err := workmonth.NewYearMonth(today.Year(), today.Month())
	if err != nil {
		return port.ProvisionedContract{}, err
	}

	return port.ProvisionedContract{
		ContractID:      contractID,
		DisplayName:     provisionedContractDisplayName,
		EngineerID:      engineerID,
		SettlementRange: settlementRange,
		Period:          port.ContractPeriod{Start: start, End: nil},
	}, nil
}
