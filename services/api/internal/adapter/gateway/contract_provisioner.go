package gateway

import (
	"context"

	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// ContractProvisioner は port.ContractProvisioner の実装
// （docs/specs/engineer-contract-provisioning.md AC-6-3）。
type ContractProvisioner struct {
	db DB
}

// NewContractProvisioner は ContractProvisioner を構築する。
func NewContractProvisioner(db DB) *ContractProvisioner {
	return &ContractProvisioner{db: db}
}

// contractProvisionInsertQuery は識別子の衝突で何もしない挿入文（6-3-c・1-14）。
// DO UPDATE を用いない。
const contractProvisionInsertQuery = `
INSERT INTO contracts (
    id, display_name, engineer_id,
    lower_bound_hours, lower_bound_minutes, upper_bound_hours, upper_bound_minutes,
    period_start_year, period_start_month, period_end_year, period_end_month
) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
ON CONFLICT (id) DO NOTHING
`

// ProvisionIfAbsent は Exec をちょうど1回呼ぶ（Begin・Query は呼ばない）。
// 終了の年・月は nil（SQL の NULL）で渡す。エラーはそのまま返す（6-3-e）。
func (p *ContractProvisioner) ProvisionIfAbsent(ctx context.Context, contract port.ProvisionedContract) error {
	var endYear, endMonth any
	if end := contract.Period.End; end != nil {
		endYear, endMonth = end.Year(), end.Month()
	}
	return p.db.Exec(ctx, contractProvisionInsertQuery,
		contract.ContractID.String(),
		contract.DisplayName,
		contract.EngineerID,
		contract.SettlementRange.LowerBound().Hours(),
		contract.SettlementRange.LowerBound().Minutes(),
		contract.SettlementRange.UpperBound().Hours(),
		contract.SettlementRange.UpperBound().Minutes(),
		contract.Period.Start.Year(),
		contract.Period.Start.Month(),
		endYear,
		endMonth,
	)
}

var _ port.ContractProvisioner = (*ContractProvisioner)(nil)
