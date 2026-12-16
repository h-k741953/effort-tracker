package controller

import (
	"context"
	"net/http"

	"github.com/h-k741953/effort-tracker/services/api/internal/usecase/port"
)

// provisionContractInvoker は ProvisionContract（E-10）の呼び出し先が満たす最小の interface。
type provisionContractInvoker interface {
	Execute(ctx context.Context, input port.ProvisionContractInput)
}

// HandleProvisionContract は E-10（POST /contract-provisioning）を入力 DTO へ変換し
// invoker を呼ぶ（docs/specs/engineer-contract-provisioning.md AC-6-4-a）。
// 操作者ヘッダだけを読み、本文とクエリは読まない（2-2）。ロールは判定しない。
func HandleProvisionContract(r *http.Request, invoker provisionContractInvoker, output errorPresenter) {
	actor, err := requireActorHeader(r)
	if err != nil {
		output.PresentError(err)
		return
	}
	invoker.Execute(r.Context(), port.ProvisionContractInput{Actor: actor})
}
